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
    submission = Htmseek::Settings::Submission.read(@section, params.expect(settings: {}).to_h, layers)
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
      given = params[:settings]
      @rows = rows.map do |row|
        key = row.key
        problems.key?(key) ? row.typed(given[key], problems[key]) : row
      end
      render :show, status: :unprocessable_content
    end

    def back(notice) = redirect_to(settings_section_path(@section.name), notice:, status: :see_other)
end
