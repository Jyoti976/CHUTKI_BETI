"""Read only the installed base APK from one authorized Android device."""
import os
import re
import subprocess
import tempfile
from pathlib import Path
from verify_release import require

PACKAGE='ai.chutki.chutki_beti'

def select_base(output):
    paths=[line[8:] for line in output.splitlines() if line.startswith('package:')]
    bases=[path for path in paths if path.startswith('/data/app/') and path.endswith('/base.apk')]
    require(len(bases)==1 and '..' not in bases[0].split('/'),'No unique installed base APK')
    return bases[0]

def compare(badging,certs,pin,candidate):
    meta=re.search(r"^package: name='([^']+)' versionCode='([0-9]+)' versionName='([^']+)'",badging,re.M)
    require(meta and meta[1]==PACKAGE,'Unexpected installed package')
    fingerprints=re.findall(r'^Signer #\d+ certificate SHA-256 digest: ([0-9a-f]{64})$',certs,re.M)
    require(fingerprints==[pin],'Installed signer mismatch. Stop and preserve data.')
    code=int(meta[2])
    require(code<candidate,'Candidate is not a higher version. Do not install.')
    return code

def main():
    home=Path(os.environ['ANDROID_HOME'])
    tools=home/'build-tools'/'35.0.0'
    adb=home/'platform-tools'/'adb'
    def run(*args):
        return subprocess.check_output(args,text=True,stderr=subprocess.DEVNULL,timeout=60)
    try:
        devices=[line.split()[0] for line in run(adb,'devices').splitlines() if line.endswith('\tdevice')]
        require(len(devices)==1,'Connect exactly one authorized Android test device')
        target=(adb,'-s',devices[0])
        path=select_base(run(*target,'shell','pm','path',PACKAGE))
        with tempfile.TemporaryDirectory(prefix='chutki-install-') as temp:
            base=Path(temp)/'base.apk'
            run(*target,'pull',path,base)
            meta=run(tools/'aapt','dump','badging',base)
            certs=run(tools/'apksigner','verify','--print-certs',base)
            candidate=int(re.search(r'^version: [0-9.]+\+(\d+)$',Path('pubspec.yaml').read_text(),re.M)[1])
            code=compare(meta,certs,Path('tools/signer.sha256').read_text().strip(),candidate)
            print('Installed signer matched, installed versionCode',code,'candidate',candidate)
    except (OSError,subprocess.SubprocessError):
        raise SystemExit('Read-only inspection failed. Do not uninstall, downgrade or clear data.') from None

if __name__=='__main__':
    main()
