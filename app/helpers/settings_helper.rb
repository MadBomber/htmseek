# The fields of settings, on the Settings page and in the form of a source
module SettingsHelper
  # @return [String] the gem of the plugin that brings a section
  def section_origin(name) = Htmseek.registry.plugins.find { |plugin| plugin.settings.any? { it.name == name } }&.gem

  # The field of one value
  #
  # @param name [String] of the field
  # @param definition [Htmseek::Setting]
  # @param value [Object] what it holds; nil: empty
  # @param blank [String] what leaving it empty means; nil: it must have a value
  # @param options more attributes, such as id and aria
  def setting_control(name, definition, value, blank: nil, **options)
    field = Htmseek::Settings::Field.new(definition:, value:, blank:)
    case field.kind
    when :select then select_tag(name, options_for_select(field.choices, value.to_s), class: "field", **options)
    when :switch then switch_control(name, field.on?, options)
    else tag.input(name:, class: "field", **field.attributes, **options)
    end
  end

  private
    # A box that is off sends nothing, so the hidden field says "false" first
    def switch_control(name, on, options)
      tag.label(safe_join([ hidden_field_tag(name, "false", id: nil), check_box_tag(name, "true", on, **options), " On" ]), class: "switched")
    end
end
