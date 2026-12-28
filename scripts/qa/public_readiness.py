import collections, json, pathlib, re, subprocess, time
import argparse
parser=argparse.ArgumentParser(description="Read-only redacted public release readiness scan")
parser.add_argument("--output",type=pathlib.Path,required=True)
args=parser.parse_args()
ROOT=pathlib.Path(__file__).resolve().parents[2]
OUT=args.output.resolve()
if OUT.exists():raise SystemExit("Refusing to overwrite audit report")
def git(*a): return subprocess.check_output(['git','-C',str(ROOT),'-c','core.quotepath=false',*a])
# Scan unique reachable blobs, not just HEAD. Report path/category, never a matched value.
patterns={
 'github_token':rb'(?:gh[pousr]_[A-Za-z0-9]{30,}|github_pat_[A-Za-z0-9_]{50,})',
 'private_key_block':rb'-----BEGIN (?:RSA |EC |DSA |OPENSSH |ENCRYPTED )?PRIVATE KEY-----',
 'aws_access_key':rb'\b(?:AKIA|ASIA)[0-9A-Z]{16}\b',
 'openai_or_provider_key':rb'\b(?:sk-(?:proj-|ant-api\d{2}-)?[A-Za-z0-9_-]{30,}|AIza[0-9A-Za-z_-]{35}|xox[baprs]-[A-Za-z0-9-]{15,})\b',
 'jwt_literal':rb'\beyJ[A-Za-z0-9_-]{12,}\.[A-Za-z0-9_-]{12,}\.[A-Za-z0-9_-]{15,}\b',
 'credential_url':rb'(?i)\b(?:https?|postgres(?:ql)?|mysql|redis)://[^/\s:@]{2,80}:[^/\s@]{3,120}@[^\s/]+',
}
patterns={k:re.compile(v) for k,v in patterns.items()}
assign=re.compile(rb'(?im)^\s*(?:export\s+)?([A-Z][A-Z0-9_]*(?:SECRET|PASSWORD|TOKEN|API_KEY|PRIVATE_KEY|ACCESS_KEY)[A-Z0-9_]*)\s*=\s*([^\r\n#]+)')
placeholder=re.compile(rb'(?i)(change[-_ ]?me|your[-_]|replace[-_]|example|placeholder|\$\{|dummy|dev[-_]|development|test[-_]|insecure|default|^secret$|^test$|^password$|^none$)')
pathrisk=re.compile(r'(?i)(^|/)(\.env(?:\.|$)|[^/]*\.(?:pem|p12|jks|keystore|sqlite(?:3)?|db|dump|bak|dpapi)$|[^/]*(?:credential|secret|token)[^/]*\.(?:json|txt|env|ya?ml)$)')
from check_runtime_paths import unsafe_path
known_runtime_history=[]
for filename in ("server/data/.initial_admin_password","server/data/.jwt_secret","hay-pet-front/scripts/direct-fix.js","hay-pet-front/scripts/presigned-url-fix.js"):
    if git("log","--all","--format=%H","--",filename).strip():known_runtime_history.append(filename)
hits=collections.defaultdict(set); env_status=collections.defaultdict(set); path_hits=collections.defaultdict(set); skipped=[]
def scan(path,data,scope):
    if pathrisk.search(path): path_hits[scope].add(path)
    if b'\x00' in data[:4096]: return False
    for kind,pat in patterns.items():
        if pat.search(data): hits[(scope,kind)].add(path)
    if re.search(r'(^|/)\.env(?:\.|$)',path,re.I):
        for m in assign.finditer(data):
            key=m[1].decode('ascii','replace'); value=m[2].strip().strip(b'\'"')
            case='empty' if not value else 'placeholder-like' if placeholder.search(value) else 'review-required'
            env_status[(scope,path,key)].add(case)
    return True
objects={}
for line in git('rev-list','--objects','--all').splitlines():
    sha,sep,path=line.partition(b' ')
    if sep: objects[sha.decode('ascii')]=path.decode('utf-8','replace')
p=subprocess.run(['git','cat-file','--batch-check=%(objectname) %(objecttype) %(objectsize)'],input=('\n'.join(objects)+'\n').encode(),stdout=subprocess.PIPE,check=True)
blobs=[]
for line in p.stdout.splitlines():
    sha,typ,size=line.split(b' ')
    if typ==b'blob': blobs.append((sha.decode(),int(size),objects[sha.decode()]))
proc=subprocess.Popen(['git','cat-file','--batch'],stdin=subprocess.PIPE,stdout=subprocess.PIPE)
n=0; text=0
try:
    for sha,size,path in blobs:
        if pathrisk.search(path): path_hits['history'].add(path)
        if unsafe_path(path) or path in known_runtime_history:
            path_hits["history"].add(path);continue
        if size>4*1024*1024:
            skipped.append({'path':path,'bytes':size,'scope':'history'});continue
        proc.stdin.write((sha+'\n').encode());proc.stdin.flush()
        header=proc.stdout.readline().split()
        if len(header)!=3 or int(header[2])!=size: raise RuntimeError('unexpected git blob response')
        data=proc.stdout.read(size);proc.stdout.read(1)
        n+=1;text+=bool(scan(path,data,'history'))
finally:
    proc.stdin.close();proc.stdout.close();proc.wait()
paths=set(git('ls-files','-z','--cached','--others','--exclude-standard').decode('utf-8','replace').split('\0'))-{''}
cur_n=cur_text=0
for path in sorted(paths):
    f=ROOT/path
    if not f.is_file() or f.is_symlink() or not f.resolve().is_relative_to(ROOT): continue
    if pathrisk.search(path): path_hits['worktree'].add(path)
    if unsafe_path(path):
        path_hits["worktree"].add(path);continue
    size=f.stat().st_size
    if size>4*1024*1024:
        skipped.append({'path':path,'bytes':size,'scope':'worktree'});continue
    cur_n+=1;cur_text+=bool(scan(path,f.read_bytes(),'worktree'))
data={'scope':'local reachable git refs and nonignored worktree; redacted heuristic only; remote-only objects, Actions logs, issues, PRs, assets and binary contents not verified',
      'reachableCommits':int(git('rev-list','--all','--count')),'historyBlobs':len(blobs),'historyScanned':n,'historyTextScanned':text,'worktreeFilesScanned':cur_n,'worktreeTextScanned':cur_text,
      'matches':[{'scope':k[0],'category':k[1],'paths':sorted(v)} for k,v in sorted(hits.items())],
      'envAssignments':[{'scope':k[0],'path':k[1],'key':k[2],'classification':sorted(v)} for k,v in sorted(env_status.items())],
      'sensitiveFilenameCandidates':{k:sorted(v) for k,v in path_hits.items()},'largeUnscanned':skipped,
      'knownRuntimeHistoryPaths':known_runtime_history,'rootLicensePresent':any((ROOT/n).is_file() for n in ['LICENSE','LICENSE.md','LICENSE.txt','COPYING'])}
OUT.parent.mkdir(parents=True,exist_ok=True)
with OUT.open('x',encoding='utf-8') as f:json.dump(data,f,ensure_ascii=False,indent=2)
print(json.dumps({k:v for k,v in data.items() if k not in ('matches','envAssignments','sensitiveFilenameCandidates','largeUnscanned')},ensure_ascii=True))
print('matched path counts:',[(x['scope'],x['category'],len(x['paths'])) for x in data['matches']])
print('env assignment summaries:',[(x['scope'],x['path'],x['key'],x['classification']) for x in data['envAssignments']])
print('sensitive filename counts:',{k:len(v) for k,v in data['sensitiveFilenameCandidates'].items()},'large unscanned',len(skipped))

if known_runtime_history:
    print("BLOCKED: historical runtime credentials require authorized remediation. No secret values displayed.")
    raise SystemExit(3)
