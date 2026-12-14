"""Render the tap entry only after the final DMG has been stapled."""
import hashlib
import plistlib
from pathlib import Path
import re
import sys

version = plistlib.loads(Path("source/AppInfo.plist.in").read_bytes())["CFBundleShortVersionString"]
if not re.fullmatch(r"[0-9]+\.[0-9]+\.[0-9]+", version):
    raise ValueError("Expected a three-part release version")
digest = hashlib.sha256(Path(sys.argv[1]).read_bytes()).hexdigest()
print(f'''cask "mxswipe" do
  version "{version}"
  sha256 "{digest}"

  url "https://github.com/pakhomovld/mxswipe/releases/download/v#{{version}}/MXSwipe.dmg"
  name "MXSwipe"
  desc "Bluetooth MX Vertical gestures for Spaces and Mission Control"
  homepage "https://github.com/pakhomovld/mxswipe"

  depends_on macos: ">= :monterey"

  app "MXSwipe.app"

  uninstall quit: "local.mxswipe.app"
end''')
