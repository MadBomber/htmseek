# For whatever shows a part of a collection: the documents that match the query in
# the address. For controllers under Api::BaseController. Such a controller gets its
# documents from result_set and from nowhere else.
#
#   class Api::ChartsController < Api::BaseController
#     include Narrowed
#     allow_unauthenticated_access
#     def index = unless_known { json(Htmseek::Charts.of(result_set)) }
#   end
#
# What it answers begins with **about_set. test/support/accepts_a_query.rb checks all of it.
module Narrowed
  extend ActiveSupport::Concern
  include LimitedBySetting

  WITHIN = 5.minutes

  included { before_action :limit_steps, unless: :authenticated? }

  private
    # Of a GET it is the address: params keeps only the last of several filters. Of anything else, "query" in the JSON body
    #
    # @return [Htmseek::Query]
    def query
      @query ||= Htmseek::Query.read(request.get? || request.head? ? own_part(request.query_string) : body_json.fetch("query", "").to_s)
    rescue Htmseek::Query::Malformed => e
      refuse 400, e.message
    end

    # @return [String] the address without what is not of the query, such as of= and like=
    def own_part(address) = address.split("&").select { it.start_with?(/(?:#{Htmseek::Query::Reading::NAMES.join("|")})(?:=|\z)/) }.join("&")

    # @return [Htmseek::ResultSet]
    def result_set = @result_set ||= Htmseek::ResultSet.new(query, collection)

    # @return [Hash] what every answer begins with
    def about_set = Htmseek::ResultSet::Answer.about(result_set)

    # The body can be read once, and who includes this may want it too
    def body_json = @body_json ||= super

    # Ends the request with 304 when the page has this answer already
    #
    # @param about [Array] what else the answer depends on, such as params[:of]
    def unless_known(*about)
      yield if stale?(etag: [ controller_path, action_name, *result_set.digest, *about ])
      response.cache_control.then { it.merge!(public: false, no_cache: true, extras: %w[private]) unless it[:no_store] }
    end

    # All views share one count, for each step is a request
    def limit_steps = limit_requests(asks_a_model? ? "visitor_searches" : "visitor_steps", within: WITHIN, with: :too_many, name: "narrowed")

    # @return [Boolean]
    def asks_a_model? = query.meaning
end
