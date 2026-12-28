# frozen_string_literal: true

require "json"

# HTMseek itself: it reads a memory that HTM keeps and works out what the
# views show. Nothing in lib/htmseek knows about Rails; the controllers in
# app/controllers/api ask it, and config/initializers/htmseek.rb sets it up.
module Htmseek
  # The crew's run log and the pages it wrote go here
  STORAGE = ENV.fetch("HTMSEEK_STORAGE") { File.expand_path("../storage/htmseek", __dir__) }

  # What the application itself writes down goes here, apart from the articles.
  # The name is stored with every note, from when HTMseek was called PubMed Atlas.
  NAMESPACE = "atlas"
end

%w[connect_once origin graph pubmed_feed pubmed_mesh pubmed_affiliations authors dataset memory export knowledge caretakers health health_life
   health_notes observatory overview reader search crew].each { require_relative "htmseek/#{it}" }
