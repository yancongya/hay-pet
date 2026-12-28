'''Exercise real MinIO authentication and V2 roundtrip in an isolated Linux container.'''
from pathlib import Path
import argparse, hashlib, json, os, re, subprocess as sp, sys, time, urllib.request, uuid
ROOT=Path(__file__).resolve().parents[2]
def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--binary',type=Path,required=True)
    parser.add_argument('--sha256',help='Verified upstream build artifact checksum')
    parser.add_argument('--manifest',type=Path,help='Verified local official build manifest')
    parser.add_argument('--image',required=True,help='Local Linux runtime image with /bin/sh')
    parser.add_argument('--python-runtime',type=Path)
    args=parser.parse_args()
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
    binary=args.binary.resolve()
    if args.python_runtime:sys.path.insert(0,str(args.python_runtime.resolve()))
    import botocore.session
    from botocore.config import Config
    if not binary.is_file():raise SystemExit('Verified MinIO binary missing')
    sha=hashlib.sha256(binary.read_bytes()).hexdigest()
    expected=args.sha256
    if args.manifest:
        record=json.loads(args.manifest.read_text(encoding='utf-8-sig'))
        if record.get('exit')!=0 or record.get('revision')!='0d7408fc9969caf07de6a8c3a84f9fbb10a6739e':raise SystemExit('MinIO manifest not verified')
        expected=record.get('sha256')
    if not expected or sha.lower()!=expected.lower():raise SystemExit('MinIO build artifact checksum mismatch')
    name='heypet-qa-minio-'+uuid.uuid4().hex[:12]; access='qa-minio'; secret='Qa-'+uuid.uuid4().hex+'!'
    created=False;checks={};error=None;success=False;cleanup=False
    def docker(*cmd):return sp.check_output(['docker',*cmd],stderr=sp.STDOUT,text=True).strip()
    def flutter(label,test,extra):
        env=os.environ.copy()
        env.update(HAYPET_R4_LIVE_S3=url,HAYPET_R4_S3_ACCESS_KEY=access,HAYPET_R4_S3_SECRET_KEY=secret,HAYPET_R4_LIVE_S3_STRICT='1')
        env.update(extra)
        cmd=['pwsh','-NoProfile','-File',str(ROOT/'scripts/run-flutter-test.ps1')] if os.name=='nt' else ['bash',str(ROOT/'scripts/run-flutter-test.sh')]
        log=out/(label+'.log')
        try:
            with log.open('wb') as f:
                sp.run(cmd+['--no-pub','--reporter','expanded',test],cwd=ROOT,env=env,stdout=f,stderr=sp.STDOUT,check=True,timeout=600)
        finally:
            if log.exists():log.write_bytes(log.read_bytes().replace(secret.encode(),b'[redacted]'))
        if 'All tests passed!' not in log.read_bytes().decode('utf8',errors='replace'):raise RuntimeError(label+' was not executed successfully')
        checks[label]=True
    try:
        docker('run','--pull','never','-d','--name',name,'-p','127.0.0.1::9000','--mount',f'type=bind,source={binary},target=/qa/minio,readonly',
               '-e','MINIO_ROOT_USER='+access,'-e','MINIO_ROOT_PASSWORD='+secret,'-e','MINIO_UPDATE=off','-e','MINIO_BROWSER=off',
               '--entrypoint','/bin/sh',args.image,'-c','cp /qa/minio /tmp/minio && chmod +x /tmp/minio && exec /tmp/minio server /data --address :9000')
        created=True
        port=int(docker('port',name,'9000/tcp').rsplit(':',1)[1]);url=f'http://127.0.0.1:{port}'
        deadline=time.monotonic()+90
        while time.monotonic()<deadline:
            try:
                with urllib.request.urlopen(url+'/minio/health/live',timeout=2) as r:
                    if r.status==200:break
            except OSError:pass
            time.sleep(1)
        else:raise RuntimeError('Owned MinIO did not become ready')
        client=botocore.session.get_session().create_client('s3',endpoint_url=url,region_name='us-east-1',
               aws_access_key_id=access,aws_secret_access_key=secret,config=Config(signature_version='s3v4',s3={'addressing_style':'path'}))
        client.create_bucket(Bucket='qa-bucket')
        flutter('real_minio_auth','test/cloud_backup_live_s3_test.dart',{})
        flutter('real_minio_v2_roundtrip','test/cloud_backup_live_roundtrip_test.dart',{'HAYPET_R4_E2E_BACKUP':'s3'})
        success=True
    except Exception as e:error=type(e).__name__ if isinstance(e,sp.CalledProcessError) else str(e).replace(secret,'[redacted]')
    finally:
        if created:
            try:
                lines=docker('logs',name)
                (out/'minio.log').write_text(lines.replace(secret,'[redacted]'),encoding='utf8')
            except sp.CalledProcessError:pass
            try:docker('rm','-f',name)
            except sp.CalledProcessError:pass
        try:cleanup=not docker('ps','-a','--filter','name=^/'+name+'$','--format','{{.Names}}')
        except sp.CalledProcessError:pass
        (out/'result.json').write_text(json.dumps({'success':success,'cleanup':cleanup,'checks':checks,'error':error,
              'binary_sha256':hashlib.sha256(binary.read_bytes()).hexdigest(),'scope':'isolated real MinIO S3 HTTP; no production credentials'},indent=2),encoding='utf8')
    return 0 if success and cleanup else 1
if __name__=='__main__':raise SystemExit(main())
