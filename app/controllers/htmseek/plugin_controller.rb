# What a plugin's own controllers inherit. They answer under
# /c/:collection/api/x/<plugin>, where the routes of its engine are mounted.
#
# As everything under /api it needs a login, unless the controller says
# allow_unauthenticated_access. +collection+ is the one in the address, and all
# is done within it; a visitor never gets as far as here with a private one.
class Htmseek::PluginController < Api::BaseController
end
