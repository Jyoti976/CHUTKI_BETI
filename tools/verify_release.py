"""Verify the private universal upgrade before publishing any files."""
from pathlib import Path
import struct
import hashlib, os, re, shutil, subprocess, zipfile

def require(ok, reason):
    if not ok:
        raise SystemExit(reason)

def verify_elf64(data):
    require(data[:6]==b'\x7fELF\x02\x01','Expected little-endian ELF64')
    offset=struct.unpack_from('<Q',data,32)[0]
    size,count=struct.unpack_from('<HH',data,54)
    require(size>=56 and offset+size*count<=len(data),'Invalid program headers')
    loads=0
    for pos in range(offset,offset+size*count,size):
        kind,flags,start,address,physical,length,memory,align=struct.unpack_from('<IIQQQQQQ',data,pos)
        if kind==1:
            loads+=1
            require(align>=16384 and align&(align-1)==0 and
                    (start-address)%16384==0,'Incompatible 16 KB LOAD alignment')
    require(loads>0,'Missing LOAD segment')

def check_version(code, previous):
    require(previous and re.fullmatch(r'[0-9]{1,10}',previous) and
            2 <= int(previous) < int(code) <= 2100000000,
            'Confirm LAST_DISTRIBUTED_CODE and use a higher Android versionCode')

def check_permissions(actual):
    prefix='android.permission.'
    required={prefix+p for p in ('INTERNET','RECORD_AUDIO','FOREGROUND_SERVICE',
                                  'FOREGROUND_SERVICE_MICROPHONE','POST_NOTIFICATIONS')}
    allowed=required|{prefix+'USE_BIOMETRIC',prefix+'USE_FINGERPRINT',
                      'ai.chutki.chutki_beti.DYNAMIC_RECEIVER_NOT_EXPORTED_PERMISSION'}
    require(required<=actual<=allowed,'Unexpected or missing APK permission')

def verify():
    apk=Path('build/app/outputs/flutter-apk/app-release.apk')
    version,code=re.search(r'^version: ([0-9.]+)\+(\d+)$',Path('pubspec.yaml').read_text(),re.M).groups()
    check_version(code,os.getenv('LAST_DISTRIBUTED_CODE'))
    require(apk.is_file() and apk.stat().st_size>0,'Missing APK')
    tools=Path(os.environ['ANDROID_HOME'])/'build-tools'/'35.0.0'
    def run(tool,*args):
        return subprocess.check_output([tools/tool,*args,apk],text=True)
    run('zipalign','-c','-P','16','4')
    certs=run('apksigner','verify','--verbose','--print-certs')
    fingerprints=re.findall(r'^Signer #\d+ certificate SHA-256 digest: (\w+)$',certs,re.M)
    require(fingerprints==[Path('tools/signer.sha256').read_text().strip()],'Wrong signer')
    data=run('aapt','dump','badging')
    for field in [f"package: name='ai.chutki.chutki_beti' versionCode='{code}' versionName='{version}'","sdkVersion:'23'"]:
        require(field in data,'Unexpected Android metadata')
    require('application-debuggable' not in data,'Debuggable package')
    target=int(re.search(r"targetSdkVersion:'(\d+)'",data)[1])
    require(target>=36,'Unexpected target SDK')
    permissions=set(re.findall(r"uses-permission(?:-sdk-23)?: name='([^']+)'",run('aapt','dump','permissions')))
    check_permissions(permissions)
    with zipfile.ZipFile(apk) as archive:
        require(len(archive.namelist())==len(set(archive.namelist())),'Duplicate APK entries')
        for path in archive.namelist():
            if path.startswith(('lib/arm64-v8a/','lib/x86_64/')) and path.endswith('.so'):
                verify_elf64(archive.read(path))
        require(archive.testzip() is None,'Corrupt APK')
        for abi in ['arm64-v8a','armeabi-v7a','x86_64']:
            for lib in ['libapp.so','libflutter.so','libsherpa-onnx-jni.so','libonnxruntime.so']:
                require(archive.getinfo(f'lib/{abi}/{lib}').file_size>0,'Missing runtime')
    dest=Path('verified')/f'Chutki_Beti_{version}_release.apk'
    dest.parent.mkdir(mode=0o700)
    shutil.copyfile(apk,dest)
    digest=hashlib.sha256(dest.read_bytes()).hexdigest()
    dest.with_suffix('.apk.sha256').write_text(f'{digest}  {dest.name}\n')
    print(dest,code,target,dest.stat().st_size,digest,fingerprints[0])

if __name__=='__main__':
    verify()
