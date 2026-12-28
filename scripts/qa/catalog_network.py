'''Actual isolated catalog/account and Flutter HTTP contract, in owned Docker B.'''
import json
import os
from pathlib import Path
import subprocess
import urllib.request as http
import uuid

ROOT=Path(__file__).resolve().parents[2]

def validate_catalog(url,admin,output,request):
    base=url+'/api/v1'
    def api(method,path,token=None,body=None,expected=200):
        code,raw=request(base+path,body,token,method=method)
        if code!=expected:raise RuntimeError(f'Catalog QA {method} {path}: expected {expected}, got {code}')
        return json.loads(raw) if raw else {}
    def register():
        user='qa-'+uuid.uuid4().hex
        result=api('POST','/auth/register',body={'username':user,'email':user+'@example.test','password':'Qa-'+uuid.uuid4().hex+'!'},expected=200)
        return result['access_token']
    user=register();other=register()
    cfg=api('GET','/pet-config')
    initial={k:len(cfg[k]) for k in ('types','breeds','colors','avatar_presets')}
    assert cfg['catalog_revision']==2 and initial['types']>0 and initial['breeds']>0
    old=cfg['version']
    cfg['types'].append({'id':'tester','label':'测试宠物','icon':'PawPrint','enabled':True})
    cfg['breeds'].append({'id':'tester_breed','type':'tester','label':'配置联调品种','enabled':True,'colors':['green']})
    cfg['avatar_presets'].append({'id':'tester-avatar','name':'联调头像','asset':'/defaults/bird-avatar-green.svg'})
    update={'config':cfg,'expected_version':old}
    updated=api('PUT','/pet-config',admin,update);assert updated['version']==old+1
    api('PUT','/pet-config',admin,update,expected=409)
    boundary='qa-'+uuid.uuid4().hex
    name='隔离私有头像'
    form=(f'--{boundary}\r\nContent-Disposition: form-data; name="name"\r\n\r\n{name}\r\n'
          f'--{boundary}\r\nContent-Disposition: form-data; name="file"; filename="cat-avatar.jpg"\r\nContent-Type: image/jpeg\r\n\r\n').encode()
    form+=(ROOT/'frontend/public/defaults/cat-avatar.jpg').read_bytes()+f'\r\n--{boundary}--\r\n'.encode()
    req=http.Request(base+'/pet-config/me/avatars',data=form,headers={'Content-Type':f'multipart/form-data; boundary={boundary}','Authorization':'Bearer '+user})
    with http.urlopen(req,timeout=15) as r:
        if r.status not in (200,201):raise RuntimeError('Private avatar QA upload failed')
    my=api('GET','/pet-config/effective',user);other_cfg=api('GET','/pet-config/effective',other)
    assert my['version']==other_cfg['version']==updated['version']
    assert my['account_override_version']==1 and other_cfg['account_override_version']==0
    assert any(a['name']==name for a in my['avatar_presets']) and not any(a['name']==name for a in other_cfg['avatar_presets'])
    caps=api('GET','/capabilities')
    assert caps['server_build_version']=='2.0.0-qa.1' and caps['api_majors']==[1], 'Synthetic Docker build metadata missing'
    private=my['account_avatar_presets'][0];pid=private['id'];path=f'/pet-config/me/avatars/{pid}'
    api('PATCH',path,other,{'expected_version':1,'enabled':False},expected=404)
    changed=api('PATCH',path,user,{'expected_version':1,'sort':5});assert changed['account_override_version']==2
    retired=api('PATCH',path,user,{'expected_version':2,'enabled':False});assert retired['account_override_version']==3
    assert not any(a['id']==pid for a in retired['avatar_presets'])
    assert retired['account_avatar_presets'][0]['asset']==private['asset']
    api('PATCH',path,user,{'expected_version':2,'enabled':True},expected=409)
    restored=api('PATCH',path,user,{'expected_version':3,'enabled':True});assert restored['account_override_version']==4
    assert any(a['id']==pid for a in restored['avatar_presets'])
    env=os.environ.copy()
    env.update(HAYPET_PET_CONFIG_API_BASE=base,HAYPET_PET_CONFIG_TOKEN=user,HAYPET_PET_CONFIG_VERSION=str(updated['version']),HAYPET_PET_CONFIG_CATALOG_REVISION=str(cfg['catalog_revision']),HAYPET_PET_CONFIG_ACCOUNT_OVERRIDE_VERSION='4',HAYPET_EXPECT_SERVER_BUILD=caps['server_build_version'])
    cmd=['pwsh','-NoProfile','-File',str(ROOT/'scripts/run-flutter-test.ps1')] if os.name=='nt' else ['bash',str(ROOT/'scripts/run-flutter-test.sh')]
    log=output/'catalog-dart-http.log'
    try:
        with log.open('wb') as f:
            subprocess.run(cmd+['--no-pub','--reporter','expanded','test/pet_config_real_account_smoke_test.dart'],cwd=ROOT,env=env,stdout=f,stderr=subprocess.STDOUT,check=True,timeout=600)
    finally:
        if log.exists():
            b=log.read_bytes()
            for value in (user,other,admin):b=b.replace(value.encode(),b'[redacted]')
            log.write_bytes(b)
    content=log.read_bytes().decode('utf8',errors='replace')
    if 'All tests passed!' not in content or 'All tests skipped' in content:raise RuntimeError('Catalog real HTTP Dart test not verified')
    result={'real_http':True,'private_isolation':True,'stale_write_rejected':True,'retire_restore':True,'dart_http':True,'catalog_revision':cfg['catalog_revision'],'initial_catalog_counts':initial}
    (output/'catalog-dart-http-result.json').write_text(json.dumps(result,indent=2),encoding='utf8')
    return result
