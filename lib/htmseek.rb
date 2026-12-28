# frozen_string_literal: true

require "json"

# HTMseek itself: it reads a memory that HTM keeps and works out what the
# views show. Nothing in lib/htmseek knows about Rails; the controllers in
# app/controllers/api ask it, and config/initializers/htmseek.rb sets it up.
module Htmseek
  # The crew's run log and the pages it wrote go here
  STORAGE = ENV.fetch("HTMSEEK_STORAGE") { File.expand_path("../storage/htmseek", __dir__) }
end

# Every file of the folder, so none is listed here: one that needs another when it
# is loaded requires it itself. The contracts are for tests only.
(Dir.glob("*.rb", base: File.join(__dir__, "htmseek")).sort - %w[contracts.rb]).each { require_relative "htmseek/#{it}" }
