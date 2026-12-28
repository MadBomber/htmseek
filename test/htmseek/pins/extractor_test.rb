# frozen_string_literal: true

require_relative "pins_helper"
require_relative "../../support/sentences"

# Htmseek::Knowledge::Extractor#read_pair, through #triples
class ExtractorPinTest < Minitest::Test
  include Sentences::Triples

  def domain = Htmseek::Ward::DOMAIN
end
