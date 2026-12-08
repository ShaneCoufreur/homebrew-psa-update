class PsaUpdate < Formula
  desc "Download and install PSA (Peugeot, Citroën, DS, Opel) infotainment updates"
  homepage "https://github.com/zeld/psa-update"
  url "https://github.com/zeld/psa-update/releases/download/1.0.14/psa-update-1.0.14-x86_64-unknown-linux-gnu.tar.gz"
  sha256 "f87c45ff575f9869bafe9e5944095d8f45774e333078582e2445daf565c9076d"
  license "Unlicense"

  livecheck do
    url :stable
    strategy :github_latest
  end

  on_macos do
    on_arm do
      url "https://github.com/zeld/psa-update/releases/download/1.0.14/psa-update-1.0.14-aarch64-apple-darwin.tar.gz"
      sha256 "0eaa0143adc1bf637b35f44b9f93632008eebfd9252449179c042c1da4e40ff7"
    end
    on_intel do
      url "https://github.com/zeld/psa-update/releases/download/1.0.14/psa-update-1.0.14-x86_64-apple-darwin.tar.gz"
      sha256 "823a792ab8a1350083697bdafee7be80f8305df3cceb99337da6e726cede406f"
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
