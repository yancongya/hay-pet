#!/usr/bin/env python3
"""Read-only release-routing proposal. Never builds, uploads, or publishes."""

import argparse
import json
import hashlib
import re
import sys
import subprocess
from pathlib import Path, PurePosixPath


def classify(path: str) -> tuple[str, str]:
    """Conservative filename classification; cannot prove patch compatibility."""
    p = PurePosixPath(path)
    if p.is_absolute() or ".." in p.parts or not p.parts:
        return "manual-review", "unexpected repository path"
    if path.startswith(("docs/", "skills/", "scripts/tests/", "flutter/test/", "flutter/integration_test/", "server/tests/")) or p.name in {"README.md", "AGENTS.md", "LICENSE", "CONTRIBUTING.md"}:
        return "no-runtime-change", "documentation or verification only"
    if path.startswith(("flutter/lib/database/", "flutter/lib/providers/database_", "flutter/lib/l10n/")) or path.endswith(".g.dart"):
        return "full-release", "database, generated code or localization needs compatibility review"
    if path.startswith("flutter/lib/") and path.endswith(".dart"):
        return "patch-candidate", "Dart-only path; signed matching base and semantic compatibility still required"
    if path.startswith("flutter/"):
        return "full-release", "native, assets, dependencies, SDK configuration or other Flutter build input"
    if path.startswith(("server/", "frontend/")) or p.name in {"Dockerfile", "docker-compose.yml", "docker-compose.yaml", "compose.yml", "compose.yaml"}:
        return "web-deploy", "Web/API runtime or image input; stage and verify"
    return "manual-review", "unclassified build, deployment, or repository input"


def plan(paths: list[str]) -> dict:
    changes = [{"path": p, "route": route, "reason": reason}
               for p in sorted(set(paths)) for route, reason in [classify(p)]]
    routes = {c["route"] for c in changes}
    runtime_routes = routes - {"no-runtime-change"}
    if "patch-candidate" in routes and ("full-release" in routes or "web-deploy" in routes or "manual-review" in routes):
        runtime_routes.discard("patch-candidate")
        runtime_routes.add("full-release")
    return {
        "mode": "dry-run", "publish_authorized": False,
        "routes": sorted(runtime_routes) or ["no-runtime-change"],
        "patch_candidate_only": runtime_routes == {"patch-candidate"},
        "requires_manual_review": "manual-review" in runtime_routes,
        "changes": changes,
        "checks": ["review semantic/API/data compatibility and exact base version",
                   "verify matching signed base, platform, channel and SDK",
                   "run staging tests including offline data and rollback",
                   "obtain explicit publication authorization"],
        "data_sync": "business data uses the existing API; not inferred from Git changes",
    }


def git(repo: Path, *args: str) -> bytes:
    return subprocess.run(["git", "-C", str(repo), *args], check=True, capture_output=True).stdout


def commit(repo: Path, revision: str) -> str:
    # --end-of-options prevents arbitrary ref text from becoming a Git option.
    return git(repo, "rev-parse", "--verify", "--end-of-options", revision + "^{commit}").decode("ascii").strip()


def nul_paths(data: bytes) -> list[str]:
    return [x.decode("utf-8", errors="strict") for x in data.split(b"\0") if x]


def android_manifest_metadata(badging: str, signing: str, expected_package: str,
                              expected_cert: str) -> dict:
    """Validate metadata from actual aapt and apksigner verify output."""
    package = re.search(
        r"^package: name='([A-Za-z0-9_.]+)' versionCode='([0-9]+)' versionName='([^']+)'",
        badging, re.MULTILINE,
    )
    if not package:
        raise ValueError("APK package metadata missing")
    name, build, version = package.groups()
    if name != expected_package or not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
        raise ValueError("APK package or stable version mismatch")
    build_number = int(build)
    if not 0 < build_number <= 2100000000:
        raise ValueError("Invalid Android versionCode")
    expected = expected_cert.replace(":", "").lower()
    if not re.fullmatch(r"[0-9a-f]{64}", expected):
        raise ValueError("Expected SHA-256 certificate fingerprint required")
    verified = re.findall(
        r"^Signer #\d+ certificate SHA-256 digest:\s*([0-9a-fA-F]{64})\s*$",
        signing, re.MULTILINE,
    )
    if len(verified) != 1 or verified[0].lower() != expected:
        raise ValueError("APK signing certificate mismatch or unexpected signer count")
    return {
        "schema": 1,
        "channel": "android-direct",
        "package_id": name,
        "version": version,
        "build_number": build_number,
        "signer_sha256": expected,
    }


def android_manifest_cli(argv: list[str]) -> None:
    """Generate a local candidate manifest, never uploads, signs, or releases."""
    parser = argparse.ArgumentParser(description=android_manifest_cli.__doc__)
    parser.add_argument("--apk", type=Path, required=True)
    parser.add_argument("--package-id", required=True)
    parser.add_argument("--cert-sha256", required=True)
    parser.add_argument("--aapt", type=Path, required=True)
    parser.add_argument("--apksigner", type=Path, required=True)
    args = parser.parse_args(argv)
    apk = args.apk.resolve(strict=True)
    if not apk.is_file() or apk.suffix.lower() != ".apk":
        raise ValueError("Expected a real APK file")

    def run(tool: Path, *arguments: str) -> str:
        if not tool.is_file():
            raise ValueError("Android SDK tool does not exist")
        result = subprocess.run(
            [str(tool.resolve()), *arguments], check=True,
            capture_output=True, encoding="utf-8", errors="replace",
        )
        return result.stdout

    info = android_manifest_metadata(
        run(args.aapt, "dump", "badging", str(apk)),
        run(args.apksigner, "verify", "--print-certs", str(apk)),
        args.package_id, args.cert_sha256,
    )
    with apk.open("rb") as stream:
        info["artifact_sha256"] = hashlib.file_digest(stream, "sha256").hexdigest()
    info["artifact_bytes"] = apk.stat().st_size
    # A candidate JSON is just evidence. No publish action is implemented.
    print(json.dumps(info, indent=2, ensure_ascii=False))

def main() -> None:
    if len(sys.argv) > 1 and sys.argv[1] == "android-manifest":
        android_manifest_cli(sys.argv[2:])
        return
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--base", required=True, help="known baseline commit or ref")
    target = parser.add_mutually_exclusive_group(required=True)
    target.add_argument("--target", help="compare another commit or ref")
    target.add_argument("--worktree", action="store_true", help="include local tracked and untracked edits; never release-ready")
    args = parser.parse_args()
    repo = Path(__file__).resolve().parent.parent
    a = commit(repo, args.base)
    if args.worktree:
        b = None
        paths = nul_paths(git(repo, "diff", "--name-only", "-z", "--no-renames", a, "--"))
        paths += nul_paths(git(repo, "ls-files", "--others", "--exclude-standard", "-z"))
    else:
        b = commit(repo, args.target)
        paths = nul_paths(git(repo, "diff", "--name-only", "-z", "--no-renames", a, b, "--"))
    result = plan(paths)
    result.update({"base_commit": a, "target_commit": b, "working_tree": args.worktree})
    print(json.dumps(result, indent=2, ensure_ascii=False))


if __name__ == "__main__":
    main()
