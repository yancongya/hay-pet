"""No-install, foreground-only HeyPet DEV navigation smoke.

An explicit physical device serial and an empty-device or named synthetic QA fixture are
required. Never launch, restart, install, type, switch account, or modify records.
Only app-owned accessibility nodes and validated local/offline views are saved.
"""
from __future__ import annotations

import argparse
import io
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import time
from typing import Callable
import uuid
import xml.etree.ElementTree as ET

PACKAGE = "io.github.yancongya.heypet.dev"
QA_NAME = re.compile(r"QA[A-Za-z0-9_-]{1,30}\Z")
SERIAL = re.compile(r"[A-Za-z0-9_:.\-]+\Z")
# All actions are navigation only; no typing, destructive actions, or keyevents.
NAVIGATION = frozenset({
    "首页", "明细", "洞察", "相册", "设置", "云服务", "返回",
    "上一个周期", "下一个周期",
})
EMPTY_HEADER = "HeyPet\n请选择一只宠物"
OFFLINE_CLOUD = "当前模式\n离线模式\n使用中"
EMPTY_EXPECTATIONS = {
    "home": ("当前使用本机离线空间", "配置自建服务端", "演示体验（样例数据）"),
    "details": ("明细页会汇总这只宠物的体重、花费、事件和待办事项。",),
    "insights": ("先选择一只宠物，再查看洞察。",),
    "album": ("先选择一只宠物，再查看相册。",),
    "home-return": ("当前使用本机离线空间",),
    "settings": ("云服务", "默认模式（离线）"),
    "cloud": ("离线模式", "备份同步", "云端协同", OFFLINE_CLOUD),
    "restored-home": ("当前使用本机离线空间",),
}


def strings(tree: ET.Element) -> list[str]:
    return [
        value
        for node in tree.iter("node")
        for value in (node.get("text", ""), node.get("content-desc", ""))
        if value
    ]


def assert_contains(tree: ET.Element, expected: tuple[str, ...]) -> None:
    text = "\n".join(strings(tree))
    if any(label not in text for label in expected):
        # Do not emit unexpected UI contents (may be a personal account).
        raise RuntimeError("Expected guarded navigation state not visible")


def validate_tree(raw: bytes) -> ET.Element:
    tree = ET.fromstring(raw)
    nodes = list(tree.iter("node"))
    if not nodes or any(node.get("package") != PACKAGE for node in nodes):
        raise RuntimeError("Accessibility tree is not exclusively the DEV app")
    return tree


def assert_shell(tree: ET.Element, fixture: str | None) -> None:
    expected = EMPTY_HEADER if fixture is None else f"HeyPet\n{fixture}"
    if expected not in strings(tree):
        raise RuntimeError("Active pet/empty fixture changed or was not approved")
    assert_contains(tree, ("首页", "明细", "洞察", "相册"))


def assert_home(tree: ET.Element, fixture: str | None) -> None:
    assert_shell(tree, fixture)
    if fixture is None:
        assert_contains(tree, ("还没有添加宠物", "当前使用本机离线空间"))
    else:
        assert_contains(tree, ("最新体重",))


def clickable(tree: ET.Element, label: str) -> tuple[int, int]:
    if label not in NAVIGATION:
        raise RuntimeError("Action is outside navigation allowlist")
    nodes = [
        n for n in tree.iter("node")
        if n.get("clickable") == "true" and n.get("enabled") == "true"
        and any(v == label or v.startswith(label + "\n")
                for v in (n.get("text", ""), n.get("content-desc", "")))
    ]
    if len(nodes) != 1:
        raise RuntimeError("Navigation button missing or ambiguous: " + label)
    bounds = re.fullmatch(r"\[(\d+),(\d+)\]\[(\d+),(\d+)\]", nodes[0].get("bounds", ""))
    if bounds is None:
        raise RuntimeError("Invalid navigation button bounds")
    x1, y1, x2, y2 = map(int, bounds.groups())
    if x2 <= x1 or y2 <= y1:
        raise RuntimeError("Navigation button has no visible area")
    return (x1 + x2) // 2, (y1 + y2) // 2


def displayed_month(tree: ET.Element) -> str:
    values = {
        value for n in tree.iter("node")
        if n.get("clickable") == "true"
        for value in (n.get("text", ""), n.get("content-desc", ""))
        if re.fullmatch(r"\d{4}-(?:0[1-9]|1[0-2])", value)
    }
    if len(values) != 1:
        raise RuntimeError("Fixture details must start in month mode")
    return values.pop()


def shift_month(label: str, direction: int) -> str:
    year, month = map(int, label.split("-"))
    year, month = divmod(year * 12 + month - 1 + direction, 12)
    return f"{year:04d}-{month + 1:02d}"


def assert_period(tree: ET.Element, month: str, *, populated: bool = False) -> None:
    if displayed_month(tree) != month:
        raise RuntimeError("Month did not remain on requested navigation target")
    has_group = any(re.match(re.escape(month) + r"-\d{2}\s", s) for s in strings(tree))
    has_empty_marker = any(
        value == "该周期暂无记录" or value.startswith("该周期暂无记录\n")
        for value in strings(tree)
    )
    if not has_group and (populated or not has_empty_marker):
        raise RuntimeError("Requested period records or explicit empty marker missing")


class DeviceSession:
    def __init__(self, adb: str, serial: str, output: Path):
        self.adb, self.serial, self.output = adb, serial, output
        if self._run("get-state").strip() != b"device":
            raise RuntimeError("Explicit USB device is not authorized/available")
        self.pid = self._focused_pid()

    def _run(self, *args: str) -> bytes:
        return subprocess.check_output(
            [self.adb, "-s", self.serial, *args],
            timeout=35, stderr=subprocess.DEVNULL,
        )

    def _focused_pid(self) -> str:
        window = self._run("shell", "dumpsys", "window").decode(errors="replace")
        lines = [line for line in window.splitlines() if "mCurrentFocus=" in line]
        if len(lines) != 1 or not re.search(r"(?:^|\s)" + re.escape(PACKAGE) + r"/", lines[0]):
            raise RuntimeError("DEV app must already be foreground; never launch or switch apps")
        pid = self._run("shell", "pidof", PACKAGE).decode().strip()
        if not re.fullmatch(r"[1-9]\d*", pid):
            raise RuntimeError("Existing single DEV process required")
        return pid

    def guard(self) -> None:
        if self._focused_pid() != self.pid:
            raise RuntimeError("DEV process changed; stop without restarting anything")

    def read(self) -> tuple[bytes, ET.Element]:
        self.guard()
        path = "/sdcard/HeyPetDevQA-" + uuid.uuid4().hex + ".xml"
        try:
            self._run("shell", "uiautomator", "dump", path)
            self.guard()
            raw = self._run("exec-out", "cat", path)
            self.guard()
            return raw, validate_tree(raw)
        finally:
            # Exact run-owned temporary UI dump only, never application files.
            self._run("shell", "rm", "-f", path)

    def tap(self, label: str, tree: ET.Element) -> None:
        point = clickable(tree, label)
        _, latest = self.read()
        if strings(latest) != strings(tree) or clickable(latest, label) != point:
            raise RuntimeError("Navigation target changed; stop rather than tap stale coordinates")
        self.guard()
        self._run("shell", "input", "tap", str(point[0]), str(point[1]))

    def capture(self, page: str, raw: bytes, tree: ET.Element) -> None:
        from PIL import Image
        self.guard()
        screenshot = self._run("exec-out", "screencap", "-p")
        self.guard()
        # Check the view still has the same app-owned semantic content as the
        # validated tree, so a late route/account change never gets retained.
        _, latest = self.read()
        if strings(latest) != strings(tree):
            raise RuntimeError("UI changed before evidence capture; retry only after checking state")
        with Image.open(io.BytesIO(screenshot)) as image:
            image.crop((0, round(image.height * .055), image.width, image.height)).save(
                self.output / (page + ".png")
            )
        (self.output / (page + ".xml")).write_bytes(raw)


def wait_state(device: DeviceSession, check: Callable[[ET.Element], None],
               *, attempts: int = 8, interval: float = .5) -> tuple[bytes, ET.Element]:
    for attempt in range(attempts):
        raw, tree = device.read()
        try:
            check(tree)
            return raw, tree
        except RuntimeError:
            if attempt == attempts - 1:
                raise
            time.sleep(interval)
    raise AssertionError("unreachable")


def run_navigation(device: DeviceSession, fixture: str | None,
                   results: list[dict]) -> None:
    def home(tree: ET.Element) -> None:
        assert_home(tree, fixture)
    def shell_expected(expected: tuple[str, ...]) -> Callable[[ET.Element], None]:
        def check(tree: ET.Element) -> None:
            assert_shell(tree, fixture)
            assert_contains(tree, expected)
        return check
    def settings(tree: ET.Element) -> None:
        assert_contains(tree, EMPTY_EXPECTATIONS["settings"])
    def cloud(tree: ET.Element) -> None:
        assert_contains(tree, EMPTY_EXPECTATIONS["cloud"])
    def transition(label: str, tree: ET.Element, check: Callable[[ET.Element], None]):
        device.tap(label, tree)
        return wait_state(device, check)
    def record(page: str, state: tuple[bytes, ET.Element]) -> ET.Element:
        raw, tree = state
        device.capture(page, raw, tree)
        results.append({"page": page, "pass": True})
        return tree

    # Validate fixture identity and explicit offline service state BEFORE
    # saving UI evidence or opening records/photos. The first three taps are
    # guarded read-only settings/back navigation.
    _, tree = wait_state(device, home)
    _, tree = transition("设置", tree, settings)
    _, tree = transition("云服务", tree, cloud)
    _, tree = transition("返回", tree, settings)
    tree = record("home", transition("返回", tree, home))

    if fixture is None:
        tree = record("details", transition("明细", tree, shell_expected(EMPTY_EXPECTATIONS["details"])))
    else:
        def populated(tree: ET.Element) -> None:
            assert_shell(tree, fixture)
            assert_contains(tree, ("明细工具栏", "上一个周期", "下一个周期"))
            assert_period(tree, displayed_month(tree), populated=True)
        tree = record("details", transition("明细", tree, populated))
        month = displayed_month(tree)
        previous = shift_month(month, -1)
        def period(check_month: str, require_data: bool):
            def check(tree: ET.Element) -> None:
                assert_shell(tree, fixture)
                assert_period(tree, check_month, populated=require_data)
            return check
        tree = record("details-previous", transition("上一个周期", tree, period(previous, False)))
        tree = record("details-restored", transition("下一个周期", tree, period(month, True)))

    insights = EMPTY_EXPECTATIONS["insights"] if fixture is None else ("洞察工具栏",)
    album = EMPTY_EXPECTATIONS["album"] if fixture is None else ("管理标签", "上传照片", f"{fixture} 的照片与记录附件")
    tree = record("insights", transition("洞察", tree, shell_expected(insights)))
    tree = record("album", transition("相册", tree, shell_expected(album)))
    tree = record("home-return", transition("首页", tree, home))
    tree = record("settings", transition("设置", tree, settings))
    tree = record("cloud", transition("云服务", tree, cloud))
    _, tree = transition("返回", tree, settings)
    record("restored-home", transition("返回", tree, home))


def resolve_adb() -> str:
    adb = shutil.which("adb")
    if adb:
        return adb
    sdk = Path(os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT")
               or Path(os.environ.get("LOCALAPPDATA", str(Path.home()))) / "Android/sdk")
    path = sdk / "platform-tools" / ("adb.exe" if os.name == "nt" else "adb")
    if not path.is_file():
        raise RuntimeError("ADB not found")
    return str(path)


def main() -> int:
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument("--serial", required=True)
    p.add_argument("--output", required=True, type=Path)
    fixture = p.add_mutually_exclusive_group(required=True)
    fixture.add_argument("--empty", action="store_true")
    fixture.add_argument("--fixture-name")
    args = p.parse_args()
    if args.serial.startswith("emulator-") or not SERIAL.fullmatch(args.serial):
        p.error("Explicit physical device serial required")
    if args.fixture_name and not QA_NAME.fullmatch(args.fixture_name):
        p.error("Only explicitly named synthetic QA-prefixed fixtures allowed")
    # Fail before any device access if image capture can't be supported.
    from PIL import Image  # noqa: F401
    output = args.output.resolve()
    output.mkdir(parents=True, exist_ok=False)
    results: list[dict] = []
    report = {
        "package": PACKAGE, "success": False, "results": results,
        "expected": 8 if args.empty else 10,
        "fixture": "empty" if args.empty else args.fixture_name,
        "no_install": True, "no_business_data_write": True,
        "scope": "No record/account mutation actions. App-internal read/cache activity is not audited.",
        "visual_review": "Required; UI assertions are not a manual visual pass.",
    }
    try:
        device = DeviceSession(resolve_adb(), args.serial, output)
        run_navigation(device, args.fixture_name, results)
        device.guard()
        report["pid"] = device.pid
        report["success"] = len(results) == report["expected"]
    except (OSError, RuntimeError, ET.ParseError, subprocess.SubprocessError) as error:
        # Avoid raw ADB output (possibly contains other application details).
        report["error"] = str(error) if type(error) is RuntimeError else type(error).__name__
    finally:
        (output / "result.json").write_text(json.dumps(report, ensure_ascii=False, indent=2), encoding="utf-8")
    return 0 if report["success"] else 1


if __name__ == "__main__":
    raise SystemExit(main())
