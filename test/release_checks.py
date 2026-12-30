"""Use pinned dependency binaries only. Never construct a pretend APK."""
from pathlib import Path
import sys
import struct
from zipfile import ZipFile
sys.path.insert(0,str(Path(__file__).resolve().parents[1]/'tools'))
from verify_release import verify_elf64

checked=0
with ZipFile('android/app/libs/sherpa.aar') as archive:
    for name in archive.namelist():
        if name.startswith(('jni/arm64-v8a/','jni/x86_64/')) and name.endswith('.so'):
            data=bytearray(archive.read(name))
            verify_elf64(data)
            checked+=1
            offset=struct.unpack_from('<Q',data,32)[0]
            size,count=struct.unpack_from('<HH',data,54)
            for pos in range(offset,offset+size*count,size):
                if struct.unpack_from('<I',data,pos)[0]==1:
                    struct.pack_into('<Q',data,pos+48,4096)
                    break
            try:
                verify_elf64(data)
            except SystemExit as exc:
                assert 'alignment' in str(exc)
            else:
                raise AssertionError('Accepted incompatible LOAD segment')
assert checked==8
print('Verified 8 native libraries and rejected 8 incompatible fixtures')

from check_installed import compare, select_base, PACKAGE
pin='a'*64
cert='Signer #1 certificate SHA-256 digest: '+pin
metadata=f"package: name='{PACKAGE}' versionCode='2' versionName='0.1.1'"
assert select_base("package:/data/app/test/base.apk\npackage:/data/app/test/split.apk")=="/data/app/test/base.apk"
assert compare(metadata,cert,pin,3)==2
for arguments in [(metadata,cert,pin,2),(metadata,cert,pin,1),
                  (metadata,cert,'b'*64,3),(metadata.replace(PACKAGE,'wrong.package'),cert,pin,3)]:
    try:
        compare(*arguments)
    except SystemExit:
        continue
    raise AssertionError('Accepted incompatible upgrade')
print('Installed metadata checks passed with synthetic values')

from verify_release import check_version
check_version(3,'2')
for code, previous in [(3,None),(3,''),(3,'2.0'),(3,'1'),(3,'3'),(3,'4'),(2100000001,'2')]:
    try:
        check_version(code,previous)
    except SystemExit:
        continue
    raise AssertionError('Unsafe version permitted')
print('Distribution guard accepted the upgrade and rejected seven invalid inputs')

from verify_release import check_permissions
minimal={'android.permission.'+p for p in ['INTERNET','RECORD_AUDIO','FOREGROUND_SERVICE',
    'FOREGROUND_SERVICE_MICROPHONE','POST_NOTIFICATIONS']}
check_permissions(minimal)
for unexpected in [minimal-{'android.permission.INTERNET'},minimal|{'android.permission.SEND_SMS'},
                   minimal|{'vendor.dangerous.permission'}]:
    try:
        check_permissions(unexpected)
    except SystemExit:
        continue
    raise AssertionError('Invalid APK permission accepted')
print('APK permission allowlist checks passed')

from check_distributed import inspect
samples=[Path(__file__),Path('pubspec.yaml')]
def lookup(tool,*args):
    return cert if tool=='apksigner' else metadata.replace("versionCode='2'", "versionCode='%d'"%(samples.index(args[-1])+2))
assert inspect(samples,4,pin,lookup)==3
for files, next_code in [([],4),(samples,3)]:
    try:
        inspect(files,next_code,pin,lookup)
    except SystemExit:
        continue
    raise AssertionError('Distribution inspection must fail closed')
print('Supplied release comparison checks passed')
