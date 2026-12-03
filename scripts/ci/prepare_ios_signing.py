#!/usr/bin/env python3
"""Validate and configure the App Store provisioning profiles for Cortex targets."""
from __future__ import annotations

from datetime import datetime, timezone
import plistlib
from pathlib import Path
import re
import shutil
import sys


TARGETS = (
    ("app", "com.vertex.cortex"),
    ("quick chat widget", "com.vertex.cortex.CortexQuickChatSchemaHomeWidget"),
    ("tasks widget", "com.vertex.cortex.CortexTasksSchemaHomeWidget"),
)


def _configuration_blocks(project: str):
    """Yield (start, end, text) for each PBXBuildConfiguration object."""
    marker = re.compile(r"(?m)^[ \t]*[A-F0-9]{24} /\* .*? \*/ = \{[ \t]*$")
    for match in marker.finditer(project):
        depth = 0
        end = None
        for line_match in re.finditer(r"[^\n]*\n?", project[match.start():]):
            line = line_match.group(0)
            depth += line.count("{") - line.count("}")
            if depth == 0 and line.strip().endswith("};"):
                end = match.start() + line_match.end()
                break
        if end is not None:
            yield match.start(), end, project[match.start():end]


def _validate_profile(path: str, bundle_id: str):
    with open(path, "rb") as fh:
        profile = plistlib.load(fh)
    try:
        team = profile["TeamIdentifier"][0]
        name = profile["Name"]
        uuid = profile["UUID"]
        expiration = profile["ExpirationDate"]
        app_identifier = profile["Entitlements"]["application-identifier"]
    except (KeyError, IndexError, TypeError) as error:
        raise SystemExit(f"ERROR: Provisioning profile for {bundle_id} is incomplete.") from error

    expected_identifier = f"{team}.{bundle_id}"
    if app_identifier != expected_identifier:
        raise SystemExit(
            f"ERROR: Provisioning profile for {bundle_id} has application ID "
            f"{app_identifier!r}; expected {expected_identifier!r}."
        )
    if not re.fullmatch(r"[A-Z0-9]{10}", team):
        raise SystemExit(f"ERROR: Invalid Apple Team ID in profile for {bundle_id}.")
    if not re.fullmatch(r"[A-Fa-f0-9-]{36}", uuid):
        raise SystemExit(f"ERROR: Invalid UUID in profile for {bundle_id}.")
    if not isinstance(expiration, datetime) or expiration.replace(tzinfo=timezone.utc) <= datetime.now(timezone.utc):
        raise SystemExit(f"ERROR: Provisioning profile for {bundle_id} is expired or has no expiry date.")
    if any(character in name for character in ['"', "\n", "\r", "\\"]):
        raise SystemExit(f"ERROR: Unexpected characters in profile name for {bundle_id}.")

    groups = profile.get("Entitlements", {}).get("com.apple.security.application-groups", [])
    if "group.com.vertex.cortex" not in groups:
        raise SystemExit(f"ERROR: Provisioning profile for {bundle_id} lacks Cortex's app group.")
    return {"team": team, "name": name, "uuid": uuid}


def _configure_target(project: str, bundle_id: str, profile_name: str, team: str) -> tuple[str, int]:
    output = []
    cursor = 0
    updated = 0
    bundle_pattern = re.compile(
        rf"(?m)^\s*PRODUCT_BUNDLE_IDENTIFIER = {re.escape(bundle_id)};\s*$"
    )
    profile_pattern = re.compile(
        r'("PROVISIONING_PROFILE_SPECIFIER\[sdk=iphoneos\*\]" = )"[^"]*";'
    )
    team_pattern = re.compile(r'("DEVELOPMENT_TEAM\[sdk=iphoneos\*\]" = )[A-Za-z0-9]*;')
    identity_pattern = re.compile(
        r'("CODE_SIGN_IDENTITY\[sdk=iphoneos\*\]" = )"[^"]*";'
    )

    for start, end, block in _configuration_blocks(project):
        if not bundle_pattern.search(block):
            continue
        block, profile_count = profile_pattern.subn(
            lambda match: f'{match.group(1)}"{profile_name}";', block
        )
        block, team_count = team_pattern.subn(lambda match: f"{match.group(1)}{team};", block)
        block, identity_count = identity_pattern.subn(
            lambda match: f'{match.group(1)}"Apple Distribution";', block
        )
        if profile_count != 1 or team_count != 1 or identity_count != 1:
            raise SystemExit(
                f"ERROR: Expected one iOS signing setting for {bundle_id}; "
                f"got profile={profile_count}, team={team_count}, identity={identity_count}."
            )
        output.append(project[cursor:start])
        output.append(block)
        cursor = end
        updated += 1
    output.append(project[cursor:])

    if updated < 3:
        raise SystemExit(f"ERROR: Expected Debug, Profile and Release configurations for {bundle_id}.")
    return "".join(output), updated


def main() -> None:
    if len(sys.argv) != 7:
        raise SystemExit(
            "Usage: prepare_ios_signing.py APP.plist APP.mobileprovision "
            "QUICK_CHAT.plist QUICK_CHAT.mobileprovision TASKS.plist TASKS.mobileprovision"
        )

    profiles = {}
    team_id = None
    for index, (label, bundle_id) in enumerate(TARGETS):
        profile = _validate_profile(sys.argv[1 + index * 2], bundle_id)
        if team_id is None:
            team_id = profile["team"]
        elif profile["team"] != team_id:
            raise SystemExit(f"ERROR: Apple Team ID differs in the {label} provisioning profile.")

        mobileprovision = Path(sys.argv[2 + index * 2])
        destination = (
            Path.home()
            / "Library"
            / "MobileDevice"
            / "Provisioning Profiles"
            / f"{profile['uuid']}.mobileprovision"
        )
        destination.parent.mkdir(parents=True, exist_ok=True)
        shutil.copy2(mobileprovision, destination)
        profiles[bundle_id] = profile["name"]

    project_path = Path("ios/Runner.xcodeproj/project.pbxproj")
    project = project_path.read_text(encoding="utf-8")
    total_configurations = 0
    for (_, bundle_id), profile_name in zip(TARGETS, profiles.values()):
        project, count = _configure_target(project, bundle_id, profile_name, team_id)
        total_configurations += count
    project_path.write_text(project, encoding="utf-8")

    options = {
        "method": "app-store-connect",
        "signingStyle": "manual",
        "teamID": team_id,
        "destination": "export",
        "uploadSymbols": True,
        "provisioningProfiles": profiles,
    }
    with open("ios/ExportOptions.plist", "wb") as fh:
        plistlib.dump(options, fh, sort_keys=False)
    print(
        "Validated and installed App Store profiles for the app and both widgets; "
        f"configured {total_configurations} Xcode targets."
    )


if __name__ == "__main__":
    main()
