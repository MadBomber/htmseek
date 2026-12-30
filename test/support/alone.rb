# frozen_string_literal: true

require "open3"
require "rbconfig"

# What the application says at its start with some plugins only: in a process of its own, which
# loads the plugin API and those plugins as config/application.rb does, without Rails
module Alone
  ROOT = File.expand_path("../..", __dir__)
  CODE = <<~CODE
    require "./lib/htmseek/plugin_api"
    begin
      Htmseek::Plugins.load(Htmseek::Plugins.paths(ARGV.first))
      print Htmseek.registry.check!.plugins.map(&:name).join(" ")
    rescue Htmseek::PluginError => e
      print "refused: ", e.message
    end
  CODE

  module_function

  # @param folders [Array<String>] of plugins, or each of one, from the root of the application
  # @return [String] the names of what is installed; or "refused: " and why it does not start
  def start(*folders)
    Open3.capture2e({ "RUBYOPT" => nil }, RbConfig.ruby, "-e", CODE, folders.join(File::PATH_SEPARATOR), chdir: ROOT).first
  end
end
