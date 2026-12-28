'''Fail if Git index contains known private runtime state, without reading file contents.'''
import pathlib
import subprocess
ROOT=pathlib.Path(__file__).resolve().parents[2]
def unsafe_path(path):
    p=pathlib.PurePosixPath(path)
    parts=p.parts
    runtime_dir=any(parts[i:i+2]==("server","data") for i in range(len(parts)-1))
    private_env=p.name==".env" or p.name==".env.local" or p.name.endswith(".local.env") or (p.name.startswith(".env.") and p.name.endswith(".local"))
    return (runtime_dir or private_env or p.name in {'.jwt_secret','.initial_admin_password','key.properties'}
            or p.suffix.lower() in {'.jks','.p12','.pfx','.keystore','.dpapi','.db','.sqlite','.sqlite3','.db-wal','.db-shm'})

def main():
    names=subprocess.check_output(['git','-C',str(ROOT),'ls-files','-z']).decode('utf8',errors='surrogateescape').split('\0')
    bad=[p for p in names if p and unsafe_path(p)]
    if bad:
        print('Blocked: private runtime paths tracked in index: '+', '.join(bad))
        return 1
    print('Git index contains no known private runtime paths.')
    return 0
if __name__=='__main__':raise SystemExit(main())
