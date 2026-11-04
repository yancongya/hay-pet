"""Check native plugin setup without claiming a device test."""
from pathlib import Path
import plistlib
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1] / 'flutter'
android = '{http://schemas.android.com/apk/res/android}'
manifest = ET.parse(root / 'android/app/src/main/AndroidManifest.xml').getroot()
permissions = {node.get(android + 'name') for node in manifest.findall('uses-permission')}
assert 'android.permission.INTERNET' in permissions, 'Release manifest needs INTERNET'
app = manifest.find('application')
prefix = 'dev.fluttercommunity.plus.androidalarmmanager.'
for tag, name in [('service', 'AlarmService'), ('receiver', 'AlarmBroadcastReceiver'),
                  ('receiver', 'RebootBroadcastReceiver')]:
    node = next((item for item in app.findall(tag) if item.get(android + 'name') == prefix + name), None)
    assert node is not None, f'Missing {name}'
    assert node.get(android + 'exported') == 'false', f'{name} must not be exported'
service = next(item for item in app.findall('service') if item.get(android + 'name') == prefix + 'AlarmService')
assert service.get(android + 'permission') == 'android.permission.BIND_JOB_SERVICE'
with (root / 'ios/Runner/Info.plist').open('rb') as source:
    ios = plistlib.load(source)
for key in ['NSCameraUsageDescription', 'NSPhotoLibraryUsageDescription',
            'NSMicrophoneUsageDescription', 'NSFaceIDUsageDescription']:
    assert ios.get(key, '').strip(), f'Missing iOS purpose string: {key}'
print('Native configuration checks passed. Device execution remains separate.')
