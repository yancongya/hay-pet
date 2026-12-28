'''Build pinned public MinIO upstream source for local Linux QA only.'''
from pathlib import Path
import argparse, hashlib, json, os, shutil, subprocess as sp, uuid
ROOT=Path(__file__).resolve().parents[2]
RUNTIME=(ROOT/'output/qa-runtime').resolve()
TAG='RELEASE.2025-04-22T22-12-26Z'
TAG_OBJECT='f19c534b9f457773dcd043d977433e1a71525c3b'
COMMIT='0d7408fc9969caf07de6a8c3a84f9fbb10a6739e'
ORIGIN='https://github.com/minio/minio.git'
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output',type=Path,required=True)
    a=p.parse_args();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    if RUNTIME.parent!=ROOT/'output':raise RuntimeError('Invalid runtime path')
    RUNTIME.mkdir(parents=True,exist_ok=True)
    binary=RUNTIME/'minio-linux-amd64';manifest=RUNTIME/'minio-build-manifest.json'
    if binary.is_file() and manifest.is_file():
        val=json.loads(manifest.read_text(encoding='utf-8-sig'))
        if val.get('revision')==COMMIT and val.get('exit')==0 and hashlib.sha256(binary.read_bytes()).hexdigest().lower()==val.get('sha256','').lower():
            (out/'result.json').write_text(json.dumps({'success':True,'reused':True,'revision':COMMIT,'sha256':val['sha256']},indent=2),encoding='utf8')
            return 0
        raise RuntimeError('Existing MinIO binary or manifest mismatch; refuse silent overwrite')
    work=RUNTIME/('minio-build-'+uuid.uuid4().hex);work.mkdir()
    src=work/'src';tmp_binary=work/'minio';success=False;error=None
    try:
        with (out/'clone.log').open('wb') as f:sp.run(['git','clone','--depth','1','--branch',TAG,ORIGIN,str(src)],stdout=f,stderr=sp.STDOUT,check=True,timeout=600)
        actual=sp.check_output(['git','-C',str(src),'rev-parse','HEAD'],text=True).strip()
        tag=sp.check_output(['git','-C',str(src),'rev-parse','refs/tags/'+TAG],text=True).strip()
        if actual!=COMMIT or tag!=TAG_OBJECT:raise RuntimeError('Official annotated tag did not match pinned revision')
        env=os.environ.copy();env.update(GOOS='linux',GOARCH='amd64',CGO_ENABLED='0',GOMODCACHE=str(work/'gomod'),GOCACHE=str(work/'gocache'))
        with (out/'build.log').open('wb') as f:sp.run(['go','build','-trimpath','-p','3','-o',str(tmp_binary),'.'],cwd=src,env=env,stdout=f,stderr=sp.STDOUT,check=True,timeout=2400)
        if not tmp_binary.is_file():raise RuntimeError('Build artifact missing')
        digest=hashlib.sha256(tmp_binary.read_bytes()).hexdigest()
        if binary.exists() or manifest.exists():raise RuntimeError('Concurrent artifact appeared; refuse overwrite')
        shutil.copy2(tmp_binary,binary)
        if (src/'LICENSE').is_file():shutil.copy2(src/'LICENSE',RUNTIME/'minio-LICENSE.txt')
        metadata={'exit':0,'revision':COMMIT,'tag_object':TAG_OBJECT,'upstream':ORIGIN,'sha256':digest,'artifact':str(binary),'scope':'local QA only; never distributed'}
        manifest.write_text(json.dumps(metadata,indent=2),encoding='utf8');success=True
    except Exception as e:error=type(e).__name__ if isinstance(e,sp.CalledProcessError) else str(e)
    finally:
        if work.resolve().parent==RUNTIME and work.name.startswith('minio-build-'):shutil.rmtree(work)
        (out/'result.json').write_text(json.dumps({'success':success,'error':error,'revision':COMMIT,'workspace_removed':not work.exists()},indent=2),encoding='utf8')
    return 0 if success else 1
if __name__=='__main__':raise SystemExit(main())
