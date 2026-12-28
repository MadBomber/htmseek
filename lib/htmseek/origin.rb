# frozen_string_literal: true

module Htmseek
  # The memories that the two jobs of before there were plugins look after. It
  # goes with them, when step 2.3 has made them enrichers.
  module Origin
    # What the core writes into the metadata of every piece of such a document
    PUBMED = { "kind" => "pubmed" }.freeze
  end
end
