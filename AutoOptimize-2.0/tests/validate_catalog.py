#!/usr/bin/env python3
"""
Static validation for the Auto Optimize 2.1.0.1 tweak catalog.

Stdlib only; runs on Linux and Windows. Never applies a tweak and never
needs administrator rights -- it only reads files.

Checks:
  1. src/tweaks.json conforms to the catalog contract (see below).
  2. No forbidden tweak / command string appears in any
     .ps1/.psm1/.bat/.json file in the project (tests/ and docs/ are
     excluded: the tests name the forbidden strings, and docs/AUDIT may
     legitimately mention the tweaks that were rejected).
  3. Basic bracket balance ({}, (), []) in .ps1/.psm1 files, ignoring
     brackets inside strings and comments.

Exit code is non-zero if any check fails.

Catalog contract:
  {
    "version": "2.1.0.1",
    "profiles": ["Safe", "Balanced", "Gaming", "Lightweight"],
    "tweaks": [
      {
        "id": "<unique kebab-case>",
        "category": str,
        "name": str (English),
        "nameVi": str (Vietnamese),
        "description": str (English),
        "descriptionVi": str (Vietnamese),
        "risk": "Low" | "Medium" | "High",
        "profiles": [<subset of profiles>; empty = manual only],
        "requiresReboot": bool,
        "reversible": bool,
        "conflicts": [<tweak ids that must not be selected together>],
        "actions": [ { "type": <action type>, ...params } ]
      }
    ]
  }

Action types and their required parameters:
  registry      path (HKCU:\\... or HKLM:\\...), name, value,
                valueType in {DWord, String, QWord, Binary,
                              MultiString, ExpandString}
  service       name, startupType in {Disabled, Manual, Automatic}
  scheduledTask taskPath, taskName, state == "Disabled"
  powerPlan     scheme in {HighPerformance, UltimatePerformance}
  command       command in {flushDns, cleanTemp, disableHibernation,
                            disableMemoryCompression,
                            disableReservedStorage}
  appx          packageName
  powerSetting  subgroup + setting GUIDs from the engine allowlist,
                integer acValue (optional integer dcValue)
  bcdedit       element in {disabledynamictick, useplatformclock},
                value "yes"/"no" or null (delete the value)

Safety rules:
  * A Medium/High risk tweak must not be in the Safe profile.
  * A non-reversible tweak must be Medium risk or higher.
  * High risk tweaks live ONLY in the "⚠️ Dangerous (Advanced)"
    category, belong to NO profile (manual only), their English
    description must start with "WARNING:", and their Vietnamese
    descriptionVi must start with "CẢNH BÁO:".
  * The Dangerous category contains only High risk tweaks.
  * The catalog holds at least 140 tweaks.
  * "conflicts" entries reference existing tweaks, are symmetric,
    never self-reference, and no single profile contains both sides
    of a conflict pair.
  * 2.1.0.1 feature surface exists: CLI script, and the engine exports
    the state/conflict/benchmark/startup/DNS/restore-point/update
    functions the GUI and CLI call.
"""

import json
import re
import sys
from collections import Counter
from pathlib import Path

REPO_ROOT = Path(__file__).resolve().parent.parent
CATALOG_PATH = REPO_ROOT / "src" / "tweaks.json"

EXPECTED_VERSION = "2.1.0.1"
EXPECTED_PROFILES = ["Safe", "Balanced", "Gaming", "Lightweight"]
RISKS = ("Low", "Medium", "High")
REGISTRY_VALUE_TYPES = (
    "DWord",
    "String",
    "QWord",
    "Binary",
    "MultiString",
    "ExpandString",
)
SERVICE_STARTUP_TYPES = ("Disabled", "Manual", "Automatic")
POWER_PLAN_SCHEMES = ("HighPerformance", "UltimatePerformance")
COMMAND_ALLOWLIST = (
    "flushDns",
    "cleanTemp",
    "disableHibernation",
    "disableMemoryCompression",
    "disableReservedStorage",
)
DANGEROUS_CATEGORY = "⚠️ Dangerous (Advanced)"
MIN_TWEAKS = 140
# Allowlisted power settings: subgroup GUID -> setting GUIDs.
# Must mirror $script:AllowedPowerSettings in src/AutoOptimize.psm1.
ALLOWED_POWER_SETTINGS = {
    # processor: core parking, min/max state, cooling policy
    "54533251-82be-4824-96c1-47b60b740d00": {
        "0cc5b647-c1df-4637-891a-dec35c318583",
        "893dee8e-2bef-41e0-89c6-b55d0929964c",
        "bc5038f7-23e0-4960-96da-33abaf5935ec",
        "94d3a615-a899-4ac5-ae2b-e4d8f634367f",
    },
    "2a737441-1930-4402-8d77-b2bebba308a3": {
        "48e6b7a6-50f5-4782-a5dd-921323c3a57"
    },
    "501a4d13-42af-4429-9fd1-a8218c268e20": {
        "ee12f906-d277-404b-b6da-e5fa1a576df5"
    },
    # sleep: sleep timeout, wake timers
    "238c9fa8-0aad-41ed-83f4-97be242c8f20": {
        "29f6c1db-86da-48c5-9fdb-f2b67b1f44da",
        "bd3b718a-0680-4d9d-8ab2-e1d2b4ac806d",
    },
    "7516b95f-f776-4464-8c53-06167f40cc99": {
        "3c0bc021-c8a8-4e07-a973-6b14cbcb2b7e"
    },
    "4f971e89-eebd-4455-a8de-9e59040e7347": {
        "5ca83367-6e45-459f-a27b-476b1d01c936"
    },
    "0012ee47-9041-4b5d-9b77-535fba8b1442": {
        "6738e2c4-e8a5-4a42-b16a-e040e769756e"
    },
    "19cbb8fa-5279-450e-9fac-8a3d5fedd0c1": {
        "12bbebe6-58d6-4636-95bb-3217ef867c1a"
    },
}
ALLOWED_BCD_ELEMENTS = ("disabledynamictick", "useplatformclock")
ACTION_TYPES = (
    "registry",
    "service",
    "scheduledTask",
    "powerPlan",
    "command",
    "appx",
    "powerSetting",
    "bcdedit",
)

KEBAB_CASE_RE = re.compile(r"^[a-z0-9]+(-[a-z0-9]+)*$")

# Forbidden strings (matched case-insensitively). Policy: even the
# Dangerous category must never permanently disable Defender, the
# firewall or UAC, delete the pagefile, force an MTU, use per-interface
# Nagle hacks, or embed a hard-coded password -- those open security
# holes or break networking without credible optimization benefit.
# Timer/priority/responsiveness tweaks are allowed ONLY as High-risk
# Dangerous entries (enforced by the catalog rules below).
FORBIDDEN_STRINGS = (
    "DisableRealtimeMonitoring",
    "DisableAntiSpyware",
    "Set-MpPreference",
    "netsh advfirewall set allprofiles state off",
    "EnableLUA",
    "TcpAckFrequency",
    "TCPNoDelay",
    "PagingFiles",
    "set subinterface",
    "anhyeuem",
)

SCAN_EXTENSIONS = {".ps1", ".psm1", ".bat", ".json"}
# Directories never scanned: tests/ names the forbidden strings on
# purpose; docs/ (incl. docs/AUDIT) may mention rejected tweaks;
# .git is not project content.
SCAN_EXCLUDED_DIRS = {"tests", "docs", ".git", "__pycache__"}
# README/CHANGELOG may mention rejected tweaks too (they are .md, so
# already outside SCAN_EXTENSIONS; excluded explicitly for clarity).
SCAN_EXCLUDED_FILES = {"README.md", "CHANGELOG.md"}


class Reporter:
    def __init__(self):
        self.errors = []

    def error(self, message):
        self.errors.append(message)
        print("ERROR: " + message)

    def warn(self, message):
        print("WARNING: " + message)


def is_nonempty_str(value):
    return isinstance(value, str) and value.strip() != ""


def check_required_str(reporter, obj, field, where):
    """Return the string value, or None after reporting an error."""
    if field not in obj:
        reporter.error("%s: missing required field '%s'" % (where, field))
        return None
    value = obj[field]
    if not is_nonempty_str(value):
        reporter.error(
            "%s: field '%s' must be a non-empty string, got %r"
            % (where, field, value)
        )
        return None
    return value


def validate_action(reporter, action, where):
    if not isinstance(action, dict):
        reporter.error("%s: action must be an object, got %r" % (where, action))
        return

    action_type = action.get("type")
    if action_type not in ACTION_TYPES:
        reporter.error(
            "%s: unsupported action type %r (supported: %s)"
            % (where, action_type, ", ".join(ACTION_TYPES))
        )
        return

    if action_type == "registry":
        path = check_required_str(reporter, action, "path", where)
        if path is not None and not (
            path.startswith("HKCU:\\") or path.startswith("HKLM:\\")
        ):
            reporter.error(
                "%s: registry path must start with 'HKCU:\\' or "
                "'HKLM:\\', got %r" % (where, path)
            )
        check_required_str(reporter, action, "name", where)
        if "value" not in action:
            reporter.error("%s: registry action missing required field 'value'" % where)
        value_type = check_required_str(reporter, action, "valueType", where)
        if value_type is not None and value_type not in REGISTRY_VALUE_TYPES:
            reporter.error(
                "%s: valueType must be one of %s, got %r"
                % (where, ", ".join(REGISTRY_VALUE_TYPES), value_type)
            )
        elif value_type is not None and "value" in action:
            validate_registry_value(reporter, value_type, action["value"], where)

    elif action_type == "service":
        check_required_str(reporter, action, "name", where)
        startup_type = check_required_str(reporter, action, "startupType", where)
        if startup_type is not None and startup_type not in SERVICE_STARTUP_TYPES:
            reporter.error(
                "%s: startupType must be one of %s, got %r"
                % (where, ", ".join(SERVICE_STARTUP_TYPES), startup_type)
            )

    elif action_type == "scheduledTask":
        check_required_str(reporter, action, "taskPath", where)
        check_required_str(reporter, action, "taskName", where)
        state = check_required_str(reporter, action, "state", where)
        if state is not None and state != "Disabled":
            reporter.error(
                "%s: scheduledTask state must be 'Disabled', got %r" % (where, state)
            )

    elif action_type == "powerPlan":
        scheme = check_required_str(reporter, action, "scheme", where)
        if scheme is not None and scheme not in POWER_PLAN_SCHEMES:
            reporter.error(
                "%s: scheme must be one of %s, got %r"
                % (where, ", ".join(POWER_PLAN_SCHEMES), scheme)
            )

    elif action_type == "command":
        command = check_required_str(reporter, action, "command", where)
        if command is not None and command not in COMMAND_ALLOWLIST:
            reporter.error(
                "%s: command %r is not in the allowlist (%s)"
                % (where, command, ", ".join(COMMAND_ALLOWLIST))
            )

    elif action_type == "appx":
        check_required_str(reporter, action, "packageName", where)

    elif action_type == "powerSetting":
        subgroup = check_required_str(reporter, action, "subgroup", where)
        setting = check_required_str(reporter, action, "setting", where)
        if subgroup is not None and setting is not None:
            allowed = ALLOWED_POWER_SETTINGS.get(subgroup.lower(), set())
            if setting.lower() not in allowed:
                reporter.error(
                    "%s: power setting %s/%s is not in the allowlist"
                    % (where, subgroup, setting)
                )
        for field in ("acValue", "dcValue"):
            if field == "acValue" and field not in action:
                reporter.error(
                    "%s: powerSetting action missing 'acValue'" % where
                )
            elif field in action and (
                isinstance(action[field], bool)
                or not isinstance(action[field], int)
                or not 0 <= action[field] <= 86400
            ):
                reporter.error(
                    "%s: powerSetting %s must be an integer 0-86400 (percent, enum, or seconds), got %r"
                    % (where, field, action[field])
                )

    elif action_type == "bcdedit":
        element = check_required_str(reporter, action, "element", where)
        if element is not None and element not in ALLOWED_BCD_ELEMENTS:
            reporter.error(
                "%s: BCD element %r is not in the allowlist (%s)"
                % (where, element, ", ".join(ALLOWED_BCD_ELEMENTS))
            )
        if "value" not in action:
            reporter.error(
                "%s: bcdedit action missing 'value' (use null to delete)"
                % where
            )
        elif action["value"] not in (None, "yes", "no"):
            reporter.error(
                "%s: bcdedit value must be 'yes', 'no' or null, got %r"
                % (where, action["value"])
            )


def validate_registry_value(reporter, value_type, value, where):
    """Light type sanity check of a registry value against its valueType."""
    if value_type in ("DWord", "QWord"):
        # bool is a subclass of int in Python; exclude it explicitly.
        if isinstance(value, bool) or not isinstance(value, int):
            reporter.error(
                "%s: %s value must be an integer, got %r"
                % (where, value_type, value)
            )
    elif value_type in ("String", "ExpandString"):
        if not isinstance(value, str):
            reporter.error(
                "%s: %s value must be a string, got %r"
                % (where, value_type, value)
            )
    elif value_type == "MultiString":
        if not isinstance(value, list) or not all(
            isinstance(item, str) for item in value
        ):
            reporter.error(
                "%s: MultiString value must be a list of strings, got %r"
                % (where, value)
            )
    elif value_type == "Binary":
        ok = isinstance(value, str) or (
            isinstance(value, list)
            and all(
                isinstance(item, int)
                and not isinstance(item, bool)
                and 0 <= item <= 255
                for item in value
            )
        )
        if not ok:
            reporter.error(
                "%s: Binary value must be a list of bytes (0-255) "
                "or a string, got %r" % (where, value)
            )


def validate_catalog(reporter):
    """Validate src/tweaks.json. Returns the parsed catalog or None."""
    if not CATALOG_PATH.is_file():
        reporter.error("catalog not found: %s" % CATALOG_PATH)
        return None

    try:
        text = CATALOG_PATH.read_text(encoding="utf-8-sig")
    except OSError as exc:
        reporter.error("cannot read %s: %s" % (CATALOG_PATH, exc))
        return None

    try:
        catalog = json.loads(text)
    except json.JSONDecodeError as exc:
        reporter.error("%s is not valid JSON: %s" % (CATALOG_PATH, exc))
        return None

    if not isinstance(catalog, dict):
        reporter.error("catalog root must be a JSON object, got %r" % type(catalog))
        return None

    version = catalog.get("version")
    if version != EXPECTED_VERSION:
        reporter.error(
            "catalog version must be %r, got %r" % (EXPECTED_VERSION, version)
        )

    profiles = catalog.get("profiles")
    if not isinstance(profiles, list) or not all(
        isinstance(p, str) for p in profiles
    ):
        reporter.error("catalog 'profiles' must be a list of strings")
        profiles = []
    elif sorted(profiles) != sorted(EXPECTED_PROFILES):
        reporter.error(
            "catalog 'profiles' must be %r, got %r" % (EXPECTED_PROFILES, profiles)
        )
    known_profiles = set(profiles) if profiles else set(EXPECTED_PROFILES)

    tweaks = catalog.get("tweaks")
    if not isinstance(tweaks, list):
        reporter.error("catalog 'tweaks' must be a list")
        return catalog
    if not tweaks:
        reporter.error("catalog 'tweaks' is empty")
    if len(tweaks) < MIN_TWEAKS:
        reporter.error(
            "catalog must contain at least %d tweaks, got %d"
            % (MIN_TWEAKS, len(tweaks))
        )

    seen_ids = {}
    for index, tweak in enumerate(tweaks):
        where = "tweaks[%d]" % index
        if not isinstance(tweak, dict):
            reporter.error("%s: tweak must be an object, got %r" % (where, tweak))
            continue

        tweak_id = tweak.get("id")
        if is_nonempty_str(tweak_id):
            where = "tweak '%s'" % tweak_id
            if not KEBAB_CASE_RE.match(tweak_id):
                reporter.error(
                    "%s: id must be kebab-case ([a-z0-9] and single "
                    "hyphens), got %r" % (where, tweak_id)
                )
            if tweak_id in seen_ids:
                reporter.error(
                    "%s: duplicate id (first seen at tweaks[%d])"
                    % (where, seen_ids[tweak_id])
                )
            else:
                seen_ids[tweak_id] = index
        else:
            reporter.error("%s: 'id' must be a non-empty string" % where)

        check_required_str(reporter, tweak, "category", where)
        check_required_str(reporter, tweak, "name", where)
        check_required_str(reporter, tweak, "nameVi", where)
        check_required_str(reporter, tweak, "description", where)
        check_required_str(reporter, tweak, "descriptionVi", where)

        risk = tweak.get("risk")
        if risk not in RISKS:
            reporter.error(
                "%s: risk must be one of %s, got %r"
                % (where, ", ".join(RISKS), risk)
            )

        tweak_profiles = tweak.get("profiles")
        if not isinstance(tweak_profiles, list) or not all(
            isinstance(p, str) for p in tweak_profiles
        ):
            reporter.error(
                "%s: 'profiles' must be a list of profile names "
                "(empty list = manual only)" % where
            )
            tweak_profiles = []
        else:
            unknown = [p for p in tweak_profiles if p not in known_profiles]
            if unknown:
                reporter.error(
                    "%s: unknown profile(s) %r (known: %s)"
                    % (where, unknown, ", ".join(sorted(known_profiles)))
                )
            if len(set(tweak_profiles)) != len(tweak_profiles):
                reporter.error("%s: 'profiles' contains duplicates" % where)

        for flag in ("requiresReboot", "reversible"):
            if not isinstance(tweak.get(flag), bool):
                reporter.error(
                    "%s: '%s' must be a boolean, got %r"
                    % (where, flag, tweak.get(flag))
                )

        conflicts = tweak.get("conflicts")
        if not isinstance(conflicts, list) or not all(
            isinstance(c, str) for c in conflicts
        ):
            reporter.error(
                "%s: 'conflicts' must be a list of tweak ids" % where
            )
            conflicts = []
        elif len(set(conflicts)) != len(conflicts):
            reporter.error("%s: 'conflicts' contains duplicates" % where)
        if tweak_id in conflicts:
            reporter.error("%s: tweak must not conflict with itself" % where)

        # Safety rules.
        if risk in ("Medium", "High") and "Safe" in tweak_profiles:
            reporter.error(
                "%s: %s-risk tweak must not be in the Safe profile"
                % (where, risk)
            )
        if tweak.get("reversible") is False and risk == "Low":
            reporter.error(
                "%s: non-reversible tweak must be Medium risk or "
                "higher, got 'Low'" % where
            )
        # Dangerous-category rules.
        category = tweak.get("category")
        if risk == "High":
            if category != DANGEROUS_CATEGORY:
                reporter.error(
                    "%s: High-risk tweak must be in category %r, got %r"
                    % (where, DANGEROUS_CATEGORY, category)
                )
            if tweak_profiles:
                reporter.error(
                    "%s: High-risk tweak must not belong to any "
                    "profile (manual only), got %r" % (where, tweak_profiles)
                )
            description = tweak.get("description")
            if not (isinstance(description, str)
                    and description.startswith("WARNING:")):
                reporter.error(
                    "%s: High-risk tweak description must start "
                    "with 'WARNING:'" % where
                )
            description_vi = tweak.get("descriptionVi")
            if not (isinstance(description_vi, str)
                    and description_vi.startswith("CẢNH BÁO:")):
                reporter.error(
                    "%s: High-risk tweak descriptionVi must start "
                    "with 'CẢNH BÁO:'" % where
                )
        if category == DANGEROUS_CATEGORY and risk != "High":
            reporter.error(
                "%s: category %r may only contain High-risk tweaks, "
                "got risk %r" % (where, DANGEROUS_CATEGORY, risk)
            )

        actions = tweak.get("actions")
        if not isinstance(actions, list) or not actions:
            reporter.error("%s: 'actions' must be a non-empty list" % where)
        else:
            for action_index, action in enumerate(actions):
                validate_action(
                    reporter,
                    action,
                    "%s actions[%d]" % (where, action_index),
                )

    # Cross-tweak conflict checks (existence, symmetry, profile overlap).
    by_id = {
        t.get("id"): t for t in tweaks
        if isinstance(t, dict) and is_nonempty_str(t.get("id"))
    }
    for tweak_id, tweak in by_id.items():
        for other_id in tweak.get("conflicts") or []:
            other = by_id.get(other_id)
            if other is None:
                reporter.error(
                    "tweak '%s': conflict references unknown tweak %r"
                    % (tweak_id, other_id)
                )
                continue
            if tweak_id not in (other.get("conflicts") or []):
                reporter.error(
                    "tweak '%s': conflict with '%s' is not symmetric"
                    % (tweak_id, other_id)
                )
            shared = set(tweak.get("profiles") or []) & set(
                other.get("profiles") or []
            )
            if shared:
                reporter.error(
                    "tweaks '%s' and '%s' conflict but share profile(s) %r"
                    % (tweak_id, other_id, sorted(shared))
                )

    return catalog


def validate_feature_surface(reporter):
    """2.1.0.1: CLI exists and engine/GUI expose the new feature surface."""
    cli_path = REPO_ROOT / "src" / "AutoOptimize.CLI.ps1"
    if not cli_path.is_file():
        reporter.error("missing CLI script: src/AutoOptimize.CLI.ps1")
    engine_path = REPO_ROOT / "src" / "AutoOptimize.psm1"
    gui_path = REPO_ROOT / "src" / "AutoOptimize.GUI.ps1"
    engine = read_text_lenient(reporter, engine_path) or ""
    gui = read_text_lenient(reporter, gui_path) or ""
    for name in (
        "Get-AOTweakState", "Get-AOTweakConflicts", "Export-AOSelection",
        "Import-AOSelection", "Get-AOBenchmarkSnapshot",
        "Save-AOBenchmarkSnapshot", "Get-AOStartupApps",
        "Set-AOStartupAppEnabled", "Test-AODnsLatency", "Set-AODnsServer",
        "Reset-AODnsServer", "Get-AORestorePoints", "Test-AOUpdate", "Get-AOHealthScore",
        "Get-AOCacheCleanupPreview", "Invoke-AOCacheCleanup",
    ):
        if ("function %s" % name) not in engine:
            reporter.error("engine is missing function %s" % name)
        if name not in engine.split("Export-ModuleMember")[-1]:
            reporter.error("engine does not export %s" % name)
    for control in (
        "RiskFilter", "RefreshStateButton", "ExportButton", "ImportButton",
        "BenchmarkButton", "StartupButton", "DnsButton",
        "RestorePointsButton", "UpdateButton", "LanguageButton",
        "HealthButton", "CacheCleanupButton",
    ):
        if control not in gui:
            reporter.error("GUI is missing control %s" % control)


def iter_project_files():
    """Yield scannable project files (excluding tests/, docs/, .git/)."""
    for path in sorted(REPO_ROOT.rglob("*")):
        if not path.is_file():
            continue
        relative_parts = path.relative_to(REPO_ROOT).parts
        if any(part in SCAN_EXCLUDED_DIRS for part in relative_parts[:-1]):
            continue
        if path.name in SCAN_EXCLUDED_FILES:
            continue
        if path.suffix.lower() in SCAN_EXTENSIONS:
            yield path


def read_text_lenient(reporter, path):
    try:
        return path.read_text(encoding="utf-8-sig", errors="replace")
    except OSError as exc:
        reporter.error("cannot read %s: %s" % (path, exc))
        return None


def scan_forbidden_strings(reporter, files):
    lowered_forbidden = [s.lower() for s in FORBIDDEN_STRINGS]
    for path in files:
        text = read_text_lenient(reporter, path)
        if text is None:
            continue
        lowered = text.lower()
        for forbidden, lowered_forbidden_str in zip(
            FORBIDDEN_STRINGS, lowered_forbidden
        ):
            start = 0
            while True:
                pos = lowered.find(lowered_forbidden_str, start)
                if pos == -1:
                    break
                line_no = lowered.count("\n", 0, pos) + 1
                reporter.error(
                    "%s:%d: forbidden string %r found"
                    % (path.relative_to(REPO_ROOT), line_no, forbidden)
                )
                start = pos + len(lowered_forbidden_str)


OPEN_TO_CLOSE = {"{": "}", "(": ")", "[": "]"}
CLOSE_TO_OPEN = {v: k for k, v in OPEN_TO_CLOSE.items()}


def check_bracket_balance(reporter, path):
    """
    Check {}, () and [] balance in a PowerShell file, ignoring brackets
    inside single/double-quoted strings, here-strings, line comments
    (# ...) and block comments (<# ... #>).

    This is a lightweight lexer, not a full PowerShell parser (CI also
    runs the real parser). It is deliberately conservative so ordinary
    PowerShell code with brackets inside strings does not false-positive:
      * '...'  -- '' is an escaped quote
      * "..."  -- `x and "" are escaped characters/quotes; brackets
                  inside (including $(...) subexpressions, which are
                  self-balanced) are ignored
      * @'...'@ / @"..."@ here-strings end at a line starting with '@ / "@
      * # starts a line comment at line start, after whitespace, or
        right after one of ;{|(=  (so e.g. an argument containing '#'
        with no space before it is not mistaken for a comment, while
        "$x = 1 # don't" is)
      * a backtick outside a string escapes the next character
    """
    text = read_text_lenient(reporter, path)
    if text is None:
        return

    rel = path.relative_to(REPO_ROOT)
    stack = []  # list of (char, line_no)
    i = 0
    line_no = 1
    n = len(text)
    state = "code"  # code | sq | dq | line_comment | block_comment
    #            | here_sq | here_dq
    block_comment_depth = 0
    prev_significant = ""  # last non-whitespace char seen in code state

    while i < n:
        ch = text[i]
        nxt = text[i + 1] if i + 1 < n else ""

        if ch == "\n":
            line_no += 1
            if state == "line_comment":
                state = "code"
            i += 1
            continue

        if state == "line_comment":
            i += 1
            continue

        if state == "block_comment":
            if ch == "<" and nxt == "#":
                block_comment_depth += 1
                i += 2
                continue
            if ch == "#" and nxt == ">":
                block_comment_depth -= 1
                i += 2
                if block_comment_depth <= 0:
                    state = "code"
                continue
            i += 1
            continue

        if state == "sq":
            if ch == "'":
                if nxt == "'":  # escaped quote ''
                    i += 2
                    continue
                state = "code"
                prev_significant = "'"
            i += 1
            continue

        if state == "dq":
            if ch == "`":  # escape next character (incl. `")
                if nxt == "\n":
                    line_no += 1
                i += 2
                continue
            if ch == '"':
                if nxt == '"':  # escaped quote ""
                    i += 2
                    continue
                state = "code"
                prev_significant = '"'
            i += 1
            continue

        if state in ("here_sq", "here_dq"):
            # A here-string ends with '@ or "@ at the very start of a line.
            at_line_start = i == 0 or text[i - 1] == "\n"
            terminator = "'@" if state == "here_sq" else '"@'
            if at_line_start and text.startswith(terminator, i):
                state = "code"
                prev_significant = terminator[0]
                i += 2
                continue
            i += 1
            continue

        # state == "code"
        if ch in " \t\r":
            i += 1
            continue

        if ch == "`":  # escape / line continuation outside a string
            if nxt == "\n":
                line_no += 1
            i += 2
            continue

        if ch == "<" and nxt == "#":
            state = "block_comment"
            block_comment_depth = 1
            i += 2
            continue

        if ch == "#" and (
            i == 0
            or text[i - 1] in " \t\r\n"
            or prev_significant == ""
            or prev_significant in ";{|(=)}]\"'"
        ):
            state = "line_comment"
            i += 1
            continue

        if ch == "@" and nxt in ("'", '"'):
            # Here-string only if the rest of the line is blank.
            rest_of_line = text[i + 2 :].split("\n", 1)[0]
            if rest_of_line.strip() == "":
                state = "here_sq" if nxt == "'" else "here_dq"
                i += 2
                continue
            # Otherwise it is an array @(...) / hashtable @{...} or a
            # splat @var followed by a string; fall through to normal
            # handling of '@'.

        if ch == "'":
            state = "sq"
            i += 1
            continue

        if ch == '"':
            state = "dq"
            i += 1
            continue

        if ch in OPEN_TO_CLOSE:
            stack.append((ch, line_no))
        elif ch in CLOSE_TO_OPEN:
            if not stack:
                reporter.error(
                    "%s:%d: unmatched closing bracket %r"
                    % (rel, line_no, ch)
                )
            elif stack[-1][0] != CLOSE_TO_OPEN[ch]:
                open_ch, open_line = stack.pop()
                reporter.error(
                    "%s:%d: closing bracket %r does not match %r "
                    "opened at line %d" % (rel, line_no, ch, open_ch, open_line)
                )
            else:
                stack.pop()

        prev_significant = ch
        i += 1

    if state in ("sq", "dq", "here_sq", "here_dq"):
        reporter.error("%s: unterminated string (state at EOF: %s)" % (rel, state))
    elif state == "block_comment":
        reporter.error("%s: unterminated block comment <# ... #>" % rel)

    for open_ch, open_line in stack:
        reporter.error(
            "%s:%d: unclosed bracket %r" % (rel, open_line, open_ch)
        )


def print_summary(catalog):
    if not isinstance(catalog, dict) or not isinstance(
        catalog.get("tweaks"), list
    ):
        print("\nSummary: catalog unavailable, no counts to report.")
        return

    tweaks = [t for t in catalog["tweaks"] if isinstance(t, dict)]
    by_risk = Counter(t.get("risk") for t in tweaks)
    by_profile = Counter()
    manual_only = 0
    for tweak in tweaks:
        profiles = tweak.get("profiles")
        if isinstance(profiles, list) and profiles:
            for profile in profiles:
                by_profile[profile] += 1
        else:
            manual_only += 1

    print("\nSummary")
    print("  Total tweaks: %d" % len(tweaks))
    print("  By profile:")
    for profile in EXPECTED_PROFILES:
        print("    %-12s %d" % (profile, by_profile.get(profile, 0)))
    for profile in sorted(set(by_profile) - set(EXPECTED_PROFILES)):
        print("    %-12s %d (unknown profile)" % (profile, by_profile[profile]))
    print("    %-12s %d" % ("(manual only)", manual_only))
    dangerous = sum(
        1 for t in tweaks if t.get("category") == DANGEROUS_CATEGORY
    )
    print("  Dangerous (Advanced): %d" % dangerous)
    conflict_pairs = sum(
        len(t.get("conflicts") or []) for t in tweaks
    ) // 2
    print("  Conflict pairs: %d" % conflict_pairs)
    print("  By risk:")
    for risk in RISKS:
        print("    %-12s %d" % (risk, by_risk.get(risk, 0)))
    for risk in sorted(
        str(r) for r in set(by_risk) - set(RISKS) if r is not None
    ):
        print("    %-12s %d (unknown risk)" % (risk, by_risk[risk]))


def main():
    reporter = Reporter()
    print("Validating Auto Optimize %s catalog in %s" % (EXPECTED_VERSION, REPO_ROOT))

    catalog = validate_catalog(reporter)
    validate_feature_surface(reporter)

    files = list(iter_project_files())
    print(
        "Scanning %d file(s) (.ps1/.psm1/.bat/.json, excluding "
        "tests/ and docs/) for forbidden strings..." % len(files)
    )
    scan_forbidden_strings(reporter, files)

    ps_files = [p for p in files if p.suffix.lower() in (".ps1", ".psm1")]
    print("Checking bracket balance in %d PowerShell file(s)..." % len(ps_files))
    for path in ps_files:
        check_bracket_balance(reporter, path)

    print_summary(catalog)

    if reporter.errors:
        print("\nFAILED: %d error(s) found." % len(reporter.errors))
        return 1
    print("\nOK: catalog and static checks passed.")
    return 0


if __name__ == "__main__":
    sys.exit(main())
