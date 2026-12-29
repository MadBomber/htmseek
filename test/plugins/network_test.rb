# frozen_string_literal: true

require "minitest/autorun"
require "pathname"

# Plugins ask the network through Htmseek::Http, which sees to where a request may go
class PluginsNetworkTest < Minitest::Test
  ROOT = Pathname(__dir__).join("../..").expand_path
  OWN  = %r{Net::HTTP|net/http|open-uri|OpenURI|URI\.open|\.open\(open_timeout|TCPSocket|Socket\.tcp|Faraday|HTTPX}

  def test_no_plugin_asks_the_network_by_itself
    found = ROOT.glob("plugins/**/*.{rb,rake}").flat_map { |file| file.each_line.grep(OWN).map { "#{file.relative_path_from(ROOT)}: #{it.strip}" } }

    assert_empty found
  end
end
