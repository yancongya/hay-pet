"""Internal bridge for flutter-dev.ps1 -AutoReload. No builds, installs or auto-restarts."""
from __future__ import annotations

import argparse
import difflib
import json
from pathlib import Path
import queue
import re
import subprocess
import sys
import threading
import time

DEV_PACKAGE = "io.github.yancongya.heypet.dev"
SERIAL = re.compile(r"[A-Za-z0-9_.:-]+\Z")
# Stateful structure is deliberately conservative: hot reload does not rerun initState.
STRUCTURAL = re.compile(
    r"\b(?:initState|didChangeDependencies|didUpdateWidget|dispose|schemaVersion|"
    r"MigrationStrategy|TickerProviderStateMixin|AnimationController|TabController|"
    r"PageController|ScrollController|TextEditingController|FocusNode|late)\b"
    r"|^\s*(?:abstract\s+|sealed\s+|final\s+)?class\s+\w+\s+(?:extends|with|implements)\b"
    r"|^\s*(?:final\s+|var\s+)?[A-Za-z_]\w*(?:<[^>]+>)?\??\s+_\w+\s*(?:[;=])"
)


# Allow presentation-only methods on the existing local preference notifier.
# Its construction, state types, loading, persistence, and session bindings must
# stay unchanged. An unknown edit is still gated for a restart.
APPEARANCE_SETTER = re.compile(
    r"\s*Future<void>\s+(?:set\w+\([^)]*\)|reset\(\))\s*=>\s*_save\("
    r"\s*\((?:current|_)\)\s*=>\s*(?:current\.copyWith\([^;]*\)|const HayPetAppearance\(\))\s*\);"
)
FIELD = re.compile(r"^(?: {2})?(?:final|var)\s+[A-Za-z_]\w*(?:<[^>]+>)?\??\s+\w+\s*(?:[;=])")
NULLABLE_PREF = re.compile(r"^ {2}final bool\? (_\w+);$")
def _appearance_setters_only(old: str, new: str) -> bool:
    def split(source):
        first = source.find("  Future<void> setStyle(")
        last = source.find("  Future<void> _save(")
        if first < 0 or last <= first:
            return None
        return source[:first], source[first:last], source[last:]
    before, after = split(old), split(new)
    if not before or not after or before[0] != after[0] or before[2] != after[2]:
        return False
    return all(not APPEARANCE_SETTER.sub("", section).strip() for section in (before[1], after[1]))


def classify(path: str, old: str | None, new: str | None) -> str:
    if not path.startswith("lib/") or not path.endswith(".dart"):
        return "rebuild"
    if new is None or path.startswith("lib/database/") or path.endswith((".g.dart", ".freezed.dart")):
        return "restart"
    if path.startswith("lib/providers/"):
        if path == "lib/providers/appearance_provider.dart" and old is not None:
            # A temporary comment save also makes Flutter recompile an explicitly
            # reviewed library on reconnect without altering its runtime behavior.
            if _appearance_setters_only(old, new):
                return "reload"
        return "restart"
    diff = difflib.unified_diff((old or "").splitlines(), new.splitlines(), n=0)
    for line in diff:
        if not line.startswith(("+", "-")) or line.startswith(("+++", "---")):
            continue
        value = line[1:]
        if not (STRUCTURAL.search(value) or FIELD.search(value)):
            continue
        # Existing immutable appearance instances get null for new fields during
        # hot reload. Only a new nullable bool with an explicit default getter
        # is automatically compatible; non-null, removed or initialized state
        # remains restart-only.
        nullable = NULLABLE_PREF.fullmatch(value)
        if (path == "lib/theme/appearance.dart" and line.startswith("+") and old is not None
                and nullable and nullable.group(1) not in old
                and re.search(r"bool get \w+\s*=>\s*" + re.escape(nullable.group(1)) + r"\s*\?\?\s*(?:true|false)\s*;", new)):
            continue
        return "restart"
    return "reload"


def watched_files(root: Path):
    for relative in ("pubspec.yaml", "pubspec.lock", "android/app/build.gradle.kts",
                     "android/build.gradle.kts", "ios/Podfile", "ios/Podfile.lock"):
        p = root / relative
        if p.is_file() and not p.is_symlink():
            yield p
    for relative in ("lib", "assets", "android/app/src", "ios/Runner"):
        directory = root / relative
        if directory.is_dir() and not directory.is_symlink():
            for p in directory.rglob("*"):
                if p.is_file() and not p.is_symlink() and (
                    relative != "lib" or p.suffix == ".dart"
                ) and p.resolve().is_relative_to(root):
                    yield p


class SourceWatcher:
    def __init__(self, root: Path):
        self.root = root.resolve()
        self.cache: dict[str, tuple[tuple[int, int], str | None]] = {}

    def scan(self):
        current = {}
        for path in watched_files(self.root):
            rel = path.relative_to(self.root).as_posix()
            try:
                stat = path.stat()
                stamp = (stat.st_mtime_ns, stat.st_size)
                previous = self.cache.get(rel)
                if previous and previous[0] == stamp:
                    current[rel] = previous
                    continue
                text = path.read_text(encoding="utf-8", errors="replace") if rel.startswith("lib/") else None
            except OSError:
                # A file can disappear during atomic save; the debounce waits
                # for another scan before making a decision.
                continue
            current[rel] = (stamp, text)
        self.cache = current
        return current

    @staticmethod
    def differences(applied, observed):
        result = {}
        for path in set(applied) | set(observed):
            a, b = applied.get(path), observed.get(path)
            if a == b or (a and b and path.startswith("lib/") and a[1] == b[1]):
                continue
            result[path] = classify(path, a[1] if a else None, b[1] if b else None)
        return result


def dev_foreground(adb: Path, serial: str) -> bool:
    try:
        focus = subprocess.check_output([str(adb), "-s", serial, "shell", "dumpsys", "window"],
                                        text=True, encoding="utf-8", errors="replace", timeout=5)
        return any(re.search(r"\b" + re.escape(DEV_PACKAGE) + r"/", line)
                   for line in focus.splitlines() if "mCurrentFocus=" in line)
    except (OSError, subprocess.SubprocessError):
        return False


def restart_request(app_id: str, request_id: int, full: bool = False):
    return json.dumps([{"id": request_id, "method": "app.restart",
                        "params": {"appId": app_id, "fullRestart": full}}]) + "\n"


def read_lines(stream, target):
    for line in stream:
        target.put(line.strip())


def log(message):
    print("HeyPet DEV AUTO | " + message, flush=True)


def main():
    # Windows consoles and piped sessions may use a non-UTF-8 locale.
    sys.stdout.reconfigure(encoding="utf-8", errors="replace")
    ap = argparse.ArgumentParser(description=__doc__)
    ap.add_argument("--flutter", type=Path, required=True)
    ap.add_argument("--adb", type=Path, required=True)
    ap.add_argument("--device", required=True)
    ap.add_argument("--root", type=Path, required=True)
    ap.add_argument("--pause-file", type=Path, required=True)
    ap.add_argument("--status-file", type=Path)
    args = ap.parse_args()
    if not SERIAL.fullmatch(args.device) or not dev_foreground(args.adb, args.device):
        ap.error("Only an authorized, already foreground HeyPet DEV can be attached.")
    def status(state, **details):
        if args.status_file:
            dest = args.status_file
            dest.parent.mkdir(parents=True, exist_ok=True)
            temporary = dest.with_suffix(".tmp")
            temporary.write_text(json.dumps({"state": state, "device": args.device,
                "package": DEV_PACKAGE, "checked_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
                **details}, ensure_ascii=False, indent=2), encoding="utf-8")
            temporary.replace(dest)

    status("attaching")
    watcher = SourceWatcher(args.root)
    applied = observed = watcher.scan()
    last_change = time.monotonic()
    proc = subprocess.Popen([str(args.flutter), "attach", "-d", args.device, "--app-id",
                             DEV_PACKAGE, "--machine"], cwd=args.root,
                            stdin=subprocess.PIPE, stdout=subprocess.PIPE,
                            stderr=subprocess.STDOUT, text=True, encoding="utf-8", errors="replace",
                            bufsize=1)
    assert proc.stdin and proc.stdout
    events, commands = queue.Queue(), queue.Queue()
    threading.Thread(target=read_lines, args=(proc.stdout, events), daemon=True).start()
    threading.Thread(target=read_lines, args=(sys.stdin, commands), daemon=True).start()
    app_id = None
    started = False
    request_id = 100
    pending = None
    warned = None
    last_attempt = None
    pending_snapshot = None
    detach_requested = False

    def send(payload):
        proc.stdin.write(payload)
        proc.stdin.flush()

    def reload(full=False):
        nonlocal request_id, pending, pending_snapshot, last_attempt
        if not started or pending or not app_id or not dev_foreground(args.adb, args.device):
            log("Not ready or DEV is not foreground; no action.")
            return
        kinds = set(watcher.differences(applied, observed).values())
        if "rebuild" in kinds or ("restart" in kinds and not full):
            log("Native/resource configuration needs a manual rebuild." if "rebuild" in kinds
                else "State initialization changed; explicit R is needed.")
            return
        request_id += 1
        pending, pending_snapshot = request_id, observed.copy()
        last_attempt = observed.copy()
        log("Explicit hot restart..." if full else "Saved Dart changes: hot reload...")
        status("restarting" if full else "reloading", changed_count=len(watcher.differences(applied, observed)))
        send(restart_request(app_id, request_id, full))

    try:
        while proc.poll() is None:
            while not events.empty():
                line = events.get_nowait()
                try:
                    messages = json.loads(line)
                except ValueError:
                    if line:
                        print(line, flush=True)
                    continue
                if not isinstance(messages, list):
                    continue
                for message in messages:
                    event, params = message.get("event"), message.get("params") or {}
                    if event == "app.start":
                        app_id = params.get("appId")
                    elif event == "app.started":
                        started = True
                        status("attached", source_synchronized=False)
                        log("Attached (device baseline not yet verified). Saves sync automatically; r = reload, R = explicit restart, d = detach.")
                    elif event == "app.stop":
                        started = False
                        status("disconnected")
                    if pending is not None and message.get("id") == pending:
                        result = message.get("result") or {}
                        if result.get("code") == 0:
                            applied = pending_snapshot
                            warned = None
                            status("synced", result_code=0, message=result.get("message", ""))
                            log("Sync succeeded: " + (result.get("message") or "code=0"))
                        else:
                            status("failed", result_code=result.get("code"))
                            log("Sync failed; fix/save again or use explicit r/R. " + str(result))
                        pending = None
                    # Keep debugger authentication URLs out of regular output.
                    if event not in ("app.debugPort", "app.devTools", "app.dtd"):
                        print(json.dumps([message], ensure_ascii=False), flush=True)
            fresh = watcher.scan()
            if fresh != observed:
                observed = fresh
                last_change = time.monotonic()
            while not commands.empty():
                command = commands.get_nowait()
                if command in ("r", "R"):
                    reload(command == "R")
                elif command == "d" and app_id:
                    send(json.dumps([{"id": 999999, "method": "app.detach",
                                     "params": {"appId": app_id}}]) + "\n")
                    detach_requested = True
            changes = watcher.differences(applied, observed)
            if started and not pending and not detach_requested and changes and not args.pause_file.exists() and time.monotonic() - last_change >= 1.5:
                kinds = set(changes.values())
                if kinds != {"reload"}:
                    signature = tuple(sorted(changes.items()))
                    if warned != signature:
                        log("Requires manual rebuild; automatic sync paused." if "rebuild" in kinds
                            else "State structure changed; save work before explicit R. No automatic restart.")
                        status("requires_rebuild" if "rebuild" in kinds else "requires_restart",
                               changed_count=len(changes))
                        warned = signature
                elif observed != last_attempt and dev_foreground(args.adb, args.device):
                    reload()
            time.sleep(.4)
        status("detached" if detach_requested else "disconnected", exit_code=proc.returncode)
        return proc.returncode or 0
    except KeyboardInterrupt:
        if app_id and proc.poll() is None:
            send(json.dumps([{"id": 999999, "method": "app.detach",
                             "params": {"appId": app_id}}]) + "\n")
            try:
                proc.wait(10)
            except subprocess.TimeoutExpired:
                log("Detach not acknowledged; leaving app alone.")
        status("detached")
        return 0


if __name__ == "__main__":
    raise SystemExit(main())
