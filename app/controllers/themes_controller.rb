# The colours of every theme, as one style sheet. No page asks for it yet; that
# comes with step 2.7.
class ThemesController < ApplicationController
  allow_unauthenticated_access

  def show = render(plain: Htmseek::Theme.css(Htmseek.registry.themes), content_type: "text/css")
end
