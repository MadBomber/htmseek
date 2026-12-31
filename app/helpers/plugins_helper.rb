# How the Plugins page says things
module PluginsHelper
  # Heading => what is under it
  ABOUT = {
    "Sources" => "How to obtain documents. Installed once, attached to a collection any number of times.",
    "Domains" => "How to read documents. Each collection picks one.",
    "Themes" => "How the application looks. Each person picks one.",
    "Extensions" => "An added ability, in every collection.",
    "Also installed" => "What is none of these four."
  }.freeze

  # @param section [Htmseek::Section]
  # @return [String] its title, as a link for who may change it
  def settings_of(section)
    title = section.title
    Current.user.admin? ? link_to(title, settings_section_path(section.name)) : title
  end
end
