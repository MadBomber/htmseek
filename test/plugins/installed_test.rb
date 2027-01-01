# frozen_string_literal: true

require "test_helper"
require "htmseek/contracts/installed"

# The tests that the plugins bring for HTMseek with them installed (test/installed in each): of every plugin
# that is loaded in this run, as it is in the bundle or in the folder that HTMSEEK_PLUGINS names.
Htmseek::Contracts::Installed.on!
Htmseek::Contracts::Installed.files(Htmseek::Plugins.homes.values).each { require it.to_s }
