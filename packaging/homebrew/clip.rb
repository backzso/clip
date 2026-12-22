# Homebrew cask for the backzso/homebrew-tap repository (Casks/clip.rb there).
# scripts/release.sh writes the version and checksum of each notarized DMG here.
cask "clip" do
  version "0.1.1"
  sha256 "2c8e5bdc8b41b50a5cc1bbbc2a9b4683dff9f9f7f4cff941f105908506e9ba5c"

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
