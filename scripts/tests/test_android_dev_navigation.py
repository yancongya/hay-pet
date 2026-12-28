import unittest
from pathlib import Path
import sys
from unittest.mock import patch
import xml.etree.ElementTree as ET

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "scripts" / "qa"))
import android_dev_navigation as qa


def xml(labels, *, package=qa.PACKAGE):
    tree = ET.Element("hierarchy")
    for label in labels:
        first = label.split("\n")[0]
        ET.SubElement(tree, "node", {
            "package": package,
            "text": "",
            "content-desc": label,
            "enabled": "true",
            "clickable": "true" if first in qa.NAVIGATION or first.startswith("2026-") else "false",
            "bounds": "[10,100][100,200]",
        })
    return ET.tostring(tree, encoding="utf-8")


class FakeDevice:
    """A completely local replay; no adb, no app connection, no writes."""
    def __init__(self, fixture=None, *, bad_mode=False):
        self.fixture = fixture
        self.bad_mode = bad_mode
        self.state = "home"
        self.captures = []
        self.actions = []
        self.month = "2026-07"

    def labels(self):
        header = qa.EMPTY_HEADER if self.fixture is None else f"HeyPet\n{self.fixture}"
        shell = [header, "首页", "明细", "洞察", "相册", "设置"]
        if self.state == "home":
            return shell + (
                ["还没有添加宠物", *qa.EMPTY_EXPECTATIONS["home"]]
                if self.fixture is None else ["最新体重"]
            )
        if self.state == "details":
            if self.fixture is None:
                return shell + list(qa.EMPTY_EXPECTATIONS["details"])
            period = [self.month, "明细工具栏", "上一个周期", "下一个周期"]
            return shell + period + (
                ["2026-07-28 周二\n1 条"] if self.month == "2026-07"
                else ["该周期暂无记录\n上下滑动可继续浏览其他周期记录。"]
            )
        if self.state == "insights":
            return shell + (list(qa.EMPTY_EXPECTATIONS["insights"]) if self.fixture is None
                            else ["洞察工具栏"])
        if self.state == "album":
            return shell + (list(qa.EMPTY_EXPECTATIONS["album"]) if self.fixture is None
                            else ["管理标签", "上传照片", f"{self.fixture} 的照片与记录附件"])
        if self.state == "settings":
            return ["返回", "云服务\n默认模式（离线）"]
        if self.state == "cloud":
            mode = "当前模式\n云端协同\n使用中" if self.bad_mode else qa.OFFLINE_CLOUD
            return ["返回", mode, "离线模式", "备份同步", "云端协同"]
        raise AssertionError(self.state)

    def read(self):
        raw = xml(self.labels())
        return raw, qa.validate_tree(raw)

    def tap(self, label, tree):
        qa.clickable(tree, label)
        self.actions.append(label)
        if label == "设置":
            self.state = "settings"
        elif label == "云服务":
            self.state = "cloud"
        elif label == "返回":
            self.state = "settings" if self.state == "cloud" else "home"
        elif label == "上一个周期":
            self.month = qa.shift_month(self.month, -1)
        elif label == "下一个周期":
            self.month = qa.shift_month(self.month, 1)
        else:
            self.state = {"首页": "home", "明细": "details",
                          "洞察": "insights", "相册": "album"}[label]

    def capture(self, page, raw, tree):
        self.captures.append(page)


class DevNavigationTest(unittest.TestCase):
    def test_empty_fixture_eight_states_restore_home(self):
        device = FakeDevice()
        results = []
        qa.run_navigation(device, None, results)
        self.assertEqual([r["page"] for r in results], list(qa.EMPTY_EXPECTATIONS))
        self.assertEqual(device.captures, list(qa.EMPTY_EXPECTATIONS))
        self.assertEqual(device.state, "home")
        self.assertTrue(all(a in qa.NAVIGATION for a in device.actions))

    def test_populated_fixture_prev_empty_and_return(self):
        device = FakeDevice("QATEST")
        results = []
        qa.run_navigation(device, "QATEST", results)
        self.assertEqual(len(results), 10)
        self.assertIn("details-previous", device.captures)
        self.assertIn("details-restored", device.captures)
        self.assertEqual(device.month, "2026-07")
        self.assertEqual(device.state, "home")
        self.assertEqual(qa.shift_month("2026-01", -1), "2025-12")
        self.assertEqual(qa.shift_month("2026-12", 1), "2027-01")

    def test_wrong_mode_or_fixture_retains_no_evidence(self):
        dev = FakeDevice("QATEST", bad_mode=True)
        with patch.object(qa.time, "sleep", return_value=None):
            with self.assertRaises(RuntimeError):
                qa.run_navigation(dev, "QATEST", [])
            self.assertEqual(dev.captures, [])
            self.assertEqual(dev.actions, ["设置", "云服务"])
            other = FakeDevice("PRIVATE")
            with self.assertRaises(RuntimeError):
                qa.run_navigation(other, "QATEST", [])
            self.assertEqual(other.actions, [])
            self.assertEqual(other.captures, [])

    def test_formal_foreground_rejected_before_input(self):
        calls = []
        def fake_run(_, *args):
            calls.append(args)
            if args == ("get-state",):
                return b"device"
            if args == ("shell", "dumpsys", "window"):
                return b"mCurrentFocus=Window{abc u0 io.github.yancongya.heypet/MainActivity}"
            self.fail("Unexpected command on wrong foreground: " + repr(args))
        with patch.object(qa.DeviceSession, "_run", fake_run):
            with self.assertRaises(RuntimeError):
                qa.DeviceSession("not-adb", "QA-only", Path("."))
        self.assertEqual(calls, [("get-state",), ("shell", "dumpsys", "window")])

    def test_wrong_process_after_read_blocks_tap(self):
        session = object.__new__(qa.DeviceSession)
        tree = qa.validate_tree(xml(["首页"]))
        with patch.object(session, "guard", side_effect=RuntimeError("changed")),              patch.object(session, "_run") as run:
            with self.assertRaises(RuntimeError):
                session.tap("首页", tree)
            run.assert_not_called()

    def test_changed_route_in_same_app_blocks_stale_tap(self):
        session = object.__new__(qa.DeviceSession)
        before = qa.validate_tree(xml(["首页", "fixture"]))
        changed_raw = xml(["首页", "changed route"])
        changed = qa.validate_tree(changed_raw)
        with patch.object(session, "read", return_value=(changed_raw, changed)), patch.object(session, "_run") as run:
            with self.assertRaises(RuntimeError):
                session.tap("首页", before)
            run.assert_not_called()

    def test_foreign_nodes_and_non_navigation_actions_rejected(self):
        with self.assertRaises(RuntimeError):
            qa.validate_tree(xml(["首页"], package="com.android.systemui"))
        tree = qa.validate_tree(xml(["首页", "删除"]))
        with self.assertRaises(RuntimeError):
            qa.clickable(tree, "删除")
        with self.assertRaises(RuntimeError):
            qa.clickable(qa.validate_tree(xml(["首页", "首页"])), "首页")

    def test_period_label_alone_is_not_success(self):
        # A stale July list may not pass merely because the toolbar says June.
        tree = qa.validate_tree(xml(["2026-06", "2026-07-21 周二\n2 条"]))
        with self.assertRaises(RuntimeError):
            qa.assert_period(tree, "2026-06")
        qa.assert_period(qa.validate_tree(xml(["2026-06", "该周期暂无记录\n上下滑动可继续浏览其他周期记录。"])), "2026-06")


if __name__ == "__main__":
    unittest.main()
