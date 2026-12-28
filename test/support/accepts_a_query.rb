require_relative "narrowing"
require_relative "scripted_models"

# What every endpoint that shows a part of a collection has to do. A test names its address:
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

  # Every kind of filter. OTHER is the number of the second source, FERNS and MOSSES of two books
  QUERIES = [ "", "q=shade", "f=facet.room.hall", "f=facet.keywords.sun&f=facet.keywords.prune", "f=term..beds%3Anorth", "f=name.plant.fern", "y=1999-2003",
              "f=facet.source.OTHER", "f=only..FERNS-MOSSES", "q=shade&f=facet.room.attic&f=facet.room.hall&f=term..beds%3Anorth&y=-2001" ].freeze
  # Not to be read => what the sentence says
  MALFORMED = { "y=soon" => /years/, "f=room.hall" => /./, "q=a&q=b" => /more than once/, "p=0" => /page/ }.freeze

  included do
    setup do
      fill_shelves
      fill_attic
      @attic_only = shelve_in_attic
    end
  end

  class_methods do
    # @param path [String] below the collection's address, with what it needs beside the query
    def accepts_a_query(path, verb: :get, body: {}, limit: "visitor_steps")
      class_attribute :contract, default: { path:, verb:, body:, limit: }

      test "#{path} answers for the documents that match, as all others do" do
        Htmseek::Dataset.stub(:for, ->(*) { flunk "It reads the whole collection." }) do
          QUERIES.each do |query|
            query = numbered(query)
            answer = ask_with(query)
            assert_response :success, query
            assert_equal [ Htmseek::Query.read(query).to_s, result(query).total ], answer.values_at("query", "total"), query
          end
        end
      end

      test "#{path} writes the query as every address has it" do
        assert_equal "q=shade&f=facet.room.hall&y=1998-2001", ask_with("y=1998-2001&f=facet.room.hall&q=+shade+")["query"]
      end

      test "#{path} refuses what cannot be read, and finds nothing for what is unknown" do
        MALFORMED.each do |query, sentence|
          answer = ask_with(query)
          assert_response :bad_request, query
          assert_match sentence, answer["error"]
        end
        assert_equal 0, ask_with("f=facet.colour.red")["total"]
        assert_response :success
      end

      test "#{path} says nothing of another collection" do
        [ "", "q=zinnia", "f=only..#{@attic_only}", "f=like..#{@attic_only}" ].each do |query|
          answer = ask_with(query)
          assert_equal (query.empty? ? Narrowing::BOOKS.size : 0), answer["total"], query
          assert_no_match(/Zinnia|zinnia (?!")/, JSON.generate(answer.except("query")), query)
        end
      end

      test "#{path} of a private collection is to a visitor as one that does not exist" do
        private_one, missing = %w[attic nowhere].map do |slug|
          send_query("q=shade", "/c/#{slug}")
          [ response.status, response.media_type, response.body ]
        end
        assert_equal [ 404, missing ], [ private_one.first, private_one ]
        sign_in
        assert_equal 4, ask_with("q=shade", "/c/attic")["total"]
      end

      test "#{path} leaves out what was forgotten, and what only an older text has" do
        Htmseek::Memory::Store.new(@shelf).forget(named(:ferns), by: "me@example.org")
        Htmseek::Shelf.items["mosses"][:text] = "Moss covers stones."
        read(@main)
        answer = ask_with("q=shade")

        assert_equal 4, answer["total"]
        assert_no_match(/Ferns|Mosses/, JSON.generate(answer))
      end

      test "#{path} is known until the collection changes" do
        skip "Only what is asked with GET." unless verb == :get
        ask_with("q=shade")
        known = { "If-None-Match" => response.headers["ETag"] }
        assert_match(/private/, response.headers["Cache-Control"])
        send_query("q=shade", headers: known)
        assert_response :not_modified
        @shelf.changed!
        travel(Collection::TELL_EVERY + 1) { send_query("q=shade", headers: known) } # several changes are told as one
        assert_response :success
      end

      test "#{path} has a limit for visitors only" do
        Htmseek::Settings.set("core", limit, 1, by: "me@example.org")
        ask_with("q=shade")
        assert_response :success
        ask_with("q=sun")
        assert_response :too_many_requests
        sign_in
        3.times { ask_with("q=sun") }
        assert_response :success
      end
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
