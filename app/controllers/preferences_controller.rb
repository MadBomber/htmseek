# What a browser keeps for its reader: how tall the pointer is and where a tooltip goes that follows it. The page
# has nothing of the server's, and the server is told nothing: public/js/preferences.js reads and writes the
# browser's own store. So it is open to everybody, as the theme switch is.
class PreferencesController < ApplicationController
  allow_unauthenticated_access

  def show; end
end
