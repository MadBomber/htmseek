# What a plugin's own controllers inherit. They answer under
# /c/:collection/api/x/<plugin>, where the routes of its engine are mounted.
#
# As everything under /api it needs a login, unless the controller says
# allow_unauthenticated_access. +collection+ is the one in the address, and all
# is done within it; a visitor never gets as far as here with a private one.
#
# What a controller of a plugin may call, and nothing else of the core (docs/writing-plugins/api.md):
#
#   collection                 the one in the address; hand it to Htmseek::Library.of
#   search                     the documents that match the query in the address, see Htmseek::Search
#   answer(*about) { Hash }    answers a question about the search as JSON
#   json(...), refuse(status, message)
#
#   class Htmseek::Shelf::RoomsController < Htmseek::PluginController
#     allow_unauthenticated_access
#     def index = answer { { rooms: search.count("room").values } }
#   end
class Htmseek::PluginController < Api::BaseController
  include Narrowed

  # A visitor has asked too often, and the answer says so already
  class Limited < StandardError; end

  # Who asks for no search is not counted, and has no query to be read: the count is taken where the query is read
  skip_before_action :limit_steps

  rescue_from(Limited) { nil }
  # A question about the search narrows it once more, which may be one filter too many
  rescue_from(Htmseek::Query::Malformed) { |error| render_error(400, error.message) }

  private
    # A visitor's use of it is counted once for a request, with all that the search page asks
    #
    # @return [Htmseek::Search] of the query in the address, or in "query" of a JSON body
    def search = @search ||= Htmseek::Search.new(result_set, plugin: plugin_name)

    # Answers with what the block gives, after query: and total:. The page is told when it has the answer
    # already (304), and an answer without the model that should have been asked is not kept by it
    #
    # @param about [Array] what else the answer depends on, such as a parameter of your own
    # @yieldreturn [Hash]
    def answer(*about)
      asked = search
      unless_known(*about) do
        json(**asked.about, **yield)
        no_store if asked.trouble
      end
    end

    # @return [String] the plugin whose engine answers: the core mounts each at /api/x/<its name> (config/routes/api.rb)
    def plugin_name = request.script_name[%r{/api/x/([^/]+)\z}, 1]

    # Every way to the documents reads the query: those of Narrowed too (result_set, unless_known, about_set),
    # which are the core's own and not for a plugin. So none of them answers a visitor uncounted
    #
    # @return [Htmseek::Query]
    # @raise [Limited]
    def query
      count_step unless @counted
      super
    end

    # Once for a request. What kind of step it is depends on the query, which is read for that and counted by then
    #
    # @raise [Limited] the visitor has had as many as the installation allows
    def count_step
      @counted = true
      limit_steps unless authenticated?
      raise Limited if performed?
    end
end
