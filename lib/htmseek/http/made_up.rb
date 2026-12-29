# frozen_string_literal: true

require_relative "../http"

# For the tests of plugins, beside WebMock, which stops requests but not the question
# for the number of a server. From now on every name has one that is made up:
#
#   require "htmseek/http/made_up"
Htmseek::Http.names = ->(_host) { [ "93.184.216.34" ] }
