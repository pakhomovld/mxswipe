"""Accept only the legacy MXSwipe launchd configurations before bootstrap."""
from pathlib import Path
import plistlib
import sys

path = Path(sys.argv[1])
home = Path.home()
if path.is_symlink() or not path.is_file() or path.stat().st_size > 16384:
    sys.exit("Invalid LaunchAgent file")
with path.open("rb") as stream:
    job = plistlib.load(stream)
args = [str(home / "Applications/MXSwipe.app/Contents/MacOS/mxswipe"), "service"]
expected = {
    "Label": "local.mxswipe.agent",
    "RunAtLoad": True,
    "KeepAlive": {"SuccessfulExit": False},
    "ThrottleInterval": 12,
    "StandardOutPath": "/dev/null",
    "StandardErrorPath": str(home / "Library/Application Support/MXSwipe/service.log"),
}
if not isinstance(job, dict) or job.pop("ProgramArguments", None) not in (args, args + ["55"]):
    sys.exit("Unexpected MXSwipe command")
if job.pop("LimitLoadToSessionType", "Aqua") != "Aqua" or job != expected:
    sys.exit("Unexpected MXSwipe LaunchAgent settings")
