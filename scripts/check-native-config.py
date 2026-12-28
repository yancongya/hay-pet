"""Check native plugin setup without claiming a device test."""
from pathlib import Path
import json
import plistlib
import re
import xml.etree.ElementTree as ET

root = Path(__file__).resolve().parents[1] / 'flutter'
android = '{http://schemas.android.com/apk/res/android}'
manifest = ET.parse(root / 'android/app/src/main/AndroidManifest.xml').getroot()
permissions = {node.get(android + 'name') for node in manifest.findall('uses-permission')}
assert 'android.permission.INTERNET' in permissions, 'Release manifest needs INTERNET'
app = manifest.find('application')
# Display brand and first-release Android application ID are independent of
# the historical Dart package, database, WebDAV paths and iOS bundle ID.
package_id = 'io.github.yancongya.heypet'
gradle = (root / 'android/app/build.gradle.kts').read_text(encoding='utf-8')
for field in ('namespace', 'applicationId'):
    assert re.search(rf'\b{field}\s*=\s*"{re.escape(package_id)}"', gradle), field
assert 'resValue("string", "app_name", "HeyPet")' in gradle
assert app.get(android + 'label') == '@string/app_name'
assert app.get(android + 'allowBackup') == 'false', 'Native credential backup must be disabled'
kotlin = root / 'android/app/src/main/kotlin' / Path(package_id.replace('.', '/')) / 'MainActivity.kt'
assert kotlin.read_text(encoding='utf-8').startswith(f'package {package_id}\n')
for path in (root / 'web/manifest.json', root.parent / 'frontend/public/manifest.json'):
    web = json.loads(path.read_text(encoding='utf-8'))
    assert web['name'] == web['short_name'] == 'HeyPet', path
for locale in ('en', 'zh'):
    arb = json.loads((root / f'lib/l10n/app_{locale}.arb').read_text(encoding='utf-8'))
    assert arb['appTitle'] == 'HeyPet', locale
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
assert ios['CFBundleDisplayName'] == 'HeyPet'
for key in ['NSCameraUsageDescription', 'NSPhotoLibraryUsageDescription',
            'NSMicrophoneUsageDescription', 'NSFaceIDUsageDescription']:
    assert ios.get(key, '').strip(), f'Missing iOS purpose string: {key}'
with (root / 'ios/Runner/Runner.entitlements').open('rb') as source:
    entitlements = plistlib.load(source)
assert entitlements['com.apple.developer.icloud-container-identifiers'] == ['iCloud.com.haypet.haypetMobile']
assert 'CloudDocuments' in entitlements['com.apple.developer.icloud-services']
print('Native configuration checks passed. Device execution remains separate.')
