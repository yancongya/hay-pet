import os, pathlib, time, subprocess as sp, xml.etree.ElementTree as ET, re, json, hashlib, shutil
from datetime import datetime
import argparse, socket, uuid
parser=argparse.ArgumentParser(description="Isolated Android signed APK UI regression; never uses an existing device")
parser.add_argument('--apk',type=pathlib.Path,required=True)
parser.add_argument('--output',type=pathlib.Path,required=True)
parser.add_argument('--sdk',type=pathlib.Path,default=pathlib.Path(os.environ.get('ANDROID_HOME') or os.environ.get('ANDROID_SDK_ROOT') or (pathlib.Path(os.environ.get('LOCALAPPDATA',str(pathlib.Path.home())))/'Android/sdk')))
parser.add_argument('--legacy-navigation',action='store_true',help='Only for replaying a historical candidate; skip new pet tools')
parser.add_argument('--avd-image',default='system-images;android-36.1;google_apis_playstore;x86_64')
args=parser.parse_args()
apk=args.apk.resolve()
candidate=apk.parent
m=json.loads((candidate/'android-direct-manifest.json').read_text('utf-8-sig'))
sha=hashlib.sha256(apk.read_bytes()).hexdigest()
if sha!=m['artifact_sha256']:raise SystemExit('Signed candidate hash mismatch')
sdk=args.sdk.resolve()
win=os.name=='nt'
adb=str(sdk/('platform-tools/adb.exe' if win else 'platform-tools/adb'))
env=os.environ.copy()
d=args.output.resolve(); d.mkdir(parents=True,exist_ok=False)
runtime=d/'avd-runtime'; runtime.mkdir()
env.update(ANDROID_AVD_HOME=str(runtime),ANDROID_HOME=str(sdk),ANDROID_SDK_ROOT=str(sdk))
if win and not env.get('JAVA_HOME'):
    java=pathlib.Path('C:/Program Files/Android/Android Studio/jbr')
    if java.is_dir():env['JAVA_HOME']=str(java)
tools=sorted((sdk/'build-tools').glob('*'),key=lambda p:tuple(int(x) for x in re.findall(r'\d+',p.name)),reverse=True)
signer=next((p/('apksigner.bat' if win else 'apksigner') for p in tools if (p/('apksigner.bat' if win else 'apksigner')).is_file()),None)
aapt=next((p/('aapt.exe' if win else 'aapt') for p in tools if (p/('aapt.exe' if win else 'aapt')).is_file()),None)
if not signer or not aapt:raise SystemExit('Android build tools needed for signature and package validation')
signing=sp.check_output([str(signer),'verify','--verbose','--print-certs',str(apk)],env=env,stderr=sp.STDOUT)
(d/'apk-signature.log').write_bytes(signing)
match=re.search(rb'Signer #1 certificate SHA-256 digest: ([0-9a-fA-F]+)',signing)
if not match or match.group(1).decode().lower()!=m['signer_sha256'].lower():raise SystemExit('Signer does not match candidate manifest')
identity=sp.check_output([str(aapt),'dump','badging',str(apk)],env=env,stderr=sp.STDOUT)
(d/'apk-identity.log').write_bytes(identity)
metadata=re.search(rb"package: name='([^']+)' versionCode='([^']+)' versionName='([^']+)'",identity)
if not metadata or metadata.groups()!=(m['package_id'].encode(),str(m['build_number']).encode(),m['version'].encode()) or m['package_id']!='io.github.yancongya.heypet':raise SystemExit('Unexpected application identity')
existing=sp.check_output([adb,'devices'],env=env).decode()
port=None
for n in range(5578,5680,2):
    if f'emulator-{n}' in existing:continue
    try:
        with socket.socket() as a,socket.socket() as b:
            a.bind(('127.0.0.1',n));b.bind(('127.0.0.1',n+1))
        port=n;break
    except OSError:continue
if port is None:raise SystemExit('No unused emulator port')
serial=f'emulator-{port}';avd='HeyPet_QA_'+uuid.uuid4().hex[:10]
def run(args,**kw):
    kw.setdefault("timeout",180)
    return sp.run(args,check=True,capture_output=True,env=env,**kw).stdout
def a(*args): return run([adb,'-s',serial,*args],timeout=300 if args and args[0]=='install' else 120)
def dump(name):
    dest='/sdcard/r4-ui.xml'
    last=None
    for attempt in range(8):
        try:
            a('shell','rm','-f',dest)
            a('shell','uiautomator','dump',dest)
            data=a('exec-out','cat',dest)
            (d/(name+'.xml')).write_bytes(data)
            tree=ET.fromstring(data)
            labels='\n'.join(v for n in tree.iter('node') for v in attrs(n))
            if "System UI isn't responding" in labels:
                (d/(name+'-system-ui-anr-'+str(attempt)+'.png')).write_bytes(a('exec-out','screencap','-p'))
                wait=find(tree,'Wait')
                if wait is None:raise RuntimeError('Android System UI ANR without Wait')
                tap(wait);time.sleep(4);continue
            return tree
        except (ET.ParseError,sp.CalledProcessError,sp.TimeoutExpired) as exc:
            last=exc
            time.sleep(4)
    raise RuntimeError('Actual emulator UI not available after retries: '+str(last))
def attrs(node):return [node.get('text',''),node.get('content-desc','')]
def find(tree,label):
    candidates=[n for n in tree.iter('node') if any(v==label or v.startswith(label+'\n') for v in attrs(n))]
    return candidates[-1] if candidates else None
def tap(node):
    if node is None:raise RuntimeError('UI node not found')
    vals=[int(x) for x in re.findall(r'\d+',node.get('bounds',''))]
    if len(vals)!=4:raise RuntimeError('Invalid bounds')
    a('shell','input','tap',str((vals[0]+vals[2])//2),str((vals[1]+vals[3])//2));time.sleep(1)
def locate(label,name,scroll=False):
    for i in range(10):
        t=dump(name+str(i));n=find(t,label)
        if any('Bluetooth keeps stopping' in v for node in t.iter('node') for v in attrs(node)):
            close=find(t,'Close app')
            if close is not None:tap(close);continue
        if n is not None:return n
        if scroll:
            # Swipe within the content, never the soft keyboard area.
            a('shell','input','swipe','500','1200','500','400','300')
        time.sleep(1)
    raise RuntimeError('Missing '+label)
def capture(name):(d/(name+'.png')).write_bytes(a('exec-out','screencap','-p'))
def verify(t,words):
    all_text='\n'.join(v for n in t.iter('node') for v in attrs(n))
    for text in words:
        if text not in all_text:raise RuntimeError('Missing UI evidence '+text)
def open_cloud(prefix):
    tap(locate('设置',prefix+'-home'));tap(locate('云服务',prefix+'-settings',True));time.sleep(2)
    return dump(prefix+'-cloud')
def field(index,value,prefix):
    t=dump(prefix); nodes=[n for n in t.iter('node') if n.get('class')=='android.widget.EditText']
    if len(nodes)<=index:raise RuntimeError('Missing editable field '+str(index))
    tap(nodes[index])
    a('shell','input','text',value);time.sleep(.25);a('shell','input','keyevent','KEYCODE_BACK');time.sleep(.35)
def verify_text(tree,text):
    if not any(text in v for n in tree.iter('node') for v in attrs(n)): raise RuntimeError('Missing UI evidence: '+text)
def input_url(url,name):
    t=dump(name+'-input')
    n=next((n for n in t.iter('node') if n.get('class')=='android.widget.EditText'),None)
    tap(n)
    a('shell','input','keyevent','KEYCODE_MOVE_END')
    # delete only the editable URL field contents
    a('shell','input','keyevent',*(['KEYCODE_DEL']*100))
    a('shell','input','text',url)
    a('shell','input','keyevent','KEYCODE_BACK')
    tap(locate('保存并使用',name+'-save'))
    deadline=time.time()+45
    attempt=0
    while time.time()<deadline:
        t=dump(name+'-saved-'+str(attempt));attempt+=1
        try:
            verify_text(t,url+'/api/v1')
            verify_text(t,'当前使用')
            capture(name+'-saved')
            return t
        except RuntimeError:
            time.sleep(2)
    raise RuntimeError('Saved endpoint was not rendered after 45s: '+url)
def create_pet(name,kind,prefix):
    # Android may drop rapid injected characters during emulator boot. Verify the
    # actual editable value before saving instead of assuming text injection worked.
    for attempt in range(3):
        tree=dump(prefix+'-name-'+str(attempt))
        node=next((n for n in tree.iter('node') if n.get('class')=='android.widget.EditText'),None)
        if node is None:raise RuntimeError('Pet name field missing')
        tap(node)
        a('shell','input','keyevent','KEYCODE_MOVE_END')
        a('shell','input','keyevent',*(['KEYCODE_DEL']*30))
        for char in name:
            a('shell','input','text',char);time.sleep(.25)
        time.sleep(1)
        tree=dump(prefix+'-name-entered-'+str(attempt))
        if any(n.get('class')=='android.widget.EditText' and n.get('text')==name for n in tree.iter('node')):
            a('shell','input','keyevent','KEYCODE_BACK');time.sleep(1);break
    else:raise RuntimeError('Pet name input not fully reflected in UI')

    if kind=='cat':
        tap(locate('类型',prefix+'-type',True))
        # Default catalog uses the exact translated type label.
        t=dump(prefix+'-type-options')
        node=next((find(t,x) for x in ['猫','猫咪'] if find(t,x) is not None),None)
        if node is None:raise RuntimeError('Cat type missing from actual picker')
        tap(node)
    tap(locate('保存',prefix+'-save',True))
    time.sleep(2)
    verify(dump(prefix+'-profile'),[name])
    locate('在首页显示',prefix+'-profile-tools',True)

def open_profile(name,prefix):
    for i in range(8):
        t=dump(prefix+str(i))
        node=next((n for n in t.iter('node')
            if any(name in v and '点击查看完整档案' in v for v in attrs(n))),None)
        if node is not None:
            tap(node);return
        time.sleep(1)
    raise RuntimeError('Pet profile card missing: '+name)

def about_candidate():
    tap(locate('设置','release-about-settings'))
    tap(locate('关于 HeyPet','release-about-entry',True))
    deadline=time.time()+30
    attempt=0
    while time.time()<deadline:
        t=dump('release-about-'+str(attempt));attempt+=1
        text='\n'.join(v for n in t.iter('node') for v in attrs(n))
        if f"{m['version']}+{m['build_number']}" in text and 'android-direct' in text and '整包更新' in text:
            if '未配置整包更新渠道' in text or '当前构建不支持签名热补丁' in text:
                raise RuntimeError('Signed updater configuration not available')
            capture('release-about-candidate')
            a('shell','input','keyevent','KEYCODE_BACK');time.sleep(1)
            a('shell','input','keyevent','KEYCODE_BACK');time.sleep(1)
            return
        time.sleep(1)
    raise RuntimeError('Real candidate About/version/update channels not rendered')

def pet_tools_journey():
    t=dump('pet-tools-empty-home')
    nav_labels=['首页','明细','新建记录','洞察','相册']
    verify(t,nav_labels)
    add=find(t,'新建记录')
    if add is None:raise RuntimeError('Record navigation missing')
    nums=list(map(int,re.findall(r'\d+',add.get('bounds',''))))
    if len(nums)!=4:raise RuntimeError('Record bounds absent')
    size=a('shell','wm','size').decode()
    width=int(re.findall(r'(\d+)x\d+',size)[-1])
    if abs((nums[0]+nums[2])/2-width/2)>4:raise RuntimeError('Record action not centred')
    if find(t,'网课') is not None:raise RuntimeError('Legacy lesson bottom tab remains')
    tap(locate('添加宠物','pet-tools-add-home'))
    tap(locate('添加宠物','pet-tools-add-profile'))
    create_pet('QAParrot','parrot','pet-tools-parrot')
    a('shell','input','keyevent','KEYCODE_BACK');time.sleep(2)
    t=dump('pet-tools-parrot-home');verify(t,['QAParrot','语音训练 / 网课'])
    capture('pet-tools-parrot-home')
    tap(locate('语音训练 / 网课','pet-tools-open-lesson'))
    t=dump('pet-tools-lesson');verify(t,['网课标签']);capture('pet-tools-lesson')
    a('shell','input','keyevent','KEYCODE_BACK');time.sleep(1)
    t=dump('pet-tools-return-home');verify(t,['QAParrot','语音训练 / 网课'])
    # Pet picker routes via real pet profile; leave a second synthetic cat in the
    # device's disposable offline account to exercise opt-in visibility.
    open_profile('QAParrot','pet-tools-open-profile')
    t=dump('pet-tools-profile-switcher')
    verify(t,['宠物档案'])
    tap(locate('添加','pet-tools-add-cat'))
    create_pet('QACat','cat','pet-tools-cat')
    # Creating a second pet preserves the current active pet. Select the exact
    # new chip (the semantic label combines avatar initial and name).
    for i in range(8):
        t=dump('pet-tools-select-cat'+str(i))
        chip=next((n for n in t.iter('node') if any(
            v.splitlines()==['Q','QACat'] for v in attrs(n))),None)
        if chip is not None:
            tap(chip)
            break
        time.sleep(1)
    else:raise RuntimeError('Created cat not found in pet selector')
    for i in range(8):
        t=dump('pet-tools-selected-cat'+str(i))
        if any(v.startswith('Q\nQACat\n') for n in t.iter('node') for v in attrs(n)):
            break
        time.sleep(1)
    else:raise RuntimeError('Cat profile was not activated')
    a('shell','input','keyevent','KEYCODE_BACK');time.sleep(2)
    t=dump('pet-tools-cat-home');verify(t,['QACat'])
    if find(t,'语音训练 / 网课') is not None:raise RuntimeError('Cat shortcut not hidden by default')
    capture('pet-tools-cat-hidden')
    open_profile('QACat','pet-tools-cat-profile')
    tap(locate('在首页显示','pet-tools-cat-enable',True))
    capture('pet-tools-cat-profile-enabled')
    a('shell','input','keyevent','KEYCODE_BACK');time.sleep(2)
    t=dump('pet-tools-cat-enabled-home');verify(t,['QACat','语音训练 / 网课'])
    capture('pet-tools-cat-enabled-home')

owned=False;success=False;cleanup=False;error=None
try:
    if serial in run([adb,'devices']).decode(): raise RuntimeError('Port occupied')
    p=sp.run([str(sdk/('cmdline-tools/latest/bin/avdmanager.bat' if win else 'cmdline-tools/latest/bin/avdmanager')),'create','avd','--name',avd,'--package',args.avd_image,'--device','medium_phone'],input=b'no\n',capture_output=True,env=env)
    (d/'avd-create.log').write_bytes(p.stdout+p.stderr);p.check_returncode()
    with open(d/'emu.stdout.log','wb') as o,open(d/'emu.stderr.log','wb') as e:
        proc=sp.Popen([str(sdk/('emulator/emulator.exe' if win else 'emulator')),'-avd',avd,'-port',str(port),'-no-window','-no-audio','-no-snapshot','-no-boot-anim','-cores','4','-memory','3072','-gpu','swiftshader_indirect'],stdout=o,stderr=e,env=env,creationflags=sp.CREATE_NO_WINDOW if win else 0)
    owned=True; deadline=time.time()+360
    while time.time()<deadline:
        try:
            if a('shell','getprop','sys.boot_completed').decode().strip()=='1':break
        except sp.CalledProcessError:pass
        time.sleep(3)
    else:raise RuntimeError('AVD boot timeout')
    (d/'booted.json').write_text(json.dumps({'abi':a('shell','getprop','ro.product.cpu.abi').decode().strip()}))
    try:a('shell','svc','bluetooth','disable')
    except sp.CalledProcessError:pass
    (d/'install.log').write_bytes(a('install',str(apk)))
    (d/'launch.log').write_bytes(a('shell','am','start','-W','-n','io.github.yancongya.heypet/.MainActivity'))
    time.sleep(12)
    if not args.legacy_navigation:
        # Release first-run must be offline-first; optional onboarding is not a login splash.
        t=dump('offline-first-launch')
        if find(t,'登录或注册') is not None:raise RuntimeError('Unconfigured login exposed')
        locate('配置自建服务端','offline-setup-guidance',True);capture('offline-first-guidance')
        tap(locate('配置自建服务端','offline-setup-entry'))
        t=dump('offline-server-setup');verify(t,['自建服务端','默认离线配置','保存并使用'])
        capture('offline-server-setup')
        a('shell','input','keyevent','KEYCODE_BACK');time.sleep(2)
        tap(locate('演示体验（样例数据）','demo-entry',True))
        t=dump('demo-dialog');verify(t,['演示体验','仅浏览样例数据'])
        tap(locate('进入体验','demo-enter'));time.sleep(2)
        t=dump('demo-mode');verify(t,['演示模式 · 样例数据','退出演示']);capture('demo-mode')
        tap(locate('退出演示','demo-exit'));time.sleep(2)
        t=dump('demo-exited');verify(t,['还没有添加宠物']);capture('demo-exited')
        # Reset only scroll position, not any app data.
        a('shell','input','swipe','500','400','500','1200','350');time.sleep(1)
        pet_tools_journey()
    about_candidate()
    t=open_cloud('first');verify(t,['云服务','当前模式','离线模式','备份同步','云端协同']);capture('01-offline-light');tap(locate('完整本机备份','offline-full-entry'));t=dump('offline-full-page');verify(t,['完整本机备份','导出完整备份','恢复完整备份']);capture('01b-offline-full-backup');a('shell','input','keyevent','KEYCODE_BACK');time.sleep(1)
    tap(locate('备份同步','browse-backup'));t=dump('backup-inactive');verify(t,['离线模式','启用备份同步','WebDAV','S3','备份同步不是实时协同'])
    if any('iCloud Drive' in v or 'Supabase' in v for n in t.iter('node') for v in attrs(n)):raise RuntimeError('Retired or unsupported source appears on Android')
    capture('02-backup-browse')
    tap(locate('启用备份同步','activate-backup'));t=dump('backup-active');verify(t,['备份同步','使用中','WebDAV']);capture('03-backup-active')
    tap(locate('WebDAV','webdav-dialog'));t=dump('webdav-form');verify(t,['配置 WebDAV','/HayPet']);assert len([n for n in t.iter('node') if n.get('class')=='android.widget.EditText'])>=4;capture('04-webdav-config-empty')
    # Fictional domain, never press connection or upload. Verify actual encrypted config persistence.
    field(0,'https://nas.example.test/dav','url');field(1,'qa-user','username');field(2,'synthetic-qa-only','password')
    tap(locate('保存','save-webdav'));time.sleep(2);t=dump('saved-backup');verify(t,['WebDAV','已配置'])
    capture('05-webdav-saved')
    # Other provider dialogs show actual available fields.
    tap(locate('S3','s3-dialog'));t=dump('s3-config');verify(t,['配置 S3']);assert len([n for n in t.iter('node') if n.get('class')=='android.widget.EditText'])>=6;capture('06-s3-config');tap(locate('取消','s3-cancel'))
    tap(locate('云端协同','cloud-browse'));t=dump('cloud-browsing');verify(t,['云端协同','备份同步','启用云端协同','自建服务端']);capture('08-cloud-browse')
    tap(locate('启用云端协同','cloud-enable'));t=dump('cloud-active');verify(t,['云端协同','自建服务端','配置服务端后登录']);capture('09-cloud-active')
    tap(locate('自建服务端','server-entry'));t=dump('endpoint');verify(t,['默认离线配置','保存并使用']);assert any(n.get('class')=='android.widget.EditText' for n in t.iter('node'));capture('10-server-offline-default')
    a('shell','input','keyevent','KEYCODE_BACK');time.sleep(1);a('shell','cmd','uimode','night','yes');time.sleep(3);capture('11-cloud-dark')
    tap(locate('离线模式','offline-browse'));tap(locate('启用离线模式','offline-activate'));t=dump('offline-restored');verify(t,['当前模式','离线模式','使用中']);capture('12-offline-dark')
    # Restart and confirm prior backup service configuration remains accessible while offline.
    a('shell','am','force-stop','io.github.yancongya.heypet');a('shell','am','start','-W','-n','io.github.yancongya.heypet/.MainActivity');time.sleep(5)
    t=open_cloud('restart');verify(t,['当前模式','离线模式'])
    tap(locate('备份同步','backup-restart'));t=dump('backup-restart-config');verify(t,['WebDAV','nas.example.test']);capture('13-config-after-restart-dark')
    tap(locate('云端协同','r1-cloud-browse'));tap(locate('启用云端协同','r1-cloud-enable'));tap(locate('自建服务端','r1-endpoint'));
    urlA='https://pet-a.example.test'
    urlB='https://pet-b.example.test'
    input_url(urlA,'03-server-a')
    t=input_url(urlB,'04-server-b')
    verify_text(t,urlA+'/api/v1')
    n=find(t,urlA+'/api/v1')
    tap(n)
    t=dump('05-switch-a')
    verify_text(t,urlA+'/api/v1')
    verify_text(t,urlB+'/api/v1')
    active=find(t,urlA+'/api/v1')
    if active is None or not any('当前使用' in v for v in attrs(active)):
        # Flutter semantics often combines title and subtitle via content-desc.
        nodes=[v for n in t.iter('node') for v in attrs(n)]
        if not any(urlA+'/api/v1' in v and '当前使用' in v for v in nodes): raise RuntimeError('A not marked active')
    capture('05-switch-a')
    a('shell','am','force-stop','io.github.yancongya.heypet')
    a('shell','am','start','-W','-n','io.github.yancongya.heypet/.MainActivity')
    time.sleep(5)
    t=open_cloud('r1-restart');tap(locate('自建服务端','r1-restart-endpoint'));t=dump('r1-restart-endpoint-page')
    nodes=[v for n in t.iter('node') for v in attrs(n)]
    verify_text(t,urlB+'/api/v1')
    if not any(urlA+'/api/v1' in v and '当前使用' in v for v in nodes): raise RuntimeError('A not persisted as active')
    capture('06-restart-persistence')
    runtime_log=a('logcat','-d','-t','1500','-s','AndroidRuntime:E');(d/'AndroidRuntime.log').write_bytes(runtime_log)
    if re.search(rb'FATAL EXCEPTION[^\n]*\n[^\n]*Process: io\.github\.yancongya\.heypet(?:,|:)',runtime_log):raise RuntimeError('HeyPet Android Runtime crash')
    success=True
except Exception as ex:
    error=str(ex);print(error,flush=True)
    try:capture('failure')
    except:pass
finally:
    if owned:
        try:
            name=a('emu','avd','name').decode().splitlines()[0].strip()
            if name==avd:
                a('emu','kill')
                for _ in range(30):
                    if serial not in run([adb,'devices']).decode():break
                    time.sleep(2)
                else:raise RuntimeError('emulator still active')
                if runtime.resolve()==d.resolve()/'avd-runtime' and (runtime/(avd+'.ini')).exists():
                    shutil.rmtree(runtime);cleanup=True
        except Exception as ex:print('cleanup:',ex,flush=True)
    immutable=bool(candidate and sha and apk.exists() and hashlib.sha256(apk.read_bytes()).hexdigest()==sha)
    (d/'result.json').write_text(json.dumps({'success':success,'cleanup':cleanup,'apkHashVerified':immutable,'error':error,'candidate':str(apk),'artifact_sha256':sha,'scope':'Actual signed Android x86 emulator, synthetic configuration only, no network upload','at':datetime.now().astimezone().isoformat()},ensure_ascii=False,indent=2),encoding='utf8')
raise SystemExit(0 if success and cleanup and immutable else 1)
