# What HTMseek's views ask for about a collection, as JSON. Reading is open to everybody; an
# action that is not listed in allow_unauthenticated_access needs a login.
class Api::BaseController < ApplicationController
  LARGEST_BODY = 256.kilobytes

  # Ends the request with an error the page can show
  class Refusal < StandardError
    attr_reader :status

    def initialize(status, message)
      @status = status
      super(message)
    end
  end

  rescue_from(StandardError) { |error| broken(error) }
  rescue_from(ActionController::InvalidAuthenticityToken) { render_error(403, "This page is out of date. Load it again.") }
  rescue_from(ActionDispatch::Http::Parameters::ParseError) { render_error(400, "The request is not JSON.") }
  rescue_from(Refusal) { |refusal| render_error(refusal.status, refusal.message) }

  include CollectionScoped

  before_action :refuse_impossible_numbers

  private
    # @return [Htmseek::Dataset]
    def data = @data ||= Htmseek::Dataset.for(collection)

    def no_collection = refuse(404, "There is nothing here.")

    # Either one value or the fields of an object: json(list), json(ready: true)
    def json(value = nil, status: 200, **fields) = render(json: JSON.generate([ value, fields ].compact.first), status:)
    def refuse(status, message)  = raise(Refusal.new(status, message))
    def render_error(status, message) = json({ error: message }, status:)

    # @return [Hash{String => Object}] the request's JSON body
    def body_json
      text = request.body.read(LARGEST_BODY + 1).to_s
      refuse 413, "The request is too long." if text.bytesize > LARGEST_BODY

      parsed = JSON.parse(text)
      parsed.is_a?(Hash) ? parsed : refuse(400, "The request is not a JSON object.")
    rescue JSON::ParserError
      refuse 400, "The request is not JSON."
    end

    # @return [Integer] the parameter, between +range+'s ends
    def integer_param(name, default, range) = Integer(params[name].presence || default, exception: false).to_i.clamp(range)

    def refuse_impossible_numbers
      refuse 404, "There is nothing with that number." if request.path.match?(/\d{19}/) # more than a bigint holds
    end

    def request_authentication = render_error(401, "Sign in to do this.")
    def too_many               = render_error(429, "That was a lot at once. Try again in a while, or sign in.")

    def broken(error)
      report = ErrorReport.new(error)
      logger.error report.with_backtrace(8)
      render_error(500, explain(report)) unless response.committed?
    end

    # @param report [ErrorReport]
    # @return [String] what the page says; only who is signed in reads what it was
    def explain(report) = authenticated? ? report.summary : "Something went wrong here."
end
