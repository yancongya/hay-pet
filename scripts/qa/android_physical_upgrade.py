"""Explicit, non-destructive ARM64 signed QA upgrade. Never clears or uninstalls.

Run only on an authorized physical device containing the named synthetic QA
pet and weight. An exact prior installed APK hash and signed candidate manifest
are mandatory. Screenshots are restricted to the app and crop the system bar.
"""
from __future__ import annotations
import argparse, hashlib, io, json, os, re, shutil, subprocess, time, uuid
from pathlib import Path
import xml.etree.ElementTree as ET

PACKAGE = "io.github.yancongya.heypet"
CERT = "87322b3f36c6a406616d6f2e2dfcc8f8ae0a21579068e9cbb3cc101a03eac844"

def verified_apk(path: Path) -> tuple[str, dict]:
    manifest = json.loads((path.parent / "android-direct-manifest.json").read_text(encoding="utf-8-sig"))
    digest = hashlib.sha256(path.read_bytes()).hexdigest()
    if (manifest.get("artifact_sha256") != digest or manifest.get("artifact_bytes") != path.stat().st_size
            or manifest.get("package_id") != PACKAGE or manifest.get("signer_sha256") != CERT
            or manifest.get("channel") != "android-direct"):
        raise RuntimeError("Candidate identity/hash does not match release manifest")
    return digest, manifest

def main() -> int:
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument("--serial",required=True)
    parser.add_argument("--apk",type=Path,required=True)
    parser.add_argument("--previous-apk",type=Path,required=True)
    parser.add_argument("--fixture-name",required=True)
    parser.add_argument("--fixture-weight",required=True)
    parser.add_argument("--output",type=Path,required=True)
    args=parser.parse_args()
    if not re.fullmatch(r"QA[A-Za-z0-9_-]{1,30}",args.fixture_name):
        parser.error("Explicit synthetic QA pet required (QA prefix)")
    if not re.fullmatch(r"[0-9]+(?:\.[0-9]+)?",args.fixture_weight):
        parser.error("Numeric fixture weight required")
    if args.serial.startswith("emulator-") or not re.fullmatch(r"[A-Za-z0-9_:.\-]+",args.serial):
        parser.error("Explicit physical device serial required")
    new, manifest=verified_apk(args.apk.resolve())
    old, old_manifest=verified_apk(args.previous_apk.resolve())
    if old == new: parser.error("Upgrade requires distinct APKs")
    if manifest["build_number"] < old_manifest["build_number"]: parser.error("Downgrade forbidden")
    adb=shutil.which("adb")
    if not adb:
        sdk=Path(os.environ.get("ANDROID_HOME") or os.environ.get("ANDROID_SDK_ROOT") or Path(os.environ.get("LOCALAPPDATA",""))/"Android/sdk")
        adb=str(sdk/"platform-tools"/("adb.exe" if os.name=="nt" else "adb"))
    if not Path(adb).is_file(): raise RuntimeError("ADB not found")
    from PIL import Image
    d=args.output.resolve();d.mkdir(parents=True,exist_ok=False)
    results={"success":False,"candidate_sha256":new,"previous_sha256":old,"checks":[]}
    def save():
        (d/"result.json").write_text(json.dumps(results,ensure_ascii=False,indent=2),encoding="utf-8")
    def run(*cmd,timeout=45):
        return subprocess.check_output([adb,"-s",args.serial,*cmd],timeout=timeout,stderr=subprocess.STDOUT)
    def check(name,condition):
        if not condition: raise RuntimeError(name)
        results["checks"].append(name);save()
    def installed_hash():
        paths=run("shell","pm","path",PACKAGE).decode().splitlines()
        if len(paths)!=1 or not paths[0].startswith("package:/data/app/") or not paths[0].endswith("/base.apk"):
            raise RuntimeError("Exact single installed base APK required")
        path=paths[0].split("package:",1)[1]
        return run("shell","sha256sum",path).decode().split()[0].lower()
    def focus():
        f=run("shell","dumpsys","window").decode(errors="replace")
        if not any("mCurrentFocus" in l and PACKAGE+"/" in l for l in f.splitlines()):
            raise RuntimeError("HeyPet is not the focused app; stop to protect other apps")
    def read():
        focus()
        path="/sdcard/HeyPetQA-"+uuid.uuid4().hex+".xml"
        try:
            run("shell","uiautomator","dump",path)
            t=ET.fromstring(run("exec-out","cat",path))
        finally:
            run("shell","rm","-f",path)
        nodes=[n for n in t.iter("node") if n.get("package")==PACKAGE]
        if not nodes: raise RuntimeError("No HeyPet accessibility nodes")
        return nodes
    def text(nodes):
        return "\n".join(n.get("text","")+"\n"+n.get("content-desc","") for n in nodes)
    def capture(name,nodes):
        focus()
        with Image.open(io.BytesIO(run("exec-out","screencap","-p"))) as im:
            im.crop((0,round(im.height*.055),im.width,im.height)).save(d/(name+".png"))
        (d/(name+".txt")).write_text(text(nodes),encoding="utf-8")
    def tap(label,nodes=None):
        nodes=nodes or read()
        found=[n for n in nodes if any(v==label or v.startswith(label+"\n") for v in (n.get("text",""),n.get("content-desc","")))]
        if not found: raise RuntimeError("App control missing: "+label)
        x1,y1,x2,y2=map(int,re.findall(r"\d+",found[-1].get("bounds","")))
        focus();run("shell","input","tap",str((x1+x2)//2),str((y1+y2)//2))
        time.sleep(1.1)
    def launch(restart=False):
        if restart: run("shell","am","force-stop",PACKAGE)
        run("shell","am","start","-n",PACKAGE+"/.MainActivity")
        time.sleep(3)
        return read()
    def fixture(nodes):
        content=text(nodes)
        return args.fixture_name in content and (args.fixture_weight+" g") in content
    try:
        check("authorized physical ARM64",run("get-state").strip()==b"device" and run("shell","getprop","ro.product.cpu.abi").strip()==b"arm64-v8a" and run("shell","getprop","ro.kernel.qemu").strip()!=b"1")
        check("exact previously installed QA candidate",installed_hash()==old)
        nodes=launch()
        check("identified local synthetic fixture",fixture(nodes))
        capture("01-before-upgrade",nodes)
        focus()
        # Android PackageManager verifies that both packages have the same signer.
        check("same-package upgrade succeeded",b"Success" in run("install","-r",str(args.apk.resolve()),timeout=300))
        check("exact new APK installed",installed_hash()==new)
        nodes=launch(restart=True)
        check("local pet and weight survive signed upgrade",fixture(nodes))
        capture("02-after-upgrade",nodes)
        check("five navigation tabs",all(label in text(nodes) for label in ("首页","明细","新建记录","洞察","相册")))
        tap("明细",nodes);nodes=read()
        check("persisted record visible in details",args.fixture_weight+"g" in text(nodes))
        capture("03-details",nodes)
        tap("首页",nodes);nodes=read();tap("设置",nodes);nodes=read()
        tap("云服务",nodes);nodes=read()
        check("offline mode with three distinct choices",all(label in text(nodes) for label in ("离线模式","备份同步","云端协同","使用中")))
        capture("04-local-mode",nodes)
        tap("备份同步",nodes);nodes=read()
        check("backup options present","WebDAV" in text(nodes) and "S3" in text(nodes))
        capture("05-backup-mode",nodes)
        tap("云端协同",nodes);nodes=read()
        check("server setup gated before login","配置服务端后登录" in text(nodes) and "登录或注册" not in text(nodes))
        capture("06-cloud-mode",nodes)
        tap("配置服务端后登录",nodes);nodes=read()
        check("server onboarding is visible","自建服务端" in text(nodes) and "保存并使用" in text(nodes))
        capture("07-server-setup",nodes)
        results["success"]=True;save();return 0
    except Exception as error:
        results["error"]=str(error)[:600];save();print("Physical upgrade blocked/failed; app data not cleared.");return 1

if __name__=="__main__":raise SystemExit(main())
