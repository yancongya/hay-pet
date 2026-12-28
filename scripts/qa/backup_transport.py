"""Run real local DAV/S3 fixture round-trips plus independent SigV4 vectors."""
from pathlib import Path
import argparse, os, subprocess as sp, sys, socket, time, shutil, json
ROOT=Path(__file__).resolve().parents[2]
def main():
    p=argparse.ArgumentParser(description=__doc__)
    p.add_argument('--output',type=Path,required=True)
    p.add_argument('--python-runtime',type=Path,help='Optional directory containing wsgidav, cheroot, botocore')
    p.add_argument('--s3-module',type=Path,required=True)
    a=p.parse_args();out=a.output.resolve();out.mkdir(parents=True,exist_ok=False)
    env=os.environ.copy()
    if a.python_runtime:env['PYTHONPATH']=str(a.python_runtime.resolve())
    for key in ('HAYPET_R4_E2E_BACKUP','HAYPET_R4_LIVE_S3','HAYPET_R4_LIVE_DAV','HAYPET_R4_SIGV4_VECTOR'):env.pop(key,None)
    procs=[];logs=[];checks={};error=None;success=False
    def launch(name,cmd,port):
        with socket.socket() as sock:sock.bind(('127.0.0.1',port))
        log=(out/(name+'.log')).open('wb');logs.append(log)
        proc=sp.Popen(cmd,cwd=ROOT,env=env,stdout=log,stderr=sp.STDOUT);procs.append(proc)
        for n in range(60):
            if proc.poll() is not None:raise RuntimeError(name+' exited')
            try:
                with socket.create_connection(('127.0.0.1',port),timeout=1):return
            except OSError:time.sleep(.5)
        raise RuntimeError(name+' not ready')
    def flutter(name,file,extra):
        e=env.copy();e.update(extra)
        if os.name=='nt':cmd=['pwsh','-NoProfile','-File',str(ROOT/'scripts/run-flutter-test.ps1')]
        else:cmd=['bash',str(ROOT/'scripts/run-flutter-test.sh')]
        with (out/(name+'.log')).open('wb') as f:
            r=sp.run(cmd+['--no-pub','--reporter','expanded',file],cwd=ROOT,env=e,stdout=f,stderr=sp.STDOUT,timeout=300)
        text=(out/(name+'.log')).read_bytes().decode('utf-8',errors='replace')
        if r.returncode or 'All tests passed!' not in text:raise RuntimeError(name+' failed; see log')
        checks[name]=True
    try:
        for port in (18105,18106):
            with socket.socket() as s:s.bind(('127.0.0.1',port))
        launch('dav-server',[sys.executable,str(ROOT/'scripts/qa/dav_fixture.py'),str(out/'dav-data')],18105)
        launch('s3-server',[shutil.which('node') or 'node',str(ROOT/'scripts/qa/s3_fixture.cjs'),str(a.s3_module.resolve()),str(out/'s3-data')],18106)
        for mode in ('dav','s3'):flutter('roundtrip-'+mode,'test/cloud_backup_live_roundtrip_test.dart',{'HAYPET_R4_E2E_BACKUP':mode})
        vector=out/'sigv4-vectors.json'
        flutter('sigv4-capture','test/cloud_backup_sigv4_vector_test.dart',{'HAYPET_R4_SIGV4_VECTOR':str(vector)})
        with (out/'sigv4-verify.log').open('wb') as f:sp.run([sys.executable,str(ROOT/'scripts/qa/sigv4_verify.py'),str(vector)],env=env,stdout=f,stderr=sp.STDOUT,check=True,timeout=60)
        checks['independent_sigv4']=True;success=True
    except Exception as e:error=str(e)
    finally:
        for proc in procs:
            if proc.poll() is None:
                proc.terminate()
                try:proc.wait(15)
                except sp.TimeoutExpired:proc.kill();proc.wait()
        for log in logs:log.close()
        cleanup=all(proc.poll() is not None for proc in procs)
        if cleanup:
            for n in ('dav-data','s3-data'):
                path=out/n
                if path.is_dir() and path.resolve().parent==out:shutil.rmtree(path)
        (out/'result.json').write_text(json.dumps({'success':success,'cleanup':cleanup,'checks':checks,'error':error,'scope':'Real local DAV/S3rver HTTP transport; independent AWS SDK SigV4, not AWS live credential verification'},indent=2),encoding='utf8')
    return 0 if success and cleanup else 1
if __name__=='__main__':raise SystemExit(main())
