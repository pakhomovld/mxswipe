cask "mxswipe" do
  version "1.1.0"
  sha256 "53ab540bd14e179473f91a82c470d75b8ec657724feeabf98a6133625c76f2ca"

  url "https://github.com/pakhomovld/mxswipe/releases/download/v#{version}/MXSwipe.dmg"
  name "MXSwipe"
  desc "Bluetooth MX Vertical gestures for Spaces and Mission Control"
  homepage "https://github.com/pakhomovld/mxswipe"

  depends_on macos: ">= :monterey"

  app "MXSwipe.app"

  uninstall quit: "local.mxswipe.app"
end
