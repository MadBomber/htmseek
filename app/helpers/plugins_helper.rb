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
    Current.user.admin? ? link_to(section.title, settings_section_path(section.name)) : section.title
  end

  # @param missing [Installed::Missing]
  # @return [String] a sentence about what is gone and what that means
  def missing_plugin(missing)
    users = missing.users.to_sentence
    case missing.what
    when :source then "The plugin of #{missing.name} sources is not installed: #{users} #{missing.users.one? ? "is" : "are"} not read."
    else "The plugin of the domain #{missing.name} is not installed: #{users} #{missing.users.one? ? "is" : "are"} read as General."
    end
  end
end
