class PsaUpdate < Formula
  desc "Download and install PSA (Peugeot, Citroën, DS, Opel) infotainment updates"
  homepage "https://github.com/zeld/psa-update"
  url "https://github.com/zeld/psa-update/releases/download/1.0.13/psa-update-1.0.13-x86_64-unknown-linux-gnu.tar.gz"
  sha256 "1685d434f846ddda27f3a5b461488f4bbb2acf9827084b7d51959e7c840a1343"
  license "Unlicense"

  livecheck do
    url :stable
    strategy :github_latest
  end

  on_macos do
    on_arm do
      url "https://github.com/zeld/psa-update/releases/download/1.0.13/psa-update-1.0.13-aarch64-apple-darwin.tar.gz"
      sha256 "427993f9649492049acd445e738c4b0ea104429098872983534e3bed3c039974"
    end
    on_intel do
      url "https://github.com/zeld/psa-update/releases/download/1.0.13/psa-update-1.0.13-x86_64-apple-darwin.tar.gz"
      sha256 "5556e7021bb5f812c88c9a0e5c4f87ddcdc40a1a3b3fa8d5b39f22e750f02835"
    end
  end

  on_linux do
    # Upstream publishes no Linux ARM build: refuse the install there. The Linux URL is the
    # top-level default so the formula still loads on arm64_linux (brew tap checks every platform).
    depends_on arch: :x86_64
  end

  def install
    bin.install "psa-update"
    prefix.install "LICENCE.md"
  end

  test do
    assert_match version.to_s, shell_output("#{bin}/psa-update --version")
  end
end
