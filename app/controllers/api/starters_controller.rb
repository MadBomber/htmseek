# What could be asked of the documents that match, in the words of the domain
class Api::StartersController < Api::BaseController
  include Narrowed

  allow_unauthenticated_access

  def index = unless_known { json(about_set.merge(questions: Htmseek::Crew::Starters.new(result_set.dataset).to_a)) }
end
