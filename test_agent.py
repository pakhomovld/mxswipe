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

    import os
    import subprocess
    import sys

    def accepted():
        result = subprocess.run([sys.executable, "tools/validate-agent.py", str(out)],
                                env=dict(os.environ, HOME=str(root)), capture_output=True)
        return result.returncode == 0

    assert accepted()
    cfg["LimitLoadToSessionType"] = "Aqua"
    cfg["ProgramArguments"].append("55")
    out.write_bytes(plistlib.dumps(cfg))
    assert accepted()
    out.write_bytes(plistlib.dumps(dict(cfg, Program="/unexpected")))
    assert not accepted()
    out.write_bytes(plistlib.dumps(dict(cfg, Label="different")))
    assert not accepted()
    out.write_bytes(plistlib.dumps(dict(cfg, ProgramArguments=["/unexpected"])))
    assert not accepted()
    print("Legacy validation OK")
