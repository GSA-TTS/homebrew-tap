class Acq < Formula
  desc "Run AI coding agents inside a federally-configured sandbox"
  homepage "https://github.com/GSA-TTS/agentic-coding-quickstart"

  url "https://github.com/GSA-TTS/agentic-coding-quickstart/archive/refs/tags/v4.3.0.tar.gz"
  sha256 "2187810769395a79eb6ec5d53aaa92cb52068d53c329090a39ec4df6bf0b1b19"

  license "CC0-1.0"

  depends_on "GSA-TTS/tap/microsandbox-acq"
  depends_on :macos
  depends_on "python@3.13"

  resource "provider-input-validator-wheelhouse-arm64" do
    url "https://github.com/GSA-TTS/agentic-coding-quickstart/releases/download/v4.3.0/provider-input-validator-wheelhouse-macos-arm64.tar.gz"
    sha256 "1297221cf159dfe551671a3505d042b0b7d0ce76df7cccaeb772962707758f9c"
  end

  def install
    libexec.install "acq", "acq.backends"
    (libexec/"scripts").install "scripts/setup-provider-input-validator",
                                "scripts/provider-input-validator-requirements-macos.txt"
    resource("provider-input-validator-wheelhouse-arm64").stage do
      (libexec/"scripts/provider-input-validator-wheelhouse/macos-arm64").install Dir["*"]
    end
    # Narrow wrapper: sets ACQ_PROVIDER_INPUT_BOOTSTRAP_PYTHON to the formula-pinned
    # Python 3.13 interpreter, then execs the real acq entry-point in libexec.
    # PATH is NOT modified globally; only the bootstrap variable is injected.
    (bin/"acq").write <<~SH
      #!/bin/bash
      export ACQ_PROVIDER_INPUT_BOOTSTRAP_PYTHON="#{formula_opt_bin("python@3.13")}/python3.13"
      exec "#{libexec}/acq" "$@"
    SH
    (bin/"acq").chmod 0755
  end

  test do
    assert_match "agentic coding quickstart wrapper", shell_output("#{bin}/acq --help")
  end
end
