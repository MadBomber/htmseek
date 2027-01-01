# frozen_string_literal: true

require "minitest/autorun"
require "pathname"
require "tmpdir"
require_relative "../../lib/htmseek/plugins"

# Plugins ask the network through Htmseek::Http, which sees to where a request may go
class PluginsNetworkTest < Minitest::Test
  ROOT = Pathname(__dir__).join("../..").expand_path
  OWN  = %r{Net::HTTP|net/http|open-uri|OpenURI|URI\.open|\.open\(open_timeout|TCPSocket|Socket\.tcp|Faraday|HTTPX}

  # @param folder [Pathname] plugins/, or the lib folder of a plugin that is a gem
  # @return [Array<String>] the lines of its code that ask the network
  def asking(folder) = folder.glob("**/*.{rb,rake}").flat_map { |file| file.each_line.grep(OWN).map { "#{file}: #{it.strip}" } }

  # The plugins of plugins/, and the code of those that are gems of the bundle, whatever HTMSEEK_PLUGINS says
  def test_no_plugin_asks_the_network_by_itself
    assert_empty [ ROOT.join("plugins"), *Htmseek::Plugins.gems.values.map { it.join("lib") } ].flat_map { asking(it) }
  end

  def test_a_line_that_asks_the_network_is_found
    Dir.mktmpdir do |base|
      Pathname(base).join("lib").tap(&:mkpath).join("x.rb").write("a = 1\nNet::HTTP.get(uri)\n")

      assert_equal [ "#{base}/lib/x.rb: Net::HTTP.get(uri)" ], asking(Pathname(base))
    end
  end
end
