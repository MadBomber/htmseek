# frozen_string_literal: true

require "test_helper"
require "htmseek/contracts/installed"

# The tests that the plugins bring for HTMseek with them installed (test/installed in each): of every plugin
# that is loaded in this run, as it is in the bundle or in the folder that HTMSEEK_PLUGINS names. Those of a plugin
# whose tests are still in the folder beside this file are read from there
Htmseek::Contracts::Installed.on!
homes = Htmseek::Plugins.homes.reject { |name, _| File.directory?(File.join(__dir__, "installed", name)) }
Htmseek::Contracts::Installed.files(homes.values).each { require it.to_s }
