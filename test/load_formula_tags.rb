#!/usr/bin/env ruby
# frozen_string_literal: true

# Run with: HOMEBREW_SIMULATE_MACOS_ON_LINUX=1 brew ruby test/load_formula_tags.rb
# Use Homebrew's tap-time loader and complete OS/architecture matrix, including
# unsupported installation platforms. No formula artifacts are downloaded.
require "readall"

files = Pathname.new(__dir__).parent.join("Formula").glob("**/*.rb").sort
abort "No formulae found" if files.empty?

tap = Tap.fetch("gsa-tts/tap")
valid = Readall.valid_tap?(tap, formula_files: files, cask_files: [])
abort "Formula tag loading failed" unless valid

# Verify the fatal install-time requirement, not just successful metadata loads.
OnSystem::ALL_OS_ARCH_COMBINATIONS.each do |os, arch|
  Homebrew::SimulateSystem.with(os: os, arch: arch) do
    files.grep(/microsandbox-acq/).each do |file|
      name = file.basename(".rb").to_s
      formula = Formulary.load_formula(name, file, file.read, "InstallRequirementNamespace",
                                      flags: [], ignore_errors: false).new(name, file, :stable, tap: tap)
      requirements = formula.requirements.grep(ArchRequirement)
      if os == :linux
        abort "#{name}: macOS arch requirement leaked onto Linux" unless requirements.empty?
      else
        requirement = requirements.fetch(0)
        abort "#{name}: expected one fatal arm64 requirement" unless requirements.length == 1 &&
          requirement.arch == :arm64 && requirement.fatal?
        tag = Utils::Bottles::Tag.new(system: os, arch: arch)
        abort "#{name}: incorrect installation eligibility for #{tag}" unless
          requirement.platform_supported?(tag) == (arch == :arm)
        abort "#{name}: missing clear architecture message" unless requirement.message.include?("arm64")
      end
    end
  end
end

puts "Loaded #{files.length} formulae across #{OnSystem::ALL_OS_ARCH_COMBINATIONS.length} OS/arch combinations; " \
     "fatal arm64 requirement verified; Intel macOS tags unsupported; Linux unrestricted."
