"""Build and test two independent local Docker instances; no real data or accounts."""
import argparse
import hashlib
import json
import os
from pathlib import Path
import shutil
import socket
import subprocess as sp
import time
import urllib.request as http
import urllib.error
import uuid

ROOT=Path(__file__).resolve().parents[2]
def request(url,body=None,token=None,method=None):
    headers={'Content-Type':'application/json'}
    if token:headers['Authorization']='Bearer '+token
    req=http.Request(url,data=json.dumps(body).encode() if body is not None else None,headers=headers,method=method)
    try:
        with http.urlopen(req,timeout=5) as r:return r.status,r.read()
    except urllib.error.HTTPError as e:return e.code,e.read()

def main():
    parser=argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--output',type=Path,required=True)
    parser.add_argument('--playwright-module',type=Path)
    parser.add_argument('--chrome',type=Path)
    modes=parser.add_mutually_exclusive_group()
    modes.add_argument('--skip-catalog',action='store_true',help='Focused browser-only replay; not full integration gate')
    modes.add_argument('--catalog-only',action='store_true',help='Focused real catalog HTTP/Dart replay; not full integration gate')
    args=parser.parse_args()
    out=args.output.resolve();out.mkdir(parents=True,exist_ok=False)
    tag='heypet-qa-'+uuid.uuid4().hex[:12]
    image=tag+':local'; names=[]; data=[]; checks=[]; error=None; success=False; cleanup=False
    def docker(*args,log=None):
        if log:
            with (out/log).open('wb') as f:sp.run(['docker',*args],cwd=ROOT,stdout=f,stderr=sp.STDOUT,check=True)
            return ''
        return sp.check_output(['docker',*args],cwd=ROOT,stderr=sp.STDOUT,text=True).strip()
    try:
        docker('build','-t',image,'.',log='docker-build.log')
        email='qa-'+uuid.uuid4().hex[:10]+'@example.test'; pw='Qa-'+uuid.uuid4().hex+'!'
        urls=[];tokens=[]
        for i in range(2):
            name=tag+'-'+str(i); path=out/('data-'+str(i));path.mkdir();data.append(path)
            docker('run','-d','--name',name,'-p','127.0.0.1::8080','--mount',f'type=bind,source={path},target=/data','-e','BOOTSTRAP_ADMIN_EMAIL='+email,'-e','BOOTSTRAP_ADMIN_PASSWORD='+pw,'-e','REGISTRATION_ENABLED=true','-e','APP_VERSION=2.0.0-qa.1',image)
            names.append(name)
            binding=docker('port',name,'8080/tcp')
            port=int(binding.rsplit(':',1)[1])
            url=f'http://127.0.0.1:{port}';urls.append(url)
            deadline=time.monotonic()+120
            while time.monotonic()<deadline:
                try:
                    if request(url+'/healthz')[0]==200 and request(url+'/')[0]==200:break
                except OSError:pass
                time.sleep(2)
            else:raise RuntimeError('Docker readiness failed')
            code,body=request(url+'/api/v1/auth/login',{'username':email,'password':pw})
            if code!=200:raise RuntimeError('QA login unsuccessful')
            token=json.loads(body)['access_token'];tokens.append(token)
            code,body=request(url+'/api/v1/admin/backup/remotes',token=token)
            if code!=200 or json.loads(body)!=[]:raise RuntimeError('Unexpected remote configuration')
            code,_=request(url+'/api/v1/admin/backup/remotes',{'name':'legacy-test','provider':'supabase','config':{'url':'https://example.test','bucket':'legacy','service_key':'synthetic'},'is_enabled':True},token)
            if code!=422:raise RuntimeError('Retired provider accepted')
            checks.append({'web200':True,'retired422':True})
        if hashlib.sha256((data[0]/'.jwt_secret').read_bytes()).digest()==hashlib.sha256((data[1]/'.jwt_secret').read_bytes()).digest():raise RuntimeError('JWT isolation failed')
        if not args.catalog_only:
            env=os.environ.copy();env.update(HEYPET_R4_WEB_A=urls[0],HEYPET_R4_WEB_ADMIN=email,HEYPET_R4_WEB_PASSWORD=pw,HEYPET_QA_OUTPUT=str(out/'screenshots'))
            if args.playwright_module:env['HEYPET_QA_PLAYWRIGHT']=str(args.playwright_module.resolve())
            if args.chrome:env['HEYPET_QA_CHROME']=str(args.chrome.resolve())
            elif os.name=='nt' and Path('C:/Program Files/Google/Chrome/Application/chrome.exe').is_file():env['HEYPET_QA_CHROME']='C:/Program Files/Google/Chrome/Application/chrome.exe'
            node=shutil.which('node')
            if not node:raise RuntimeError('Node missing')
            # Prefer the executable behind a Windows command shim (subprocess invokes .cmd via shell).
            with (out/'browser.log').open('wb') as f:sp.run([node,str(ROOT/'scripts/qa/web-backup-ui.mjs')],cwd=ROOT,env=env,stdout=f,stderr=sp.STDOUT,check=True)
            # Seed one private avatar using the same isolated actual account; UI
            # performs rename/retire/restore/sort; API read-back is separate evidence.
            boundary="qa-"+uuid.uuid4().hex
            title="私有头像测试"
            form=(f'--{boundary}\r\nContent-Disposition: form-data; name="name"\r\n\r\n{title}\r\n'
                  f'--{boundary}\r\nContent-Disposition: form-data; name="file"; filename="cat-avatar.jpg"\r\nContent-Type: image/jpeg\r\n\r\n').encode()
            form+=(ROOT/'frontend/public/defaults/cat-avatar.jpg').read_bytes()+f'\r\n--{boundary}--\r\n'.encode()
            req=http.Request(urls[0]+'/api/v1/pet-config/me/avatars',data=form,headers={'Content-Type':f'multipart/form-data; boundary={boundary}','Authorization':'Bearer '+tokens[0]})
            with http.urlopen(req,timeout=15) as r:
                if r.status not in (200,201):raise RuntimeError('Avatar seed failed')
            with (out/'avatar-browser.log').open('wb') as f:sp.run([node,str(ROOT/'scripts/qa/web-avatar-ui.mjs')],cwd=ROOT,env=env,stdout=f,stderr=sp.STDOUT,check=True)
            code,body=request(urls[0]+'/api/v1/pet-config/effective',token=tokens[0])
            final=json.loads(body)
            if code!=200 or final['account_override_version']!=5:raise RuntimeError('Avatar version failed')
            avatar=final['account_avatar_presets'][0]
            if avatar['name']!="已重命名头像" or avatar['sort']!=5 or not avatar['enabled']:raise RuntimeError('Avatar state failed')
            checks.append({'private_avatar_ui_and_api':True})
            for name,kind in [('QA Parrot','parrot'),('QA Cat','cat')]:
                code,_=request(urls[0]+'/api/v1/pets',{'name':name,'type':kind,'species':''},tokens[0])
                if code not in (200,201):raise RuntimeError('Pet tool QA fixture creation failed')
            with (out/'pet-tools-browser.log').open('wb') as f:sp.run([node,str(ROOT/'scripts/qa/web-pet-tools-ui.mjs')],cwd=ROOT,env=env,stdout=f,stderr=sp.STDOUT,check=True)
            checks.append({'pet_tools_navigation':True})
        if not args.skip_catalog:
            from catalog_network import validate_catalog
            checks.append(validate_catalog(urls[1],tokens[1],out,request))
        success=True
    except Exception as exc:
        # Do not print credentials contained in a docker command exception.
        error=type(exc).__name__ if isinstance(exc,sp.CalledProcessError) else str(exc)
    finally:
        for name in names:
            try:docker('rm','-f',name)
            except sp.CalledProcessError:pass
        try:
            remaining=[n for n in names if docker('ps','-a','--filter','name=^/'+n+'$','--format','{{.Names}}')]
            cleanup=not remaining
            if cleanup:
                for path in data:
                    if path.resolve().parent==out and path.name in ('data-0','data-1'):shutil.rmtree(path)
                docker('image','rm',image)
        except Exception:cleanup=False
        (out/'result.json').write_text(json.dumps({'success':success,'cleanup':cleanup,'checks':checks,'error':error,'scope':('catalog-only' if args.catalog_only else 'browser-only' if args.skip_catalog else 'full-integration')},indent=2),encoding='utf8')
    return 0 if success and cleanup else 1

if __name__=='__main__':raise SystemExit(main())
