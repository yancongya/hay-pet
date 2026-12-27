import importlib.util
from pathlib import Path
import unittest

spec = importlib.util.spec_from_file_location("plan_release", Path(__file__).resolve().parents[1] / "plan-release.py")
release = importlib.util.module_from_spec(spec)
spec.loader.exec_module(release)


class ReleaseRoutingTests(unittest.TestCase):
    def test_dart_only_is_candidate_not_approval(self):
        p = release.plan(["flutter/lib/screens/home.dart", "docs/PLAN.md", "flutter/test/home_test.dart"])
        self.assertEqual(p["routes"], ["patch-candidate"])
        self.assertTrue(p["patch_candidate_only"])
        self.assertFalse(p["publish_authorized"])

    def test_dependencies_native_assets_schema_and_localization_require_full(self):
        for path in ["flutter/pubspec.yaml", "flutter/pubspec.lock", "flutter/android/app/build.gradle.kts", "flutter/ios/Runner/Info.plist", "flutter/assets/images/icon.png", "flutter/lib/database/app_database.dart", "flutter/lib/l10n/app_zh.arb", "flutter/lib/models/item.g.dart"]:
            with self.subTest(path=path):
                p = release.plan([path, "flutter/lib/screens/home.dart"])
                self.assertEqual(p["routes"], ["full-release"])
                self.assertFalse(p["patch_candidate_only"])

    def test_api_and_dart_change_requires_full_and_web(self):
        p = release.plan(["server/src/api/devices.py", "frontend/src/views/index.vue", "flutter/lib/services/app.dart"])
        self.assertEqual(p["routes"], ["full-release", "web-deploy"])
        self.assertFalse(p["publish_authorized"])

    def test_web_backend_only(self):
        self.assertEqual(release.plan(["frontend/src/a.vue", "server/src/b.py"])["routes"], ["web-deploy"])

    def test_unknown_configuration_blocks_patch(self):
        p = release.plan([".github/workflows/release.yml", "flutter/lib/widgets/item.dart"])
        self.assertTrue(p["requires_manual_review"])
        self.assertIn("full-release", p["routes"])
        self.assertFalse(p["patch_candidate_only"])

    def test_no_runtime_change_deduplicates(self):
        p = release.plan(["docs/PLAN.md", "docs/PLAN.md", "server/tests/test_api.py"])
        self.assertEqual(p["routes"], ["no-runtime-change"])
        self.assertEqual(len(p["changes"]), 2)
        self.assertFalse(p["publish_authorized"])

    def test_nul_safe_and_reject_invalid_path(self):
        self.assertEqual(release.nul_paths("flutter/lib/中文.dart\0docs/a b.md\0".encode()), ["flutter/lib/中文.dart", "docs/a b.md"])
        self.assertEqual(release.classify("../outside.dart")[0], "manual-review")


class AndroidManifestTests(unittest.TestCase):
    def test_metadata_uses_actual_package_version_and_matching_cert(self):
        cert = "ab" * 32
        metadata = release.android_manifest_metadata(
            "package: name='org.example.qa' versionCode='12' versionName='2.0.1'\n",
            f"Signer #1 certificate SHA-256 digest: {cert}\n",
            "org.example.qa", cert.upper(),
        )
        self.assertEqual(metadata["build_number"], 12)
        self.assertEqual(metadata["version"], "2.0.1")
        self.assertEqual(metadata["channel"], "android-direct")
        self.assertEqual(metadata["signer_sha256"], cert)
        self.assertNotIn("download_url", metadata)

    def test_rejects_wrong_package_signer_and_nonstable_version(self):
        cert = "ab" * 32
        sign = f"Signer #1 certificate SHA-256 digest: {cert}\n"
        badging = "package: name='org.example.qa' versionCode='12' versionName='2.0.1'\n"
        for bad, signature, expected in [
            (badging, sign, "org.example.other"),
            (badging, "no signer", "org.example.qa"),
            (badging, sign + sign.replace("#1", "#2"), "org.example.qa"),
            (badging.replace("2.0.1", "2.0.1-beta"), sign, "org.example.qa"),
            (badging.replace("versionCode='12'", "versionCode='0'"), sign, "org.example.qa"),
        ]:
            with self.subTest(bad=bad, expected=expected):
                with self.assertRaises(ValueError):
                    release.android_manifest_metadata(bad, signature, expected, cert)

if __name__ == "__main__":
    unittest.main()
