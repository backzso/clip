# Homebrew cask for the backzso/homebrew-tap repository (Casks/clip.rb there).
# scripts/release.sh writes the version and checksum of each notarized DMG here.
cask "clip" do
  version "0.1.1"
  sha256 "95e6e3d6b7ea57cbfa43b651eda84b9b7a6e67ee457a9cf2d4010dca7f964033"

  url "https://github.com/backzso/clip/releases/download/v#{version}/Clip-#{version}.dmg"
  name "Clip"
  desc "Clipboard history for text, images, files and links"
  homepage "https://github.com/backzso/clip"

  depends_on macos: ">= :sonoma"

  app "Clip.app"

  zap trash: [
    "~/Library/Application Support/Clip",
    "~/Library/Preferences/dev.backz.clip.plist",
  ]
end
