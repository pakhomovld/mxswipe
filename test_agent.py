from pathlib import Path
import plistlib
import tempfile
from agent import generate

with tempfile.TemporaryDirectory() as tmp:
    root=Path(tmp)/'Mac User'
    root.mkdir()
    out=root/'agent.plist'
    generate(root,out)
    cfg=plistlib.loads(out.read_bytes())
    assert cfg['ProgramArguments']==[str(root/'Applications/MXSwipe.app/Contents/MacOS/mxswipe'),'service']
    assert cfg['Label']=='local.mxswipe.agent' and not cfg['KeepAlive']['SuccessfulExit']
    assert out.stat().st_mode & 0o777 == 0o600
    assert b'REPLACE' not in out.read_bytes()
    print('LaunchAgent OK')
