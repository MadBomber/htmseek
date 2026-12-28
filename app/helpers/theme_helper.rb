# Which theme a page has. The browser keeps the choice in the cookie "theme": the
# name of one, or "system", for the light or the dark one, whichever the system
# has now. The switch in shared/_theme_switch writes
# it, through public/js/theme.js.
module ThemeHelper
  SYSTEM = "system"
  FIRST  = "dark" # painted before anybody knows what the system has

  # The settings are asked only when the browser chose nothing, and once for a page
  #
  # @return [String] what was chosen, or else what the settings say. One that is not there, as its plugin is gone, is passed over.
  def theme_choice
    @theme_choice ||= [ -> { cookies[:theme] }, -> { Htmseek::Settings.get("core", "default_theme") } ].lazy.map(&:call).find { it == SYSTEM || Htmseek.registry.theme(it) } || FIRST
  end

  # What the switch offers: every registered theme, so that a plugin's is there
  # by being registered, and the choice to do as the system does
  #
  # @return [Array<Array(String, String)>] title and name of each
  def theme_options(themes = Htmseek.registry.themes) = themes.map { [ it.title, it.name ] } + [ [ "System", SYSTEM ] ]

  # For the root element, so that the page never appears in another theme first.
  # What the system has only the browser knows: public/js/theme.js puts that in.
  def theme_attributes = tag.attributes(data: { theme: theme_choice.then { it == SYSTEM ? FIRST : it }, theme_choice: })

  # The style sheet with the themes, which goes after tokens.css, and the script
  # that runs before anything is painted
  def theme_tags = safe_join([ tag.link(rel: "stylesheet", href: "/themes.css"), tag.script(src: "/js/theme.js") ], "\n")
end
