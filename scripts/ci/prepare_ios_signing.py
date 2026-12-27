#!/usr/bin/env python3
"""Install target-specific profiles and use the same mapping for archive and export."""
from pathlib import Path
import os
import plistlib
import re
import shutil
import sys
from uuid import UUID


APP = "com.vertex.cortex"
BUNDLES = (APP, APP + ".CortexQuickChatSchemaHomeWidget", APP + ".CortexTasksSchemaHomeWidget")
SHARE = APP + ".CortexShare"
GROUP = "group.com.vertex.cortex"


def configure_passkeys(entitlements):
    # Only the optional passkey domain may be omitted in the CI checkout.
    key = "com.apple.developer.associated-domains"
    if key in entitlements or not os.environ.get("GITHUB_ENV"):
        return
    path = Path("ios/Runner/Runner.entitlements")
    runner = plistlib.loads(path.read_bytes())
    if runner.get(key) != ["webcredentials:vertexishere.com"]:
        raise SystemExit("Unexpected Associated Domains configuration; check the Runner profile")
    del runner[key]
    path.write_bytes(plistlib.dumps(runner))
    with open(os.environ["GITHUB_ENV"], "a", encoding="utf-8") as env:
        env.write("CORTEX_DISABLE_IOS_PASSKEYS=true\n")
    print("::notice::iOS passkeys unavailable: distribution profile lacks Associated Domains.")


def main(paths):
    share = len(paths) in (2, 4)
    widget_count = len(paths) - 1 - int(share)
    if widget_count not in (0, 2):
        raise SystemExit("Expected a Runner profile, optionally followed by both widget profiles.")
    bundles = BUNDLES[:1 + widget_count] + ((SHARE,) if share else ())

    teams = set()
    profiles = {}
    profile_ids = {}
    for bundle, path in zip(bundles, paths):
        profile = plistlib.loads(path.with_suffix(".plist").read_bytes())
        team = profile["TeamIdentifier"][0]
        teams.add(team)
        if not re.fullmatch(r"[A-Z0-9]{10}", team):
            raise SystemExit(f"{bundle}: invalid TeamIdentifier")
        entitlements = profile["Entitlements"]
        identifiers = [prefix + "." + bundle for prefix in profile["ApplicationIdentifierPrefix"]]
        if entitlements.get("application-identifier") not in identifiers:
            raise SystemExit(f"{bundle}: supplied profile is for another bundle ID")
        groups = entitlements.get("com.apple.security.application-groups", [])
        if bundle == APP:
            app_has_group = GROUP in groups
            configure_passkeys(entitlements)
        if len(bundles) > 1 and GROUP not in groups:
            raise SystemExit(f"{bundle}: regenerate the distribution profile with App Group {GROUP}")
        name = profile["Name"]
        if not name or any(c in name for c in ('"', "\\", "\n", "\r")):
            raise SystemExit(f"{bundle}: invalid profile name")
        profiles[bundle] = name
        profile_ids[bundle] = str(UUID(profile["UUID"])).upper()
    if len(teams) != 1:
        raise SystemExit("All profiles must belong to the same Apple Developer team.")
    team = teams.pop()

    project = Path("ios/Runner.xcodeproj/project.pbxproj")
    counts = dict.fromkeys(bundles, 0)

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

    if len(bundles) < 4:
        # Detach the explicit dependencies and embedded products from Runner in
        # this CI checkout. Other targets, configurations and schemes stay intact.
        for widget_bundle in BUNDLES[1:] + (SHARE,):
            if widget_bundle in profiles:
                continue
            widget = re.escape(widget_bundle.split(".")[-1])
            dep = re.search(
                rf'([A-F0-9]+) /\* PBXTargetDependency \*/ = \{{[^}}]*'
                rf'target = [A-F0-9]+ /\* {widget} \*/;', edited)
            if not dep:
                raise SystemExit(f"Cannot locate dependency for {widget_bundle}")
            for reference in (rf'{dep[1]} /\* PBXTargetDependency \*/',
                              rf'[A-F0-9]+ /\* {widget}\.appex in Embed Foundation Extensions \*/'):
                edited, hits = re.subn(rf'^[ \t]+{reference},\n', '', edited, flags=re.M)
                if hits != 1:
                    raise SystemExit(f"Cannot detach {widget_bundle} from Runner")

        if not app_has_group:
            entitlements_path = Path("ios/Runner/Runner.entitlements")
            runner = plistlib.loads(entitlements_path.read_bytes())
            groups = runner.get("com.apple.security.application-groups", [])
            if GROUP in groups:
                groups.remove(GROUP)
                if not groups:
                    del runner["com.apple.security.application-groups"]
                entitlements_path.write_bytes(plistlib.dumps(runner))

    directory = Path.home() / "Library/Developer/Xcode/UserData/Provisioning Profiles"
    directory.mkdir(parents=True, exist_ok=True)
    for bundle, path in zip(bundles, paths):
        shutil.copy2(path, directory / (profile_ids[bundle] + ".mobileprovision"))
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
