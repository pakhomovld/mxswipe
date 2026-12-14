cask "mxswipe" do
  version "1.2.0"
  sha256 "7230bb16299f3d95081680b0639c5f4ad02bc06c770e5c0aa9985ec08020355e"

  url "https://github.com/pakhomovld/mxswipe/releases/download/v#{version}/MXSwipe.dmg"
  name "MXSwipe"
  desc "Bluetooth MX Vertical gestures for Spaces and Mission Control"
  homepage "https://github.com/pakhomovld/mxswipe"

  depends_on macos: :monterey

  app "MXSwipe.app"

  uninstall quit: "local.mxswipe.app"
end
