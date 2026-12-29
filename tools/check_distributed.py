"""Read-only review of owner-supplied earlier Android releases. No installation."""
from pathlib import Path
import os
import re
import subprocess
import sys
from check_installed import compare
from verify_release import require


def inspect(paths, candidate, pin, run):
    require(paths, 'Supply at least one distributed APK')
    codes = []
    for path in paths:
        require(path.is_file() and path.stat().st_size > 0, 'Missing input APK')
        cert = run('apksigner', 'verify', '--verbose', '--print-certs', path)
        data = run('aapt', 'dump', 'badging', path)
        require('application-debuggable' not in data, 'Debuggable input refused')
        codes.append(compare(data, cert, pin, candidate))
    return max(codes)


def main():
    tools = Path(os.environ['ANDROID_HOME'])/'build-tools'/'35.0.0'
    def run(binary, *args):
        return subprocess.check_output([tools/binary, *args], text=True,
                                       stderr=subprocess.DEVNULL, timeout=120)
    candidate = int(re.search(r'^version: [0-9.]+\+(\d+)$',
                              Path('pubspec.yaml').read_text(), re.M)[1])
    pin = Path('tools/signer.sha256').read_text().strip()
    try:
        highest = inspect([Path(arg).resolve() for arg in sys.argv[1:]], candidate, pin, run)
    except (OSError, subprocess.SubprocessError):
        raise SystemExit('Could not verify every supplied package') from None
    print('Highest supplied versionCode', highest, 'candidate', candidate)
    print('Confirm completeness across all channels separately before signing.')


if __name__ == '__main__':
    main()
