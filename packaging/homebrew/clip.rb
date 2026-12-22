# Homebrew cask for the backzso/homebrew-tap repository (Casks/clip.rb there).
# scripts/release.sh writes the version and checksum of each notarized DMG here.
cask "clip" do
  version "0.1.4"
  sha256 "31d103dc256e2ca24a1fd906e003d7146d12354cb54efeefcc2e9a18454fd0e4"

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
