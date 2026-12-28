# The settings of the application and its plugins, a section to a page. For administrators.
# What a section has that is no longer installed stays in the table and is not shown.
class SettingsController < ApplicationController
  before_action :require_administrator
  before_action :set_section

  def index = show

  def show
    @rows = rows
    render :show
  end

  def update
    submission = Htmseek::Settings::Submission.read(@section, params.expect(settings: {}).to_h, layers, was:)
    problems   = submission.problems
    return show_again(problems) if problems.any?

    Htmseek::Settings.set_all(@section.name, submission.changes, by: Current.user.email_address)
    back(submission.summary)
  end

  def destroy
    key = params[:key]
    return head(:not_found) unless @section.setting(key)

    Htmseek::Settings.reset(@section.name, key)
    back("#{key} follows its default again.")
  end

  private
    def require_administrator
      render "forbidden", status: :forbidden unless Current.user.admin?
    end

    def set_section
      @sections = Htmseek.registry.settings
      name      = params[:section]
      @section  = name ? @sections.find { it.name == name } : @sections.first
      head :not_found unless @section
    end

    # @return [Htmseek::Settings::Layers] what holds now, of the section that is shown
    def layers = Htmseek::Settings::Layers.for(@section.name, source: nil, store: Htmseek::Settings.store, env: ENV)

    def rows = layers.then { |now| @section.keys.map { Htmseek::Settings::Row.of(it, now) } }

    # What was typed is shown again, with what is wrong with it; nothing is saved
    def show_again(problems)
      @rows = rows.map { again(it, problems) }
      render :show, status: :unprocessable_content
    end

    # @return [Htmseek::Settings::Row] with what was typed, when the person changed it
    def again(row, problems)
      key   = row.key
      given = params[:settings][key]
      shown = was[key]
      given.nil? || given == shown ? row : row.typed(given, problems[key], shown)
    end

    # @return [Hash{String => String}] what the fields held when the page was shown
    def was = params.permit(was: {})[:was].to_h

    def back(notice) = redirect_to(settings_section_path(@section.name), notice:, status: :see_other)
end
