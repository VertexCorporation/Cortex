#!/usr/bin/env python3
"""Regression tests for preparing the app and WidgetKit signing profiles."""
from __future__ import annotations

from datetime import datetime, timedelta, timezone
import os
from pathlib import Path
import plistlib
import sys
import tempfile
import unittest
from unittest.mock import patch

sys.path.insert(0, str(Path(__file__).parent))
import prepare_ios_signing


TEAM_ID = "ZTGTV53AJ7"


def _project() -> str:
    chunks = []
    for target_index, (_, bundle_id) in enumerate(prepare_ios_signing.TARGETS, 1):
        for config_index, config_name in enumerate(("Debug", "Profile", "Release"), 1):
            object_id = f"{target_index * 10 + config_index:024X}"
            chunks.append(
                f"""\t\t{object_id} /* {config_name} */ = {{
			isa = XCBuildConfiguration;
			buildSettings = {{
				"CODE_SIGN_IDENTITY[sdk=iphoneos*]" = "iPhone Distribution";
				"DEVELOPMENT_TEAM[sdk=iphoneos*]" = OLDTEAM1234;
				PRODUCT_BUNDLE_IDENTIFIER = {bundle_id};
				"PROVISIONING_PROFILE_SPECIFIER[sdk=iphoneos*]" = "Old Profile";
			}};
			name = {config_name};
		}};
"""
            )
    return "".join(chunks)


def _profile(bundle_id: str, profile_name: str, uuid_int: int) -> dict:
    return {
        "Name": profile_name,
        "UUID": f"00000000-0000-4000-8000-{uuid_int:012d}",
        "TeamIdentifier": [TEAM_ID],
        "ExpirationDate": datetime.now(timezone.utc) + timedelta(days=30),
        "Entitlements": {
            "application-identifier": f"{TEAM_ID}.{bundle_id}",
            "com.apple.security.application-groups": ["group.com.vertex.cortex"],
        },
    }


class PrepareIosSigningTests(unittest.TestCase):
    def test_matches_all_three_targets_in_the_real_xcode_project(self) -> None:
        repo_root = Path(__file__).parents[2]
        project = (repo_root / "ios/Runner.xcodeproj/project.pbxproj").read_text()
        for _, bundle_id in prepare_ios_signing.TARGETS:
            updated, count = prepare_ios_signing._configure_target(
                project, bundle_id, "Validated Profile", TEAM_ID
            )
            self.assertEqual(count, 3, bundle_id)
            self.assertEqual(
                updated.count('"PROVISIONING_PROFILE_SPECIFIER[sdk=iphoneos*]" = "Validated Profile";'),
                3,
                bundle_id,
            )

    def _make_inputs(self, root: Path, *, bad_quick_chat_id: bool = False) -> list[str]:
        args = ["prepare_ios_signing.py"]
        for index, (label, bundle_id) in enumerate(prepare_ios_signing.TARGETS, 1):
            plist_path = root / f"{label.replace(' ', '-')}.plist"
            mobileprovision_path = root / f"{label.replace(' ', '-')}.mobileprovision"
            actual_bundle_id = bundle_id
            if bad_quick_chat_id and label == "quick chat widget":
                actual_bundle_id = "com.vertex.cortex.wrong"
            plist_path.write_bytes(
                plistlib.dumps(_profile(actual_bundle_id, f"Cortex {label.title()}", index))
            )
            mobileprovision_path.write_bytes(f"profile-{label}".encode())
            args.extend([str(plist_path), str(mobileprovision_path)])
        return args

    def test_prepares_dedicated_profiles_for_each_app_bundle(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            (root / "ios/Runner.xcodeproj").mkdir(parents=True)
            (root / "ios/Runner.xcodeproj/project.pbxproj").write_text(_project())
            args = self._make_inputs(root)
            old_cwd = Path.cwd()
            try:
                os.chdir(root)
                with patch.object(Path, "home", return_value=root / "runner-home"):
                    with patch.object(sys, "argv", args):
                        prepare_ios_signing.main()
            finally:
                os.chdir(old_cwd)

            updated_project = (root / "ios/Runner.xcodeproj/project.pbxproj").read_text()
            for label, bundle_id in prepare_ios_signing.TARGETS:
                profile_name = f"Cortex {label.title()}"
                self.assertEqual(updated_project.count(f'"PROVISIONING_PROFILE_SPECIFIER[sdk=iphoneos*]" = "{profile_name}";'), 3)
            self.assertEqual(updated_project.count('"DEVELOPMENT_TEAM[sdk=iphoneos*]" = ZTGTV53AJ7;'), 9)
            with (root / "ios/ExportOptions.plist").open("rb") as fh:
                export_options = plistlib.load(fh)
            self.assertEqual(len(export_options["provisioningProfiles"]), 3)
            self.assertEqual(
                export_options["provisioningProfiles"]["com.vertex.cortex.CortexTasksSchemaHomeWidget"],
                "Cortex Tasks Widget",
            )
            installed_profiles = list(
                (root / "runner-home/Library/MobileDevice/Provisioning Profiles").glob("*.mobileprovision")
            )
            self.assertEqual(len(installed_profiles), 3)

    def test_rejects_a_widget_profile_for_the_wrong_bundle(self) -> None:
        with tempfile.TemporaryDirectory() as directory:
            root = Path(directory)
            args = self._make_inputs(root, bad_quick_chat_id=True)
            with patch.object(sys, "argv", args):
                with self.assertRaisesRegex(SystemExit, "has application ID"):
                    prepare_ios_signing.main()


if __name__ == "__main__":
    unittest.main()
