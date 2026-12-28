import sys, pathlib, json
from wsgidav.wsgidav_app import WsgiDAVApp
from cheroot.wsgi import Server
directory=pathlib.Path(sys.argv[1]).resolve()
directory.mkdir(exist_ok=False)

app=WsgiDAVApp({'provider_mapping':{'/dav':str(directory)},
 'simple_dc': {'user_mapping':{'*':{'qa':{'password':'qa-synthetic'}}}},
 'http_authenticator': {'accept_basic':True,'accept_digest':False,'default_to_digest':False},
 'verbose':1, 'logging': {'enable':False}})
server=Server(('127.0.0.1',18105),app)
try: server.start()
finally: server.stop()
