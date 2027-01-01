# frozen_string_literal: true

require_relative "plugin_helper"
require "htmseek/contracts/installed"
require "open3"

class InstalledContractTest < Minitest::Test
  Installed = Htmseek::Contracts::Installed

  def test_the_switch_of_the_tasks_is_yes_and_nothing_else
    assert_equal [ true, false, false ], [ { Installed::SWITCH => "yes" }, { Installed::SWITCH => "no" }, {} ].map { Object.new.extend(Installed).send(:on?, it) || false }
  end

  def test_the_files_are_those_of_the_folder_in_each_plugin
    Dir.mktmpdir do |base|
      homes = %w[web files].map { Pathname(base).join(it) }
      %w[web/test/installed/b_test.rb web/test/installed/deep/a_test.rb web/test/installed/case.rb web/test/own_test.rb files/test/own_test.rb].each do |file|
        Pathname(base).join(file).tap { it.dirname.mkpath }.write("")
      end

      assert_equal %w[web/test/installed/b_test.rb web/test/installed/deep/a_test.rb], Installed.files(homes).map { it.relative_path_from(base).to_s }
    end
  end

  # In a process of its own, as a file that is skipped leaves a test behind
  def test_without_the_switch_a_file_is_one_skipped_test_and_what_follows_is_not_read
    alone     = run_file({ Installed::SWITCH => nil })
    installed = run_file({ Installed::SWITCH => "yes" })

    assert_match(/1 runs, 0 assertions, 0 failures, 0 errors, 1 skips/, alone)
    refute_match(/the rest was read/, alone)
    assert_match(/the rest was read/, installed)
  end

  private

  def run_file(env)
    Dir.mktmpdir do |base|
      file = File.join(base, "reading_test.rb")
      File.write(file, <<~RUBY)
        require "minitest/autorun"
        require "htmseek/contracts/installed"
        return unless Htmseek::Contracts::Installed.run?(__FILE__)
        puts "the rest was read"
      RUBY
      Open3.capture2e(env, RbConfig.ruby, "-I", Htmseek::Plugins::APP_ROOT.join("lib").to_s, file).first
    end
  end
end
