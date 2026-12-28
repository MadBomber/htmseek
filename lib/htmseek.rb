# frozen_string_literal: true

require "json"

# The Atlas itself: it reads a memory that HTM keeps and works out what the
# views show. Nothing in lib/atlas knows about Rails; the controllers in
# app/controllers/api ask it, and config/initializers/atlas.rb sets it up.
module Atlas
  # The crew's run log and the pages it wrote go here
  STORAGE = ENV.fetch("ATLAS_STORAGE") { File.expand_path("../storage/atlas", __dir__) }

  # What the application itself writes down goes here, apart from the articles
  NAMESPACE = "atlas"
end

%w[connect_once pubmed_graph pubmed_feed pubmed_mesh pubmed_affiliations authors dataset memory export knowledge caretakers health health_life
   health_notes observatory overview reader search crew].each { require_relative "atlas/#{it}" }
