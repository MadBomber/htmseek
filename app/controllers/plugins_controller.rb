# What is installed, and where it is used. Nothing is changed here: installing is
# HTMSEEK_PLUGINS.
class PluginsController < ApplicationController
  def index
    installed = Installed.new(registry: Htmseek.registry)
    @groups   = installed.groups
    @missing  = installed.missing
    @idle     = installed.idle
    @warnings = installed.warnings + Htmseek::Plugins.hiding.values
  end
end
