import json,base64,sys
from botocore.auth import S3SigV4Auth
from botocore.awsrequest import AWSRequest
from botocore.credentials import Credentials
v=json.load(open(sys.argv[1],encoding='utf-8-sig'))
auth=S3SigV4Auth(Credentials('SYNTHETICKEY','synthetic-secret'),'s3','us-east-1')
out=[]
for entry in v:
    h={k.lower():val for k,val in entry['headers'].items()}
    actual=h.pop('authorization')
    request=AWSRequest(method=entry['method'],url=entry['url'],data=base64.b64decode(entry['body']),headers=h)
    request.context['timestamp']=h['x-amz-date']
    canonical=auth.canonical_request(request)
    expected=auth.signature(auth.string_to_sign(request,canonical),request)
    matched=actual.endswith('Signature='+expected)
    out.append({'method':entry['method'],'matched':matched})
print(json.dumps(out))
assert len(out)==3 and all(x['matched'] for x in out)
