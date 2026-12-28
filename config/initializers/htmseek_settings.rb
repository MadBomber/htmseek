# frozen_string_literal: true

# The settings that somebody changed are in the table htmseek_settings. The
# model is looked for when a setting is first asked for, not at start-up.
Htmseek::Settings.store = Htmseek::Settings::Store::Table.new(-> { ::Setting })
