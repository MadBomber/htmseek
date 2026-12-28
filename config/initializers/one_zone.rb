# frozen_string_literal: true

# The web server and the jobs have to run in the same time zone. They say so when they do not
check = ->(process) { Htmseek::OneZone.new(File.join(ENV.fetch("HTMSEEK_STORAGE"), "zones")).check(process)&.then { Rails.logger.warn(it) } }

Rails.application.server { check.("web") }
SolidQueue.on_start { check.("jobs") }
