"""HeyPet canonical verification entry. Local, non-publishing, evidence-first.

Use --plan before large runs; --profile full executes every local suite.
Acceptance/release profiles may be blocked by absent tools or native devices.
No existing application database or authenticated browser is reused.
"""
from __future__ import annotations

import argparse
from dataclasses import dataclass, asdict
from datetime import datetime, timezone
import hashlib
import json
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import time
from typing import Callable

ROOT=Path(__file__).resolve().parents[1]
WIN=sys.platform=="win32"
PROFILES=("quick","full","acceptance","release")
DEFAULT_SCOPES=("repo","backend","web","flutter","integration","android","physical","release")
SCOPES=(*DEFAULT_SCOPES,"dev")
LINK_TESTS=(
    ("test/native_media_lifecycle_test.dart","file link after scan is preserved and never offered as disposable"),
    ("test/native_media_store_test.dart","link file fails closed and preserves the index"),
    ("test/native_media_store_test.dart","symlinked account directory is not read or written"),
    ("test/native_storage_measurement_test.dart","skips links and unexpected directories without counting their targets"),
    ("test/native_storage_measurement_test.dart","account media directory cannot be replaced by a link"),
    ("test/native_pet_restoration_executor_test.dart","local symlink file never falls back to remote reads"),
)
SOURCE_ROOTS=("server/src/","server/tests/","frontend/src/","frontend/public/","flutter/lib/",
              "flutter/test/","flutter/integration_test/","flutter/android/","flutter/ios/",
              "scripts/","skills/","docs/","flutter/assets/","flutter/web/","shared/")

@dataclass(frozen=True)
class Step:
    id:str
    scope:str
    evidence:str
    command:tuple[str,...]
    cwd:Path=ROOT
    timeout:int=900
    env:dict[str,str]|None=None
    # A missing required prerequisite must never become a successful check.
    blocked:str|None=None

def utc()->str:return datetime.now(timezone.utc).isoformat()

def resolve_tool(name:str)->str|None:
    return shutil.which(name)

def command_for(tool:str,*args:str)->tuple[str,...]:
    resolved=resolve_tool(tool)
    if not resolved:return (tool,*args)
    return (resolved,*args)

def server_python()->str:
    local=ROOT/"server"/".venv"/("Scripts/python.exe" if WIN else "bin/python")
    return str(local) if local.is_file() else sys.executable

def git_bytes(args:list[str])->bytes:
    return subprocess.check_output(["git","-C",str(ROOT),*args],stderr=subprocess.DEVNULL)

def fingerprint()->dict:
    """Current source identity, including uncommitted tracked and new source.
    No secrets, diff text or file bytes are written to evidence.
    """
    head=git_bytes(["rev-parse","HEAD"]).decode().strip()
    digest=hashlib.sha256()
    digest.update(head.encode())
    digest.update(git_bytes(["diff","--binary","HEAD","--",*SOURCE_ROOTS,
                            "Dockerfile","docker-compose.yml",".github/workflows",
                            "flutter/pubspec.yaml","flutter/pubspec.lock",
                            "frontend/package.json","frontend/package-lock.json","server/requirements.txt","AGENTS.md"]))
    paths=git_bytes(["ls-files","--others","--exclude-standard","-z"]).decode("utf-8","surrogateescape").split("\0")
    for name in sorted(p for p in paths if p and p.startswith(SOURCE_ROOTS)):
        relative=Path(name)
        if any(part.startswith(".env") for part in relative.parts) or relative.suffix in (".jks",".p12",".pfx",".keystore",".dpapi",".db",".pyc"):
            continue
        path=ROOT/relative
        if path.is_file() and not path.is_symlink() and path.resolve().is_relative_to(ROOT):
            digest.update(name.encode("utf-8","surrogateescape"))
            digest.update(hashlib.sha256(path.read_bytes()).digest())
    dirty=bool(git_bytes(["status","--porcelain"]))
    return {"head":head,"source_sha256":digest.hexdigest(),"dirty":dirty}

def step(id:str,scope:str,evidence:str,tool:str,args:list[str],cwd:Path=ROOT,timeout:int=900,env=None)->Step:
    return Step(id,scope,evidence,command_for(tool,*args),cwd,timeout,env,
                None if resolve_tool(tool) or Path(tool).is_file() else f"Missing tool: {tool}")

def plan(profile:str, scopes:set[str], output:Path, *, linux_image:str|None=None,
         apk:Path|None=None, docker_browser_runtime:Path|None=None,
         cross_client:bool=False, python_runtime:Path|None=None, s3_module:Path|None=None, backend_image:str|None=None, prepare_runtime:bool=False, minio_binary:Path|None=None,minio_sha256:str|None=None,minio_manifest:Path|None=None,prepare_minio:bool=False,physical_serial:str|None=None,physical_previous_apk:Path|None=None,physical_fixture_name:str|None=None,physical_fixture_weight:str|None=None,dev_serial:str|None=None,dev_empty:bool=False,dev_fixture_name:str|None=None)->list[Step]:
    steps=[]
    def add(s:Step):
        if s.scope in scopes:steps.append(s)
    # Keep already established canonical scripts as the single implementations.
    add(step("git-diff","repo","static","git",["diff","--check"]))
    add(step("runtime-secret-paths","repo","index runtime secret filename guard",sys.executable,["scripts/qa/check_runtime_paths.py"]))
    add(step("catalog","repo","static",sys.executable,["scripts/generate-pet-config.py","--check"]))
    add(step("native-declarations","repo","static",sys.executable,["scripts/check-native-config.py"]))
    add(step("qa-runner-contract","repo","unit",sys.executable,["-m","unittest","-v","scripts.tests.test_full_runner","scripts.tests.test_android_dev_navigation","scripts.tests.test_flutter_auto_reload"]))
    add(step("backend-contract","backend","test",server_python(),
            ["-m","pytest","tests/test_backup_contract.py","-q"],ROOT/"server",600))
    add(step("web-typecheck","web","static","npm",["run","typecheck"],ROOT/"frontend",600))
    add(step("flutter-analyze","flutter","static","flutter",["analyze","--no-pub"],ROOT/"flutter",900))
    if profile=="quick":
        add(step("flutter-onboarding","flutter","offline-first, demo exit and server authentication contract","flutter",
            ["test","--no-pub","test/account_auth_screen_test.dart","test/home_shell_contract_test.dart","test/home_tab_swipe_test.dart",
             "test/sync_backup_screen_test.dart","test/server_endpoint_settings_test.dart",
             "test/miuix_details_layout_test.dart","test/details_period_navigation_test.dart",
             "test/insights_toolbar_report_test.dart","test/lesson_subroute_test.dart",
             "test/demo_sandbox_test.dart",
                "test/pet_acquisition_profile_test.dart",
             "test/miuix_insights_layout_test.dart","test/insights_metrics_baseline_test.dart",
             "test/insights_weight_formatting_test.dart","test/pet_profile_contract_test.dart",
             "test/photos_screen_test.dart","test/photo_state_test.dart",
             "test/image_upload_widget_test.dart","test/settings_media_consumers_test.dart",
             "test/miuix_shared_controls_test.dart","test/miuix_button_variants_test.dart",
             "test/miuix_preference_group_test.dart","test/miuix_select_test.dart",
             "test/miuix_back_navigation_test.dart","test/record_form_dialog_contract_test.dart",
             "test/record_tab_swipe_test.dart", "test/miuix_form_controls_test.dart",
             "test/main_tab_miuix_controls_test.dart","test/miuix_settings_segmented_test.dart",
             "test/appearance_theme_test.dart","test/online_lessons_media_test.dart",
             "test/specialized_miuix_controls_test.dart","test/report_print_dialog_test.dart","--reporter","expanded"],
            ROOT/"flutter",600))
    if profile!="quick":
        if WIN:
            # Windows native wrapper and portable contracts; POSIX process,
            # symlink and special filename tests must run on a real Linux FS.
            add(step("project-script-tests-windows","repo","Windows unit",sys.executable,
                ["-m","unittest","-v", "scripts.tests.test_flutter_test_runner",
                 "scripts.tests.test_full_runner","scripts.tests.test_android_dev_navigation","scripts.tests.test_flutter_auto_reload","scripts.tests.test_runtime_paths","scripts.tests.test_pet_catalog_generation",
                 "scripts.tests.test_plan_release"],timeout=900))
            if linux_image:
                add(step("project-script-tests-linux","repo","Linux full script unit",sys.executable,
                    ["scripts/qa/linux_script_contracts.py","--output",str(output/"linux-script-contracts"),
                     "--image",linux_image],timeout=1200))
            else:
                add(Step("project-script-tests-linux","repo","Linux full script unit",(),blocked="Supply --linux-image; POSIX process and special filename tests cannot run on Windows."))
        else:
            add(step("project-script-tests","repo","unit",sys.executable,["-m","unittest","discover","-s","scripts/tests","-v"],timeout=900))
        node_tests=sorted(str(p.relative_to(ROOT)) for p in (ROOT/"scripts/tests").glob("*.test.mjs"))
        if node_tests:add(step("node-script-tests","repo","unit","node",["--test",*node_tests]))
        # Reuse subprocess-isolated pytest fixtures and native Flutter wrapper.
        if backend_image:
            import uuid
            name="heypet-qa-backend-"+uuid.uuid4().hex[:10]
            mounts=[]
            for filename in ("src","tests","pytest.ini"):
                mounts+=["--mount",f"type=bind,source={ROOT/'server'/filename},target=/app/{filename},readonly"]
            add(step("backend-all-linux","backend","production-platform Linux test","docker",
                ["run","--rm","--name",name,"--network","none","--cpus","4","--memory","4g",*mounts,
                 "-w","/app","-e","PYTHONDONTWRITEBYTECODE=1","--entrypoint","python",
                 backend_image,"-m","pytest","tests","-q"],timeout=2700))
        elif WIN:
            add(Step("backend-all-linux","backend","production-platform Linux test",(),blocked="Supply --backend-image (local HeyPet Docker runtime image); Windows secure file inventory/symlink semantics differ."))
        else:
            add(step("backend-all","backend","test",server_python(),["-m","pytest","tests","-q"],ROOT/"server",1800))
        add(step("web-all","web","test","npm",["run","test:run","--","--maxWorkers=2"],ROOT/"frontend",1800))
        add(step("web-build","web","build","npm",["run","build"],ROOT/"frontend",1800))
        if WIN:
            add(step("flutter-all","flutter","test","pwsh",["-NoProfile","-File",str(ROOT/"scripts/run-flutter-test.ps1"),"--no-pub","--reporter","expanded"],timeout=1800))
        else:
            add(step("flutter-all","flutter","test","bash",[str(ROOT/"scripts/run-flutter-test.sh"),"--no-pub","--reporter","expanded"],timeout=1800))
    if profile in ("acceptance","release"):
        if prepare_runtime:add(step("qa-runtime","integration","isolated QA dependency provisioning",sys.executable,["scripts/qa/bootstrap_runtime.py"],timeout=600))
        args=["scripts/qa/docker_web.py","--output",str(output/"docker-web")]
        if docker_browser_runtime:args+=["--playwright-module",str(docker_browser_runtime)]
        add(step("docker-two-web","integration","actual isolated service + browser",sys.executable,args,timeout=1800))
        if s3_module:
            transport=["scripts/qa/backup_transport.py","--output",str(output/"backup-transport"),"--s3-module",str(s3_module)]
            if python_runtime:transport+=["--python-runtime",str(python_runtime)]
            add(step("backup-transport","integration","real local DAV/S3rver + SigV4",sys.executable,transport,timeout=1800))
        else:
            add(Step("backup-transport","integration","real local DAV/S3rver + SigV4",(),blocked="Supply --s3-module (local S3rver) and optional --python-runtime (WsgiDAV, cheroot, botocore)."))
        if prepare_minio:
            add(step("prepare-minio","integration","pinned official MinIO Linux build",sys.executable,["scripts/qa/build_minio.py","--output",str(output/"minio-build")],timeout=3600))
            minio_binary=ROOT/"output/qa-runtime/minio-linux-amd64"
            minio_manifest=ROOT/"output/qa-runtime/minio-build-manifest.json"
        if minio_binary and (minio_sha256 or minio_manifest) and backend_image:
            minio=["scripts/qa/minio_live.py","--output",str(output/"minio"),"--binary",str(minio_binary),"--image",backend_image]
            minio+=(["--manifest",str(minio_manifest)] if minio_manifest else ["--sha256",minio_sha256])
            if python_runtime:minio+=["--python-runtime",str(python_runtime)]
            add(step("minio-real-auth","integration","actual MinIO auth + V2 roundtrip",sys.executable,minio,timeout=1500))
        else:
            add(Step("minio-real-auth","integration","actual MinIO auth + V2 roundtrip",(),blocked="Verified official MinIO Linux binary and --backend-image required; S3rver is not auth acceptance."))
        if cross_client or profile=="release":
            if WIN:
                if linux_image:
                    add(step("cross-client-journey","integration","real-account Web/Flutter Linux snapshot",sys.executable,
                        ["scripts/qa/cross_client.py","--output",str(output/"cross-client"),"--flutter-image",linux_image],timeout=7500))
                else:
                    add(Step("cross-client-journey","integration","real-account Web/Flutter journey",(),blocked="Supply --linux-image for isolated POSIX cross-client browser journey; Windows browser smoke is not a substitute."))
            else:
                add(step("cross-client-journey","integration","real-account Web/Flutter journey","bash",
                         ["scripts/smoke-sync-e2e.sh"],timeout=3600,env={
                           "HAYPET_RUN_WEB_SMOKE":"1","HAYPET_RUN_AUTH_JOURNEY":"1",
                           "HAYPET_RUN_NATIVE_RECORD_SMOKE":"1","HAYPET_UI_AUDIT_DIR":str(output/"cross-client")}))
        if apk:
            add(step("android-ui","android","actual signed emulator UI",sys.executable,
                     ["scripts/qa/android_ui.py","--apk",str(apk),"--output",str(output/"android-ui")],timeout=1200))
        elif profile=="release":
            add(Step("android-ui","android","actual signed emulator UI",(),blocked="Pass --apk with a locally verified signed candidate. No automatic publishing."))
        if profile=="release":
            add(step("public-readiness","release","redacted heuristic history/worktree audit",sys.executable,["scripts/qa/public_readiness.py","--output",str(output/"public-readiness.json")],timeout=1200))
            if not physical_serial:
                add(Step("arm64-device","release","physical ARM64",(),blocked="Explicit authorized device and synthetic fixture required; never install over a user's app automatically."))
            add(Step("icloud-device","release","physical iOS/iCloud",(),blocked="Native iCloud execution requires signed iOS provisioning and an authorized device."))
    if physical_serial:
        if apk and physical_previous_apk and physical_fixture_name and physical_fixture_weight:
            add(step("arm64-upgrade","physical","signed actual ARM64 local-data upgrade",sys.executable,[
                "scripts/qa/android_physical_upgrade.py","--serial",physical_serial,
                "--apk",str(apk),"--previous-apk",str(physical_previous_apk),
                "--fixture-name",physical_fixture_name,"--fixture-weight",physical_fixture_weight,
                "--output",str(output/"physical-upgrade")],timeout=900))
        else:
            add(Step("arm64-upgrade","physical","actual ARM64",(),blocked="Explicit previous APK and synthetic QA fixture required."))
    if "dev" in scopes:
        if not dev_serial or dev_empty == bool(dev_fixture_name):
            add(Step("dev-navigation","dev","actual already-foreground DEV app, no install",(),blocked=
                "Explicit --dev-serial and exactly one of --dev-empty/--dev-fixture-name required; never launch a device app."))
        else:
            args=["scripts/qa/android_dev_navigation.py","--serial",dev_serial,
                  "--output",str(output/"dev-navigation")]
            if dev_empty:args+=["--empty"]
            else:args+=["--fixture-name",dev_fixture_name]
            add(step("dev-navigation","dev","actual already-foreground DEV app, no install",sys.executable,args,timeout=900))
    return steps

def decode_log(path:Path)->str:
    data=path.read_bytes()
    if data.startswith((b"\xff\xfe",b"\xfe\xff")):return data.decode("utf-16",errors="replace")
    return data.decode("utf-8-sig",errors="replace")

def windows_link_only(log:str)->bool:
    # Match failure labels AND platform error. A six-test count alone is insufficient.
    failures=[line for line in log.splitlines() if "[E]" in line]
    if len(failures)!=len(LINK_TESTS):return False
    for file,name in LINK_TESTS:
        if sum(file in line.replace("\\","/") and name in line for line in failures)!=1:return False
    return bool(re.search(r"errno\s*=\s*1314|error(?: code)?\s*1314|A required privilege is not held",log,re.I))

def run_step(s:Step,output:Path)->dict:
    record={"id":s.id,"scope":s.scope,"evidence":s.evidence,"started_at":utc(),"command":list(s.command)}
    if s.blocked:return {**record,"status":"blocked","reason":s.blocked,"completed_at":utc()}
    log=output/(s.id+".log")
    start=time.monotonic()
    env=os.environ.copy();env.setdefault("PYTHONUTF8","1");env.update(s.env or {})
    # Do not permit a host's implicit real account or backend-test variables to
    # redirect ordinary verification into a real service.
    isolation_prefixes=("HAYPET_NATIVE_RECORD_","HAYPET_PET_CONFIG_","HAYPET_USER_TAG_",
                        "HAYPET_R1_","HAYPET_R4_")
    for key in tuple(env):
        if key.startswith(isolation_prefixes) or key=="HAYPET_EXPECT_SERVER_BUILD":
            if not (s.env and key in s.env):env.pop(key,None)
    try:
        with log.open("wb") as f:
            result=subprocess.run(s.command,cwd=s.cwd,env=env,stdout=f,stderr=subprocess.STDOUT,
                                  timeout=s.timeout,check=False)
        code=result.returncode
        status="passed" if code==0 else "failed"
        if s.id=="flutter-all" and WIN and code!=0 and windows_link_only(decode_log(log)):
            status="platform-limited"
        return {**record,"status":status,"exit_code":code,"log":str(log.relative_to(output)),
                "duration_sec":round(time.monotonic()-start,2),"completed_at":utc()}
    except (OSError,subprocess.TimeoutExpired) as exc:
        return {**record,"status":"blocked" if isinstance(exc,OSError) else "failed",
                "reason":type(exc).__name__,"log":str(log.relative_to(output)),
                "duration_sec":round(time.monotonic()-start,2),"completed_at":utc()}

def linux_retest(output:Path,image:str)->Step:
    # Bind only the Flutter folder read-only. No user data, no existing container,
    # Docker --rm and unique name. Explicit image must contain pinned Flutter.
    import uuid
    name="heypet-qa-linux-"+uuid.uuid4().hex[:10]
    pat="|".join(name for _,name in LINK_TESTS)
    files=" ".join(sorted({file for file,_ in LINK_TESTS}))
    sh=("set -e; mkdir -p /qa/retest; cd /qa/retest; "
        "cp -r /src/lib /src/test /src/assets /src/pubspec.yaml /src/pubspec.lock /src/shorebird.yaml /src/l10n.yaml /src/analysis_options.yaml .; "
        "flutter pub get; flutter test --no-pub --reporter expanded --name "
        + "'" + pat + "' "+files)
    return step("flutter-linux-links","flutter","Linux exact permission-limited tests","docker",
        ["run","--rm","--name",name,"--memory","4g","--cpus","3","--mount",
         f"type=bind,source={ROOT/'flutter'},target=/src,readonly","--entrypoint","bash",image,"-c",sh],
        timeout=1200)

def is_gate_pass(records:list[dict],profile:str)->bool:
    # Visual assessment remains separate; screenshots do not certify layout.
    return bool(records) and all(r["status"] in ("passed","platform-limited-covered") for r in records)

def main()->int:
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--profile",choices=PROFILES,default="full")
    parser.add_argument("--scope",choices=SCOPES,action="append")
    parser.add_argument("--output",type=Path)
    parser.add_argument("--plan",action="store_true")
    parser.add_argument("--prepare-minio",action="store_true",help="Build pinned official MinIO locally only if absent")
    parser.add_argument("--minio-binary",type=Path,help="Verified MinIO Linux binary built from official source")
    parser.add_argument("--minio-sha256",help="Checksum of verified local MinIO binary")
    parser.add_argument("--backend-image",help="Local HeyPet Docker runtime image for full Linux backend tests")
    parser.add_argument("--linux-image",help="Explicit local Flutter Linux test image for exact Windows privilege failures")
    parser.add_argument("--apk",type=Path,help="Locally signed candidate; emulator UI only, no upload")
    parser.add_argument("--playwright-module",type=Path,help="Path to isolated playwright-core/index.mjs")
    parser.add_argument("--physical-serial",help="Explicitly authorized connected ARM64 device for non-destructive signed QA upgrade")
    parser.add_argument("--physical-previous-apk",type=Path)
    parser.add_argument("--physical-fixture-name",help="Existing synthetic QA-prefixed pet name")
    parser.add_argument("--physical-fixture-weight",help="Existing synthetic weight in grams")
    parser.add_argument("--dev-serial",help="Explicit device already showing the DEV app in foreground; no launch/install")
    dev_fixture=parser.add_mutually_exclusive_group()
    dev_fixture.add_argument("--dev-empty",action="store_true",help="Already empty, local visitor DEV fixture")
    dev_fixture.add_argument("--dev-fixture-name",help="Already existing QA-prefixed local synthetic pet")
    parser.add_argument("--cross-client",action="store_true")
    parser.add_argument("--prepare-runtime",action="store_true",help="Provision pinned local QA dependencies in output/qa-runtime before acceptance")
    parser.add_argument("--python-runtime",type=Path)
    parser.add_argument("--s3-module",type=Path)
    args=parser.parse_args()
    if (args.dev_serial or args.dev_empty or args.dev_fixture_name) and "dev" not in (args.scope or []):
        parser.error("DEV smoke is opt-in: pass --scope dev explicitly")
    runtime=ROOT/"output/qa-runtime"
    minio_manifest=None
    if args.minio_binary is None:
        receipt=runtime/"minio-build-manifest.json"
        if receipt.is_file():
            try:
                record=json.loads(receipt.read_text(encoding="utf-8-sig"))
                if record.get("exit")==0 and record.get("sha256") and (runtime/"minio-linux-amd64").is_file():
                    args.minio_binary=runtime/"minio-linux-amd64";minio_manifest=receipt
            except (OSError,ValueError,KeyError):pass
    if args.playwright_module is None and (args.prepare_runtime or (runtime/"browser/node_modules/playwright-core/index.mjs").is_file()):
        args.playwright_module=runtime/"browser/node_modules/playwright-core/index.mjs"
    if args.python_runtime is None and (args.prepare_runtime or (runtime/"python").is_dir()):args.python_runtime=runtime/"python"
    if args.s3_module is None and (args.prepare_runtime or (runtime/"s3/node_modules/s3rver").is_dir()):args.s3_module=runtime/"s3/node_modules/s3rver"
    output=(args.output or ROOT/"output/playwright"/datetime.now().strftime("qa-%Y%m%d-%H%M%S-%f")).resolve()
    scopes=set(args.scope or DEFAULT_SCOPES)
    steps=plan(args.profile,scopes,output,linux_image=args.linux_image,apk=args.apk,
               docker_browser_runtime=args.playwright_module,cross_client=args.cross_client,python_runtime=args.python_runtime,s3_module=args.s3_module,backend_image=args.backend_image,prepare_runtime=args.prepare_runtime,minio_binary=args.minio_binary,minio_sha256=args.minio_sha256,minio_manifest=minio_manifest,prepare_minio=args.prepare_minio,physical_serial=args.physical_serial,physical_previous_apk=args.physical_previous_apk,physical_fixture_name=args.physical_fixture_name,physical_fixture_weight=args.physical_fixture_weight,dev_serial=args.dev_serial,dev_empty=args.dev_empty,dev_fixture_name=args.dev_fixture_name)
    if not steps:parser.error("No steps selected; change --scope or --profile")
    if args.plan:
        print(json.dumps({"profile":args.profile,"output":str(output),"steps":[{**asdict(s),"cwd":str(s.cwd)} for s in steps]},ensure_ascii=False,indent=2))
        return 0
    output.mkdir(parents=True,exist_ok=False)
    report={"schema":2,"profile":args.profile,"scopes":sorted(scopes),"started_at":utc(),
            "source":fingerprint(),"steps":[],"visual_review":"required for screenshots; do not infer from automation",
            "publish_authorized":False}
    manifest=output/"qa-report.json"
    def persist():manifest.write_text(json.dumps(report,ensure_ascii=False,indent=2),encoding="utf-8")
    persist()
    for s in steps:
        print(f"[RUN] {s.id}: {s.evidence}",flush=True)
        record=run_step(s,output)
        report["steps"].append(record);persist()
        print(f"[{record['status']}] {s.id}",flush=True)
        if record["status"]=="platform-limited" and args.linux_image:
            child=run_step(linux_retest(output,args.linux_image),output)
            report["steps"].append(child)
            if child["status"]=="passed":
                evidence=decode_log(output/child["log"])
                if re.search(r"\+6: All tests passed!",evidence):
                    record["status"]="platform-limited-covered"
                    record["reason"]="Exact Windows permission failures re-run on Linux; Windows limitations remain."
            persist()
    report["completed_at"]=utc()
    report["source_after"]=fingerprint()
    stable=report["source"]["source_sha256"]==report["source_after"]["source_sha256"]
    report["source_unchanged"]=stable
    report["gate_passed"]=stable and is_gate_pass(report["steps"],args.profile) and (args.profile!="release" or set(DEFAULT_SCOPES).issubset(scopes))
    persist()
    print(f"Evidence: {manifest}; gate_passed={report['gate_passed']}",flush=True)
    return 0 if report["gate_passed"] else 1

if __name__=="__main__":raise SystemExit(main())
