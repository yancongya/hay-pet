"""Local auto-reload contract; never accesses a phone."""
from pathlib import Path
import tempfile
import unittest
from unittest.mock import patch
import json

from scripts.flutter_auto_reload import SourceWatcher, classify, dev_foreground, restart_request


class AutoReloadTest(unittest.TestCase):
    def test_only_presentation_is_auto(self):
        self.assertEqual(classify("lib/ui.dart", "color: Colors.red,", "color: Colors.blue,"), "reload")
        for line in ("late final AnimationController _controller;", "void initState() {}",
                     "class X extends State<Y> {}","final int _count = 0;"):
            self.assertEqual(classify("lib/ui.dart", "", line), "restart")
        self.assertEqual(classify("lib/database/db.dart", "a", "b"), "restart")
        self.assertEqual(classify("lib/providers/session.dart", "a", "b"), "restart")
        self.assertEqual(classify("lib/ui.dart", "a", None), "restart")
        for path in ("pubspec.yaml", "assets/picture.png", "android/app/src/Manifest.xml"):
            self.assertEqual(classify(path, None, None), "rebuild")

    def test_local_appearance_setters_reload_but_persistence_remains_guarded(self):
        path = "lib/providers/appearance_provider.dart"
        source = """class AppearanceNotifier {
  Future<void> setStyle(int value) => _save((current) => current.copyWith(style: value));
  Future<void> _save(Object update) async {}
}"""
        edited = source.replace("  Future<void> _save(", "  Future<void> setPredictiveBack(bool value) => _save((current) => current.copyWith(predictiveBack: value));\n  Future<void> _save(")
        self.assertEqual(classify(path, source, edited), "reload")
        self.assertEqual(classify(path, source, edited.replace("async {}", "async { await load(); }")), "restart")
        self.assertEqual(classify(path, source, edited.replace("=> _save", "=> destructiveOperation", 1)), "restart")
        self.assertEqual(classify(path, source, source.replace("class AppearanceNotifier", "class OtherNotifier")), "restart")

    def test_nullable_appearance_addition_requires_explicit_fallback(self):
        path = "lib/theme/appearance.dart"
        base = "class HayPetAppearance {\n  final bool existing;\n}"
        added = base.replace("}", "  final bool? _predictiveBack;\n  bool get predictiveBack => _predictiveBack ?? true;\n}")
        self.assertEqual(classify(path, base, added), "reload")
        self.assertEqual(classify(path, base, added.replace("?? true", "!")), "restart")
        self.assertEqual(classify(path, base, added.replace("bool? _predictiveBack", "bool _predictiveBack")), "restart")
        self.assertEqual(classify("lib/ui.dart", base, added), "restart")
        self.assertEqual(classify(path, added, base), "restart")
        self.assertEqual(classify("lib/ui.dart", base, base.replace("}", "  final bool publicField;\n}")), "restart")

    def test_watcher_respects_baseline_and_does_not_reload_identical_content(self):
        with tempfile.TemporaryDirectory() as temp:
            root = Path(temp)
            (root/"lib").mkdir()
            p=root/"lib/ui.dart"
            p.write_text("color: Colors.red,")
            w=SourceWatcher(root)
            baseline=w.scan()
            self.assertEqual(w.differences(baseline,w.scan()),{})
            p.write_text("color: Colors.blue,")
            changed=w.scan()
            self.assertEqual(w.differences(baseline,changed),{"lib/ui.dart":"reload"})
            p.write_text("color: Colors.red,")
            self.assertEqual(w.differences(baseline,w.scan()),{})
            p.write_text("late final AnimationController _controller;")
            self.assertEqual(w.differences(baseline,w.scan()),{"lib/ui.dart":"restart"})
            (root/"pubspec.yaml").write_text("name: fixture")
            self.assertEqual(w.differences(baseline,w.scan())["pubspec.yaml"],"rebuild")

    def test_foreground_guard_fails_closed(self):
        with patch("scripts.flutter_auto_reload.subprocess.check_output",
                   return_value="mCurrentFocus=Window{abc io.github.yancongya.heypet.dev/.MainActivity}"):
            self.assertTrue(dev_foreground(Path("adb"),"device"))
        for content in ("mCurrentFocus=Window{abc io.github.yancongya.heypet/.MainActivity}",
                        "mFocusedApp=io.github.yancongya.heypet.dev/.MainActivity",
                        "mCurrentFocus=Window{abc another.app/.Activity}"):
            with patch("scripts.flutter_auto_reload.subprocess.check_output",return_value=content):
                self.assertFalse(dev_foreground(Path("adb"),"device"))
        with patch("scripts.flutter_auto_reload.subprocess.check_output",side_effect=OSError):
            self.assertFalse(dev_foreground(Path("adb"),"device"))

    def test_machine_reload_default_never_restarts(self):
        msg=json.loads(restart_request("live-app", 1))[0]
        self.assertEqual(msg["method"],"app.restart")
        self.assertEqual(msg["params"],{"appId":"live-app","fullRestart":False})
        self.assertTrue(json.loads(restart_request("live-app",2,True))[0]["params"]["fullRestart"])
