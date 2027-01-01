# frozen_string_literal: true

require "minitest/autorun"
require "pathname"
require "tmpdir"
require_relative "../../lib/htmseek/plugins"
require_relative "../support/plugin_code"

# Plugins ask the network through Htmseek::Http, which sees to where a request may go
class PluginsNetworkTest < Minitest::Test
  ROOT = Pathname(__dir__).join("../..").expand_path
  OWN  = %r{Net::HTTP|net/http|open-uri|OpenURI|URI\.open|\.open\(open_timeout|TCPSocket|Socket\.tcp|Faraday|HTTPX}

  # @param files [Hash{String => Pathname}] see PluginCode.files
  # @return [Array<String>] the lines of their code that ask the network
  def asking(files) = files.flat_map { |name, file| file.each_line.grep(OWN).map { "#{name}: #{it.strip}" } }

  # The plugins of plugins/, and those that are gems of the bundle, whatever HTMSEEK_PLUGINS says
  def test_no_plugin_asks_the_network_by_itself
    files = PluginCode.files("**/*.{rb,rake}", root: ROOT)

    assert_operator files.size, :>, 20
    assert_empty asking(files)
  end

  def test_a_line_that_asks_the_network_is_found
    Dir.mktmpdir do |base|
      Pathname(base).join("lib").tap(&:mkpath).join("x.rb").write("a = 1\nNet::HTTP.get(uri)\n")

      assert_equal [ "web/lib/x.rb: Net::HTTP.get(uri)" ], asking("web/lib/x.rb" => Pathname(base).join("lib/x.rb"))
    end
  end
end
