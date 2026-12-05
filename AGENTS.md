---
title: "Contributor and coding-agent runbook"
description: "Isolated Linux verification for Homebrew formula changes"
status: canonical
tier: 1
---

# Repository rules

- Read README.md before changing formulas. Use signed commits (`git commit -S`) and conventional subjects (`fix(formula):`, `test(formula):`, `ci(formula):`, `docs(agents):`).
- Never edit release versions or sha256 values by hand. The updater workflow owns `Formula/acq.rb`; test its transformation rather than bypassing it.
- Formula platform DSL blocks must load without `odie` or `raise`; rejection belongs in requirements, with runtime aborts only inside `def install`.
- Preserve Linux paths, install/test bodies, conflicts and keg-only behavior unless the task explicitly changes them. Never weaken hooks, audit or style.

## Linux host or VM verification

Run from the repository root in Bash. Requirements: Git, curl, a compiler/make, TLS trust and RubyGems access. The subshell below isolates PATH, credentials and Homebrew settings; scratch files remain for inspection. Never use the curl-pipe-Bash installer, edit shell profiles, or modify the real Homebrew installation.

Run the complete block as one command: it allocates scratch, clones only Homebrew/brew at the stable tag used for this reproduction, and uses portable Ruby for tests. For later work, select and record a current stable tag deliberately. The loader checks every formula/tag and fatal arm64 requirements without application downloads.

```sh
(
set -eu
unset GITHUB_TOKEN USAI_API_KEY HOMEBREW_GITHUB_API_TOKEN
SCRATCH=$(mktemp -d /tmp/opencode/tap-check.XXXXXX)
BREW="$SCRATCH/brew"
export HOME="$SCRATCH/home" XDG_CONFIG_HOME="$SCRATCH/config" XDG_CACHE_HOME="$SCRATCH/xdg-cache"
mkdir -p "$HOME"
git clone --depth 1 --branch 7.0.19 https://github.com/Homebrew/brew "$BREW"
export HOMEBREW_SIMULATE_MACOS_ON_LINUX=1 HOMEBREW_NO_ANALYTICS=1 HOMEBREW_NO_AUTO_UPDATE=1 HOMEBREW_NO_INSTALL_FROM_API=1 HOMEBREW_NO_ENV_HINTS=1 HOMEBREW_NO_INSTALL_CLEANUP=1 HOMEBREW_NO_UPDATE_REPORT_NEW=1
export HOMEBREW_CACHE="$SCRATCH/cache" HOMEBREW_LOGS="$SCRATCH/logs" HOMEBREW_TEMP="$SCRATCH" HOMEBREW_BUNDLE_USER_CACHE="$SCRATCH/bundle-cache" BUNDLE_USER_HOME="$SCRATCH/bundle-home" BUNDLE_APP_CONFIG="$SCRATCH/bundle-config"
export PATH="$BREW/bin:$PATH"
brew --version
git -C "$BREW" rev-parse HEAD
brew ruby test/load_formula_tags.rb
RUBY="$BREW/Library/Homebrew/vendor/portable-ruby/current/bin/ruby"
export GEM_HOME="$SCRATCH/test-gems" GEM_PATH="$SCRATCH/test-gems"
"$(dirname "$RUBY")/gem" install minitest --version 6.1.0 --no-document
export PATH="$(dirname "$RUBY"):$PATH"
ruby test/test_formula_dsl.rb
ruby test/test_update_formula.rb
mkdir -p "$BREW/Library/Taps/gsa-tts/homebrew-tap/Formula"
git -C "$BREW/Library/Taps/gsa-tts/homebrew-tap" init -q
install -m 0644 Formula/*.rb "$BREW/Library/Taps/gsa-tts/homebrew-tap/Formula/"
brew trust gsa-tts/tap
brew readall --aliases gsa-tts/tap
brew style gsa-tts/tap/microsandbox-acq gsa-tts/tap/microsandbox-acq@0.6.18 gsa-tts/tap/microsandbox-acq@0.7.3 gsa-tts/tap/microsandbox-acq@0.7.7 gsa-tts/tap/acq
brew audit --strict --formula gsa-tts/tap/microsandbox-acq gsa-tts/tap/microsandbox-acq@0.6.18 gsa-tts/tap/microsandbox-acq@0.7.3 gsa-tts/tap/microsandbox-acq@0.7.7 gsa-tts/tap/acq
)
```

Run every check; `set -e` exits the subshell on failure. Record actual output and exit status, fix regressions, then rerun. Existing explicit microsandbox versions produce strict-audit redundancy findings: report them, not a clean pass. If RubyGems/TLS blocks tooling, report BLOCKED; never disable certificate verification. In this sandbox, verified system curl downloads of gems, checked against the pinned Homebrew `Gemfile.lock` checksums and installed locally in scratch, enabled unchanged style/audit commands. After a blocker, rerun the complete block or explicitly restore its scratch variables and isolation in a new subshell before continuing.

## macOS final authority

Linux simulation proves metadata loading, not real macOS installation or bottle execution/compatibility for tags needing macOS. It cannot validate macOS entitlements, hypervisor behavior or code signing. `ArchRequirement#satisfied?` checks physical hardware, not the simulated tag. The macos-15 job in `.github/workflows/formula-checks.yml` is the final authority for its macOS checks; actual release installation/test and signing checks still require real macOS and real assets.
