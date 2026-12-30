"""Validate the Gradle release manifest before any signing credentials are used."""
import re
import sys
from pathlib import Path
from xml.etree import ElementTree as ET

def check(ok, reason):
    if not ok:
        raise SystemExit(reason)

def verify(path):
    android = '{http://schemas.android.com/apk/res/android}'
    package = 'ai.chutki.chutki_beti'
    root = ET.parse(path).getroot()
    version = re.search(r'^version: (\d+\.\d+\.\d+)\+(\d+)$',
                        Path('pubspec.yaml').read_text(), re.M)
    check(root.get('package') == package, 'Unexpected application ID')
    check(version and root.get(android+'versionName') == version[1] and
          root.get(android+'versionCode') == version[2], 'Version differs from pubspec')
    sdk = root.find('uses-sdk')
    check(sdk.get(android+'minSdkVersion') == '23' and
          int(sdk.get(android+'targetSdkVersion')) >= 36, 'Unexpected SDK range')
    app = root.find('application')
    check(all(app.get(android+k) == 'false' for k in ('allowBackup','usesCleartextTraffic')),
          'Unsafe transport or backup policy')
    check(app.get(android+'debuggable','false')=='false','Debuggable release')
    allowed = {'android.permission.'+p for p in (
        'INTERNET','RECORD_AUDIO','USE_BIOMETRIC','USE_FINGERPRINT',
        'FOREGROUND_SERVICE','FOREGROUND_SERVICE_MICROPHONE','POST_NOTIFICATIONS')}
    allowed.add(package+'.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION')
    actual = {e.get(android+'name') for e in root if e.tag.startswith('uses-permission')}
    check(actual <= allowed, 'Unexpected permission in release')
    wake = app.find("service[@"+android+"name='"+package+".WakeService']")
    check(wake is not None and wake.get(android+'exported') == 'false' and
          wake.get(android+'foregroundServiceType')=='microphone', 'Unsafe wake service')
    for component in app:
        if component.get(android+'exported') != 'true':
            continue
        name = component.get(android+'name')
        if component.tag=='activity' and name==package+'.MainActivity':
            continue
        check(component.tag=='receiver' and name=='androidx.profileinstaller.ProfileInstallReceiver'
              and component.get(android+'permission')=='android.permission.DUMP',
              'Unexpected exported component')
    print('Release manifest passed', package, version[0], 'min 23, target',sdk.get(android+'targetSdkVersion'))

if __name__=='__main__':
    verify(Path(sys.argv[1]) if len(sys.argv)>1 else Path(
        'build/app/intermediates/packaged_manifests/release/processReleaseManifestForPackage/AndroidManifest.xml'))
