# The documents that match a query, how they spread, and what is close to them in meaning
class Api::ResultsController < Api::BaseController
  include Narrowed

  allow_unauthenticated_access

  def index
    unless_known do
      json(answer.to_h)
      no_store if result_set.trouble
    end
  end

  # In a request of its own: a model takes seconds, and may not answer
  def close
    json(answer.close)
    no_store
  end

  # How many there are with that taken in. It asks no model, so it is a step and no search by meaning
  def close_total
    json(answer.close_total)
    no_store
  end

  # What is called by the words: authors, tags and the like. In a request of its own, as the results do not wait for it
  def called = unless_known { json(answer.called) }

  # All values of one facet, vocabulary or type of name
  def values
    of, like = %i[of like].map { params[it].to_s }
    unless_known(of, like) { json(answer.values(of, like:) || refuse(404, "There is nothing to count by here.")) }
  end

  private
    def answer = Htmseek::ResultSet::Answer.new(result_set)

    def asks_a_model? = action_name == "close" || (action_name != "called" && super)
end
