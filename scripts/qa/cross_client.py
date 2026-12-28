'''Run existing POSIX HeyPet smoke in an isolated Linux source snapshot.'''
from pathlib import Path
import argparse, hashlib, json, os, shutil, subprocess as sp, uuid
ROOT=Path(__file__).resolve().parents[2]
ALLOWED=('server/','frontend/','flutter/','scripts/','skills/','docs/','.planning/','.github/')
ROOT_FILES={'AGENTS.md','CLAUDE.md','README.md','README_EN.md','Dockerfile','docker-compose.yml','.gitignore'}
def copy_source_snapshot(snap):
    count=0
    source=sp.check_output(['git','-C',str(ROOT),'ls-files','-z','--cached','--others','--exclude-standard']).decode('utf8',errors='surrogateescape').split('\0')
    for filename in sorted(set(source)-{''}):
        if filename.startswith(("server/data/","server/logs/")):continue
        if not (filename.startswith(ALLOWED) or filename in ROOT_FILES):continue
        rel=Path(filename)
        if any(part.startswith('.env') or part in {'.venv','node_modules','build','.dart_tool','output','key.properties','__pycache__','.jwt_secret','.initial_admin_password','google-services.json','GoogleService-Info.plist'} for part in rel.parts) or rel.suffix.lower() in ('.p12','.jks','.keystore','.pfx','.dpapi','.sqlite3','.db','.pyc'):continue
        src=ROOT/rel
        if not src.is_file() or src.is_symlink() or not src.resolve().is_relative_to(ROOT):continue
        dst=snap/rel;dst.parent.mkdir(parents=True,exist_ok=True);shutil.copy2(src,dst);count+=1
    return count

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output',type=Path,required=True)
    p.add_argument('--flutter-image',required=True)
    p.add_argument('--phase',choices=('full','browser'),default='full',help='Explicit focused browser/native-HTTP retry; full is the default')
    a=p.parse_args();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    snap=out/'source-snapshot';snap.mkdir()
    evidence=out/'evidence';evidence.mkdir()
    ctx=out/'image-context';ctx.mkdir()
    name='heypet-qa-cross-'+uuid.uuid4().hex[:12];created=False;success=False;cleanup=False;error=None;image=None;count=0
    def docker(*cmd):return sp.check_output(['docker',*cmd],stderr=sp.STDOUT,text=True).strip()
    try:
        count=copy_source_snapshot(snap)
        base_id=docker('image','inspect',a.flutter_image,'--format','{{.Id}}')
        for src,dest in [(ROOT/'scripts/qa/Dockerfile.crossclient',ctx/'Dockerfile'),(ROOT/'server/requirements.txt',ctx/'requirements.txt'),(ROOT/'frontend/package.json',ctx/'package.json'),(ROOT/'frontend/package-lock.json',ctx/'package-lock.json')]:shutil.copy2(src,dest)
        digest=hashlib.sha256(base_id.encode()+(ctx/'Dockerfile').read_bytes()+(ctx/'requirements.txt').read_bytes()+(ctx/'package.json').read_bytes()+(ctx/'package-lock.json').read_bytes()).hexdigest()[:14]
        image='heypet-qa-crossclient:'+digest
        try:docker('image','inspect',image,'--format','{{.Id}}')
        except sp.CalledProcessError:
            with (out/'image-build.log').open('wb') as f:sp.run(['docker','build','--build-arg','FLUTTER_IMAGE='+a.flutter_image,'-t',image,str(ctx)],stdout=f,stderr=sp.STDOUT,check=True)
        script=("set -e; mkdir -p /qa/project; cp -a /input/. /qa/project/; cd /qa/project; "
                "git init -q; git add -A; git -c user.name=QA -c user.email=qa@example.test commit -qm 'isolated QA snapshot'; "
                "flutter config --enable-web; (cd flutter && flutter pub get); cp -a /qa-template/frontend/node_modules frontend/; "
                f"export HAYPET_QA_PHASE={a.phase} HAYPET_RUN_WEB_SMOKE=1 HAYPET_RUN_AUTH_JOURNEY=1 HAYPET_RUN_NATIVE_RECORD_SMOKE=1 HAYPET_UI_AUDIT_DIR=/evidence; "
                "bash scripts/smoke-sync-e2e.sh")
        cmd=['docker','run','--rm','--name',name,'--cpus','4','--memory','8g','--shm-size','1g',
             '--mount',f'type=bind,source={snap},target=/input,readonly','--mount',f'type=bind,source={evidence},target=/evidence',
             '--entrypoint','bash',image,'-c',script]
        with (out/'journey.log').open('wb') as f:
            created=True
            sp.run(cmd,stdout=f,stderr=sp.STDOUT,check=True,timeout=7200)
        success=True
    except Exception as exc:error=type(exc).__name__ if isinstance(exc,sp.CalledProcessError) else str(exc)
    finally:
        try:
            if created and docker('ps','-a','--filter','name=^/'+name+'$','--format','{{.Names}}'):docker('rm','-f',name)
            cleanup=not docker('ps','-a','--filter','name=^/'+name+'$','--format','{{.Names}}')
            if cleanup:
                for path in (snap,ctx):
                    if path.resolve().parent==out and path.name in ('source-snapshot','image-context'):shutil.rmtree(path)
        except Exception:cleanup=False
        (out/'result.json').write_text(json.dumps({'success':success,'cleanup':cleanup,'snapshot_files':count,'phase':a.phase,'cached_qa_image':image,'error':error,'scope':'Actual isolated POSIX smoke; no host database, no real accounts'},indent=2),encoding='utf8')
    return 0 if success and cleanup else 1
if __name__=='__main__':raise SystemExit(main())
