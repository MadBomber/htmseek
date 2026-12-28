# What is called something, for the palette. It is asked while somebody types, so a visitor's
# limit is that of the steps, counted by itself.
class Api::FindsController < Api::BaseController
  include LimitedBySetting

  allow_unauthenticated_access
  limit_by_setting "visitor_steps", within: 5.minutes, unless: :authenticated?, with: :too_many, name: "finds"

  def show = json(found: Htmseek::Reader::Finder.new(params[:q].to_s, titles: vocabularies).to_a)

  private
    # @return [Hash{String => String}] name => title
    def vocabularies = Htmseek.registry.vocabularies_for(**collection.ground).to_h { it.to_h.values_at(:name, :title) }
end
