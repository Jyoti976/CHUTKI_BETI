"""Verify the private universal upgrade before publishing any files."""
from pathlib import Path
import hashlib, os, re, shutil, subprocess, zipfile

def require(ok, reason):
    if not ok:
        raise SystemExit(reason)

def verify():
    apk=Path('build/app/outputs/flutter-apk/app-release.apk')
    version,code=re.search(r'^version: ([0-9.]+)\+(\d+)$',Path('pubspec.yaml').read_text(),re.M).groups()
    require(int(code)>int(os.environ['LAST_DISTRIBUTED_CODE'])>=2,'Check distribution history')
    require(apk.is_file() and apk.stat().st_size>0,'Missing APK')
    tools=Path(os.environ['ANDROID_HOME'])/'build-tools'/'35.0.0'
    def run(tool,*args):
        return subprocess.check_output([tools/tool,*args,apk],text=True)
    certs=run('apksigner','verify','--print-certs')
    fingerprints=re.findall(r'^Signer #\d+ certificate SHA-256 digest: (\w+)$',certs,re.M)
    require(fingerprints==[Path('tools/signer.sha256').read_text().strip()],'Wrong signer')
    data=run('aapt','dump','badging')
    for field in [f"package: name='ai.chutki.chutki_beti' versionCode='{code}' versionName='{version}'","sdkVersion:'23'"]:
        require(field in data,'Unexpected Android metadata')
    target=int(re.search(r"targetSdkVersion:'(\d+)'",data)[1])
    require(target>=36,'Unexpected target SDK')
    with zipfile.ZipFile(apk) as archive:
        require(archive.testzip() is None,'Corrupt APK')
        for abi in ['arm64-v8a','armeabi-v7a','x86_64']:
            for lib in ['libapp.so','libflutter.so','libsherpa-onnx-jni.so']:
                require(archive.getinfo(f'lib/{abi}/{lib}').file_size>0,'Missing runtime')
    dest=Path('verified')/f'Chutki_Beti_{version}_release.apk'
    dest.parent.mkdir()
    shutil.copyfile(apk,dest)
    digest=hashlib.sha256(dest.read_bytes()).hexdigest()
    dest.with_suffix('.apk.sha256').write_text(f'{digest}  {dest.name}\n')
    print(dest,code,target,dest.stat().st_size,digest,fingerprints[0])

if __name__=='__main__':
    verify()
