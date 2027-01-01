# What does not go together quite among the plugins. The Plugins page says it too.
# What does not go together at all has stopped the start: config/application.rb.
Htmseek.registry.warnings.each { Rails.logger.warn it }
# A plugin that Bundler installed and HTMSEEK_PLUGINS did not let in: its sources are not read
Htmseek::Plugins.idle.each_value { Rails.logger.warn it }
# A folder in plugins/ that is loaded in the place of the gem of its name
Htmseek::Plugins.hiding.each_value { Rails.logger.warn it }
