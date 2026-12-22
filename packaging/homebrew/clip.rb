# Homebrew cask for the backzso/homebrew-tap repository (Casks/clip.rb there).
# scripts/release.sh writes the version and checksum of each notarized DMG here.
cask "clip" do
  version "0.1.1"
  sha256 "fbcf07358960107142d274e921bae61b3bc8ffed03f18749748d048be792a83f"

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
