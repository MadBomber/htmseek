# frozen_string_literal: true

# Which database HTM uses. Loaded before the htm gem, which reads these as it loads.
#
# The memory is a PostgreSQL database of its own, <service>_<environment>, the
# service being htmseek unless HTMSEEK_SERVICE_NAME says otherwise.
# HTMSEEK_DATABASE_URL names another server or user; HTM insists on that database
# name. HTM_DATABASE__URL is not looked at, because
# a shell that also works on HTM has it set for something else.
module MemoryNames
  DEFAULT_SERVICE = "htmseek"

  # The HTM_* variables that +env+, a Hash like ENV, asks for
  def self.for(env)
    environment = env["RAILS_ENV"] || "development"
    service     = env["HTMSEEK_SERVICE_NAME"].to_s
    service     = DEFAULT_SERVICE if service.empty?
    url         = env["HTMSEEK_DATABASE_URL"] ||
                  "postgresql://#{env["USER"] || "postgres"}@localhost:5432/#{service}_#{environment}"

    { "HTM_ENV" => environment, "HTM_SERVICE__NAME" => service, "HTM_DATABASE__URL" => url }
  end
end

ENV.update(MemoryNames.for(ENV))
