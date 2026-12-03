#!/usr/bin/env python3
"""Install target-specific profiles and use the same mapping for archive and export."""
from pathlib import Path
import plistlib
import re
import shutil
import sys
from uuid import UUID


APP = "com.vertex.cortex"
BUNDLES = (APP, APP + ".CortexQuickChatSchemaHomeWidget", APP + ".CortexTasksSchemaHomeWidget")
GROUP = "group.com.vertex.cortex"


def main(paths):
    if len(paths) != len(BUNDLES):
        raise SystemExit("Expected profiles for Runner, Quick Chat and Tasks, in that order.")

    teams = set()
    profiles = {}
    for bundle, path in zip(BUNDLES, paths):
        profile = plistlib.loads(path.with_suffix(".plist").read_bytes())
        team = profile["TeamIdentifier"][0]
        teams.add(team)
        if not re.fullmatch(r"[A-Z0-9]{10}", team):
            raise SystemExit(f"{bundle}: invalid TeamIdentifier")
        entitlements = profile["Entitlements"]
        identifiers = [prefix + "." + bundle for prefix in profile["ApplicationIdentifierPrefix"]]
        if entitlements.get("application-identifier") not in identifiers:
            raise SystemExit(f"{bundle}: supplied profile is for another bundle ID")
        if GROUP not in entitlements.get("com.apple.security.application-groups", []):
            raise SystemExit(f"{bundle}: regenerate the distribution profile with App Group {GROUP}")
        profiles[bundle] = str(UUID(profile["UUID"])).upper()
    if len(teams) != 1:
        raise SystemExit("All three profiles must belong to the same Apple Developer team.")
    team = teams.pop()

    project = Path("ios/Runner.xcodeproj/project.pbxproj")
    counts = dict.fromkeys(BUNDLES, 0)

    def configure(match):
        settings = match.group()
        bundle = re.search(r"PRODUCT_BUNDLE_IDENTIFIER = ([^;]+);", settings)
        if not bundle or bundle[1] not in profiles:
            return settings
        bundle = bundle[1]
        for key, value in (("PROVISIONING_PROFILE_SPECIFIER", profiles[bundle]),
                           ("DEVELOPMENT_TEAM", team), ("CODE_SIGN_IDENTITY", "Apple Distribution")):
            pattern = rf'("{key}\[sdk=iphoneos\*\]" = )[^;]*;'
            settings, hits = re.subn(pattern, lambda m: f'{m[1]}"{value}";', settings)
            if hits != 1:
                raise SystemExit(f"{bundle}: expected one device setting for {key}")
        counts[bundle] += 1
        return settings

    edited = re.sub(r"buildSettings = \{.*?^\s*\};", configure,
                    project.read_text(encoding="utf-8"), flags=re.S | re.M)
    if not all(counts.values()):
        raise SystemExit(f"Missing Xcode target signing settings: {counts}")

    directory = Path.home() / "Library/MobileDevice/Provisioning Profiles"
    directory.mkdir(parents=True, exist_ok=True)
    for bundle, path in zip(BUNDLES, paths):
        shutil.copy2(path, directory / (profiles[bundle] + ".mobileprovision"))
    project.write_text(edited, encoding="utf-8")
    options = {
        "method": "app-store-connect",
        "signingStyle": "manual",
        "teamID": team,
        "destination": "export",
        "uploadSymbols": True,
        "provisioningProfiles": profiles,
    }
    Path("ios/ExportOptions.plist").write_bytes(plistlib.dumps(options))


if __name__ == "__main__":
    main([Path(arg) for arg in sys.argv[1:]])
