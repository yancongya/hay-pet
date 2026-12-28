'''Real Linux shell contracts using only a sanitized read-only source snapshot.'''
from pathlib import Path
import argparse, uuid, shutil, json, subprocess as sp
from cross_client import copy_source_snapshot

def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output',type=Path,required=True)
    p.add_argument('--image',required=True)
    a=p.parse_args()
    out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    snap=out/'source-snapshot';snap.mkdir()
    name='heypet-qa-scripts-'+uuid.uuid4().hex[:10];success=False;removed=False;error=None;count=0
    def docker(*cmd):return sp.check_output(['docker',*cmd],stderr=sp.STDOUT,text=True).strip()
    try:
        count=copy_source_snapshot(snap)
        cmd=['docker','run','--rm','--name',name,'--network','none','--mount',f'type=bind,source={snap},target=/repo,readonly','-w','/repo','-e','PYTHONUTF8=1','-e','PYTHONDONTWRITEBYTECODE=1','--entrypoint','python3',a.image,'-m','unittest','discover','-s','scripts/tests','-v']
        with (out/'test.log').open('wb') as f:sp.run(cmd,stdout=f,stderr=sp.STDOUT,check=True,timeout=900)
        success=True
    except Exception as e:error=type(e).__name__ if isinstance(e,sp.CalledProcessError) else str(e)
    finally:
        try:
            if docker('ps','-a','--filter','name=^/'+name+'$','--format','{{.Names}}'):docker('rm','-f',name)
            if not docker('ps','-a','--filter','name=^/'+name+'$','--format','{{.Names}}'):
                if snap.resolve().parent==out:shutil.rmtree(snap)
                removed=True
        except Exception:pass
        (out/'result.json').write_text(json.dumps({'success':success,'cleanup':removed,'snapshot_files':count,'error':error},indent=2),encoding='utf8')
    return 0 if success and removed else 1
if __name__=='__main__':raise SystemExit(main())
