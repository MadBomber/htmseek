# frozen_string_literal: true

require "active_support/concern"

module Htmseek
  module Contracts
    # What every endpoint that shows a part of a collection has to do, also one of a plugin's engine. For an
    # ActionDispatch::IntegrationTest, which names the address:
    #
    #   class TeamsControllerTest < ActionDispatch::IntegrationTest
    #     include AcceptsAQuery                      # test/support: the collections, and this contract
    #     accepts_a_query "/api/x/authors/teams"
    #   end
    #
    # One that is asked with POST takes the query as "query" of its JSON body:
    #
    #   accepts_a_query "/api/ask", verb: :post, body: { question: "Why?" }
    #
    # limit - the setting of the core that says how many requests a visitor has. The answer is a
    # JSON object, or events of which one has the total.
    #
    # The test supplies, as test/support/accepts_a_query.rb does with the tests' shelf:
    #
    #   @shelf, @attic, @main    - a public and a private collection of the same words, and the first one's source
    #   @attic_only              - the number of a document that only the private one has, about a zinnia
    #   ask_with(query, collection = the public one's address) - the answer as a Hash
    #   send_query(query, collection, headers:)                - the request alone
    #   numbered(query), result(query), named(key), read(source)
    module Engine
      extend ActiveSupport::Concern

      # Every kind of filter. OTHER is the number of the second source, FERNS and MOSSES of two books
      QUERIES = [ "", "q=shade", "f=facet.room.hall", "f=facet.keywords.sun&f=facet.keywords.prune", "f=term..beds%3Anorth", "f=name.plant.fern", "y=1999-2003",
                  "f=facet.source.OTHER", "f=only..FERNS-MOSSES", "q=shade&f=facet.room.attic&f=facet.room.hall&f=term..beds%3Anorth&y=-2001" ].freeze
      # Not to be read => what the sentence says
      MALFORMED = { "y=soon" => /years/, "f=room.hall" => /./, "q=a&q=b" => /more than once/, "p=0" => /page/ }.freeze

      # After a request below a plugin's engine the helpers of the routes are the engine's, so the
      # address of the core is said in full
      def sign_in
        ::User.create!(email_address: "me@example.org", password: "long enough")
        post "/session", params: { email_address: "me@example.org", password: "long enough" }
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

          if verb == :get
            test "#{path} is known until the collection changes" do
              ask_with("q=shade")
              known = { "If-None-Match" => response.headers["ETag"] }
              assert_match(/private/, response.headers["Cache-Control"])
              send_query("q=shade", headers: known)
              assert_response :not_modified
              @shelf.changed!
              travel(Collection::TELL_EVERY + 1) { send_query("q=shade", headers: known) } # several changes are told as one
              assert_response :success
            end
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
    end
  end
end
