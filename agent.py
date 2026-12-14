"""Build the user launchd manifest without a template or inherited attributes."""
import os
from pathlib import Path
import plistlib
import tempfile

def generate(home, destination):
    exe = home / 'Applications/MXSwipe.app/Contents/MacOS/mxswipe'
    log = home / 'Library/Application Support/MXSwipe/service.log'
    cfg = dict(Label='local.mxswipe.agent', ProgramArguments=[str(exe), 'service'],
               RunAtLoad=True, KeepAlive={'SuccessfulExit': False},
               ThrottleInterval=12, StandardErrorPath=str(log), StandardOutPath='/dev/null')
    with tempfile.NamedTemporaryFile(dir=destination.parent, delete=False) as out:
        plistlib.dump(cfg, out)
    os.replace(out.name, destination)

if __name__ == '__main__':
    import sys
    generate(Path.home(), Path(sys.argv[1]))
