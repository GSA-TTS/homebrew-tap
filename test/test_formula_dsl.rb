#!/usr/bin/env ruby
# frozen_string_literal: true

# Run with: ruby test/test_formula_dsl.rb
# Parse Ruby rather than matching lines: comments, strings and method bodies do
# not execute while Homebrew evaluates platform-specific formula declarations.
require "minitest/autorun"
require "ripper"

class TestFormulaDsl < Minitest::Test
  PLATFORM_BLOCKS = %w[on_intel on_arm on_macos on_linux].freeze
  LOAD_ABORTS = %w[odie raise].freeze

  def load_aborts(source)
    tree = Ripper.sexp(source)
    raise ArgumentError, "Formula has invalid Ruby syntax" unless tree

    violations = []
    visit = lambda do |node, platform|
      next unless node.is_a?(Array)
      next if %i[def defs].include?(node.first)

      if node.first == :method_add_block
        call = node[1]
        call = call[1] if call.first == :method_add_arg
        platform ||= PLATFORM_BLOCKS.include?(call.dig(1, 1)) if %i[fcall command].include?(call.first)
      end

      token = case node.first
      when :command, :fcall, :vcall then node[1]
      when :call, :command_call then node[3]
      end
      if platform && token && LOAD_ABORTS.include?(token[1])
        violations << "#{token[1]} at line #{token[2][0]}"
      end
      node.each { |child| visit.call(child, platform) if child.is_a?(Array) }
    end
    visit.call(tree, false)
    violations
  end

  def test_all_formulae_load_without_platform_dsl_aborts
    files = Dir[File.expand_path("../Formula/**/*.rb", __dir__)].sort
    refute_empty files
    files.each do |file|
      assert_empty load_aborts(File.read(file)), "#{File.basename(file)} aborts during platform DSL evaluation"
    end
  end

  def test_detects_abort_in_each_platform_block
    PLATFORM_BLOCKS.each do |platform|
      LOAD_ABORTS.each do |abort|
        ["#{abort} 'unsupported'", "#{abort}('unsupported')", abort].each do |call|
          source = "class Example < Formula; #{platform} do; #{call}; end; end"
          assert_equal 1, load_aborts(source).length, source
        end
      end
    end
  end

  def test_detects_nested_and_conditional_aborts
    source = <<~RUBY
      class Example < Formula
        on_macos do
          on_intel do
            raise "unsupported" if true
          end
        end
      end
    RUBY
    assert_equal ["raise at line 4"], load_aborts(source)
  end

  def test_detects_receiver_qualified_aborts
    ["self.odie('unsupported')", "self.odie 'unsupported'", "Kernel.raise('unsupported')",
     "Kernel.raise 'unsupported'"].each do |call|
      assert_equal 1, load_aborts("on_macos do; #{call}; end").length, call
    end
  end

  def test_ignores_strings_comments_and_install_methods
    source = <<~RUBY
      class Example < Formula
        on_linux do
          # odie "not executed"
          url "raise is just text"
          def install
            on_intel do
              odie "installation failed"
            end
          end
        end
        def install
          raise "installation failed"
        end
      end
    RUBY
    assert_empty load_aborts(source)
  end

  def test_invalid_syntax_fails_closed
    assert_raises(ArgumentError) { load_aborts("class Example < Formula") }
  end
end
