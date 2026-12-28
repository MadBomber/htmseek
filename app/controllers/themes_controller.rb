# The colours of every theme, as one style sheet: a block for each, by the
# data-theme of the root element. See ThemeHelper.
class ThemesController < ApplicationController
  allow_unauthenticated_access

  def show = render(plain: Htmseek::Theme.css(Htmseek.registry.themes), content_type: "text/css")
end
