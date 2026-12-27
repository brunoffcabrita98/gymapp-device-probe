import importlib.util
import unittest
from pathlib import Path

spec = importlib.util.spec_from_file_location('repackage_config', Path(__file__).parents[1] / 'scripts/repackage-config.py')
module = importlib.util.module_from_spec(spec)
spec.loader.exec_module(module)


class ConfigRepairTests(unittest.TestCase):
    def test_only_optional_splash_is_removed_and_original_is_preserved(self):
        original = {'appId': module.APP_ID, 'packageClassList': ['FilesystemPlugin', 'SplashScreenPlugin', 'AppPlugin'],
                    'plugins': {'SplashScreen': {'launchShowDuration': 8000}, 'SystemBars': {'insetsHandling': 'disable'}}}
        result = module.patch_config(original)
        self.assertEqual(result['packageClassList'], ['FilesystemPlugin', 'AppPlugin'])
        self.assertNotIn('SplashScreen', result['plugins'])
        self.assertEqual(result['plugins']['SystemBars'], original['plugins']['SystemBars'])
        self.assertIn('SplashScreenPlugin', original['packageClassList'])

    def test_rejects_another_application_or_incomplete_manifest(self):
        for config in [{'appId': 'other.app'}, {'appId': module.APP_ID, 'packageClassList': ['SplashScreenPlugin']}]:
            with self.assertRaises(ValueError):
                module.patch_config(config)

    def test_versions_change_together_without_modifying_device_identity(self):
        for family, bundle_id in [(1, module.APP_ID), (4, module.APP_ID + '.watchkitapp')]:
            original = {'CFBundleIdentifier': bundle_id, 'UIDeviceFamily': [family],
                        'CFBundleVersion': '15', 'CFBundleShortVersionString': '0.3.0'}
            result = module.patch_info(original, bundle_id, family, '20')
            self.assertEqual(result['CFBundleVersion'], '20')
            self.assertEqual(result['UIDeviceFamily'], [family])
            self.assertEqual(result['CFBundleIdentifier'], bundle_id)
            self.assertEqual(original['CFBundleVersion'], '15')
            if family == 1:
                self.assertEqual(result['UILaunchScreen'], {})

    def test_rejects_unexpected_original_app_version(self):
        with self.assertRaises(ValueError):
            module.patch_info({'CFBundleVersion': '14'}, module.APP_ID, 1, '20')


if __name__ == '__main__':
    unittest.main()
