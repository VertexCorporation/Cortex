"""Check every optional extension combination without real signing assets."""
import os
from pathlib import Path
import plistlib
import shutil
import subprocess
import sys
import tempfile
import unittest
from uuid import uuid4

from prepare_ios_signing import BUNDLES, GROUP, SHARE


class SigningTest(unittest.TestCase):
    def test_optional_targets(self):
        root = Path(__file__).resolve().parents[2]
        for widgets in (False, True):
            for share in (False, True):
                with self.subTest(widgets=widgets, share=share), tempfile.TemporaryDirectory() as tmp:
                    dst = Path(tmp)
                    for file in ('ios/Runner.xcodeproj/project.pbxproj', 'ios/Runner/Runner.entitlements'):
                        (dst / file).parent.mkdir(parents=True, exist_ok=True)
                        shutil.copyfile(root / file, dst / file)
                    bundles = BUNDLES if widgets else BUNDLES[:1]
                    if share:
                        bundles += (SHARE,)
                    profiles = []
                    for bundle in bundles:
                        path = dst / (bundle + '.mobileprovision')
                        path.touch()
                        profiles.append(str(path))
                        path.with_suffix('.plist').write_bytes(plistlib.dumps({
                            'TeamIdentifier': ['ABCDEFGHIJ'],
                            'ApplicationIdentifierPrefix': ['ABCDEFGHIJ'],
                            'Entitlements': {
                                'application-identifier': 'ABCDEFGHIJ.' + bundle,
                                'com.apple.security.application-groups': [GROUP] if len(bundles) > 1 else [],
                            },
                            'Name': bundle,
                            'UUID': str(uuid4()),
                        }))
                    subprocess.run([sys.executable, str(root / 'scripts/ci/prepare_ios_signing.py'), *profiles],
                                   cwd=tmp, env=dict(os.environ, HOME=tmp), check=True)
                    export = plistlib.loads((dst / 'ios/ExportOptions.plist').read_bytes())
                    self.assertEqual(set(export['provisioningProfiles']), set(bundles))
                    project = (dst / 'ios/Runner.xcodeproj/project.pbxproj').read_text()
                    for bundle in (*BUNDLES[1:], SHARE):
                        marker = bundle.split('.')[-1] + '.appex in Embed Foundation Extensions */,'
                        self.assertEqual(marker in project, bundle in bundles)


if __name__ == '__main__':
    unittest.main()
