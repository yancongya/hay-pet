'''Provision only the project-local, ignored QA dependency runtime.'''
from pathlib import Path
import shutil
import subprocess
import sys

ROOT=Path(__file__).resolve().parents[2]
TARGET=(ROOT/'output/qa-runtime').resolve()

def main():
    if TARGET.parent!=ROOT/'output':raise RuntimeError('Unexpected QA runtime location')
    TARGET.mkdir(parents=True,exist_ok=True)
    python=TARGET/'python'
    required=('wsgidav','cheroot','botocore')
    if not all((python/name).is_dir() for name in required):
        subprocess.run([sys.executable,'-m','pip','install','--target',str(python),
                        'WsgiDAV==4.3.3','cheroot==10.0.1','botocore==1.40.76'],check=True)
    npm=shutil.which('npm')
    if not npm:raise RuntimeError('npm is required to provision QA runtime')
    for folder,package,version in [('browser','playwright-core','1.58.0'),('s3','s3rver','3.7.1')]:
        target=TARGET/folder
        manifest=target/'node_modules'/package/'package.json'
        if not manifest.is_file():
            subprocess.run([npm,'install','--prefix',str(target),f'{package}@{version}'],check=True)
    print('QA runtime ready. Browser/ADB/Docker/Flutter SDK prerequisites remain separate.')
    return 0
if __name__=='__main__':raise SystemExit(main())
