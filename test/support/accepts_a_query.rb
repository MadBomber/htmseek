require_relative "narrowing"
require_relative "scripted_models"
require_relative "../../lib/htmseek/contracts"

# The tests' shelf for what every endpoint that shows a part of a collection has to do: the contract is
# Htmseek::Contracts::Engine (lib/htmseek/contracts/engine.rb). A test names its address:
#
#   class ChartsControllerTest < ActionDispatch::IntegrationTest
#     include AcceptsAQuery
#     accepts_a_query "/api/charts"
#   end
#
# One that is asked with POST takes the query as "query" of its JSON body:
#
#   accepts_a_query "/api/ask", verb: :post, body: { question: "Why?" }
#
# limit - the setting of the core that says how many requests a visitor has. The answer is a
# JSON object, or events of which one has the total. While it is asked no model answers; a test
# whose endpoint needs one gives its own #answering.
module AcceptsAQuery
  extend ActiveSupport::Concern
  include Narrowing
  include ScriptedModels

  include Htmseek::Contracts::Engine

  QUERIES = Htmseek::Contracts::Engine::QUERIES

  included do
    setup do
      fill_shelves
      fill_attic
      @attic_only = shelve_in_attic
    end
  end

  private
    # Asks as the page does
    #
    # @return [Hash] the answer
    def ask_with(query, collection = "/c/#{@shelf.slug}")
      answering { send_query(query, collection) }
      return JSON.parse(response.body) unless response.media_type == "text/event-stream"

      response.body.scan(/^data: (.*)$/).map { JSON.parse(it.first) }.find { it.key?("total") }
    end

    # No model answers
    def answering(&) = with_models(broken: ScriptedModels::ROLES.index_with { RuntimeError.new("There is no model") }, &)

    def send_query(query, collection = "/c/#{@shelf.slug}", headers: {})
      path, verb, body = contract.values_at(:path, :verb, :body)
      return get([ "#{collection}#{path}", query.presence ].compact.join(path.include?("?") ? "&" : "?"), headers:) if verb == :get

      public_send(verb, "#{collection}#{path}", params: JSON.generate({ **body, query: }), headers: { "CONTENT_TYPE" => "application/json", **headers })
    end

    # @return [String] the query with the numbers of this run
    def numbered(query) = query.gsub(/OTHER|FERNS|MOSSES/, "OTHER" => @other.id.to_s, "FERNS" => ids(:ferns).first.to_s, "MOSSES" => ids(:mosses).first.to_s)

    # @return [Integer] a book that only the attic has
    def shelve_in_attic
      Htmseek::Shelf.items("attic")["zinnias"] = { title: "Zinnias", text: "Every zinnia wants shade at noon." }
      Source.where(collection_id: @attic.id).each { read(it) }
      Document.first(collection_id: @attic.id, title: "Zinnias").id
    end
end
