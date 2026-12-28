# Which theme a page has. The browser keeps the choice in the cookie "theme": the
# name of one, or "system", for the light or the dark one, whichever the system
# has now. The switch that writes it comes with step 2.7, in shared/_theme_switch.
module ThemeHelper
  SYSTEM = "system"
  USUAL  = "dark" # until somebody chooses

  # @return [String] what was chosen, if there is such a theme
  def theme_choice
    wanted = cookies[:theme]
    wanted == SYSTEM || Htmseek.registry.theme(wanted) ? wanted : USUAL
  end

  # For the root element, so that the page never appears in another theme first.
  # What the system has only the browser knows: public/js/theme.js puts that in.
  def theme_attributes = tag.attributes(data: { theme: theme_choice.then { it == SYSTEM ? USUAL : it }, theme_choice: })

  # The style sheet with the themes, which goes after tokens.css, and the script
  # that runs before anything is painted
  def theme_tags = safe_join([ tag.link(rel: "stylesheet", href: "/themes.css"), tag.script(src: "/js/theme.js") ], "\n")
end
