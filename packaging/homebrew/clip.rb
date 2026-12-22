# Homebrew cask for the backzso/homebrew-tap repository (Casks/clip.rb there).
# scripts/release.sh writes the version and checksum of each notarized DMG here.
cask "clip" do
  version "0.1.3"
  sha256 "d43e306c0425a18dbe4e4a872c180c40a26eca6e11dfa0ea100ea052675f8f13"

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
