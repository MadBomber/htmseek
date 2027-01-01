# frozen_string_literal: true

require "minitest"

module Htmseek
  module Contracts
    # The tests of a plugin that need HTMseek itself, with its database and its jobs, and the plugin installed in it.
    # They are in the plugin's folder test/installed and may name what is not public. HTMseek's suite runs them
    # (test/plugins/installed_test.rb), and so do its tasks htmseek:test:source and htmseek:test:installed. When the
    # plugin is tested on its own they are skipped. Each file begins with these lines, before it asks for anything else:
    #
    #   require "htmseek/contracts/installed"
    #   return unless Htmseek::Contracts::Installed.run?(__FILE__)
    #
    #   require "test_helper"
    module Installed
      # Where a plugin has them
      FOLDER = "test/installed"
      # What the tasks set for a run that is HTMseek's with the plugin installed
      SWITCH = "HTMSEEK_TEST_INSTALLED"

      module_function

      # From now on they are run in this process
      def on! = @on = true

      # @return [Boolean] whether HTMseek is tested here, with the plugin installed
      def on?(env = ENV) = @on || env[SWITCH] == "yes"

      # @param file [String] the test file that asks
      # @return [Boolean] whether the rest of the file is to be read; when not, one skipped test stands for it
      def run?(file, on: on?) = on || !skipped(file)

      # @param file [String]
      # @return [Class] a test that is skipped and says which file was not run
      def skipped(file)
        name = File.basename(file)
        Class.new(Minitest::Test) do
          define_singleton_method(:name) { "Installed(#{name})" }
          define_method(:test_needs_htmseek) { skip "#{name} needs HTMseek with this plugin installed: htmseek:test:source or htmseek:test:installed runs it" }
        end
      end

      # @param homes [Enumerable<Pathname>] the folders of plugins
      # @return [Array<Pathname>] the files of such tests in them
      def files(homes) = homes.flat_map { it.join(FOLDER).glob("**/*_test.rb").sort }
    end
  end
end
