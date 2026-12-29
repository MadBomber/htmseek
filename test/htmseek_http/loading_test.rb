# frozen_string_literal: true

require "open3"
require "rbconfig"
require "tmpdir"
require_relative "http_case"

# In processes of their own, as this one has the client already
class HttpLoadingTest < Minitest::Test
  ROOT = Htmseek::Plugins::APP_ROOT

  def run_ruby(code)
    out, status = Open3.capture2e({ "RUBYOPT" => nil }, RbConfig.ruby, "-e", code, chdir: Dir.tmpdir)
    assert_predicate status, :success?, out
    out
  end

  def load_plugins(folder) = %(require "#{ROOT}/lib/htmseek/plugin_api"; Htmseek::Plugins.load([ Pathname("#{folder}") ]); Htmseek.registry.check!; )

  def test_it_is_not_there_when_no_plugin_asks_for_it
    assert_equal "nilnil", run_ruby("#{load_plugins(ROOT.join("test/fixtures/plugins"))}print defined?(Htmseek::Http).inspect, defined?(Net::HTTP).inspect")
  end

  def test_a_plugin_in_any_folder_can_require_it
    Dir.mktmpdir do |folder|
      FileUtils.mkdir_p("#{folder}/moss/lib")
      File.write("#{folder}/moss/lib/htmseek-moss.rb", %(require "htmseek/http"\nHtmseek.register("htmseek-moss", title: "Moss", role: "r") { }\n))

      assert_equal "Htmseek::Http::Client", run_ruby("#{load_plugins(folder)}print Htmseek::Http::Client.new.class")
    end
  end
end
