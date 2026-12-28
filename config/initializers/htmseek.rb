# frozen_string_literal: true

# HTM's settings for the whole application, then HTMseek. Only the jobs that
# import documents turn extraction on (DocumentImport.prepare!).
HTM.configure do |config|
  models = Rails.application.config_for(:models)
  %i[embedding tag proposition entity robots].each do |role|
    config.public_send(role).provider = models.dig(role, :provider).to_sym
    config.public_send(role).model    = models.dig(role, :model)
  end
  # Each collection has a domain of its own (Collection.start). A profile of a plugin
  # is found in the folder that all of them are copied to.
  config.domain.profiles = %w[general]
  config.domain.path     = Htmseek::DomainFolder.build(Htmseek.registry.domains, into: Rails.root.join("tmp/htmseek/domains")).to_s
  # Where everything goes that was not asked within a collection: nothing is there
  config.namespace           = Htmseek::NOWHERE
  config.entity.enabled      = false # what the robots note down is not analysed again
  config.proposition.enabled = false
  config.recall_log.enabled  = true  # the Memory view shows what was asked
  config.telemetry_enabled   = false
end
# A logger of its own: the railtie gives HTM the one of Rails, whose level must stay
HTM.config.logger = ActiveSupport::TaggedLogging.logger(Rails.env.production? ? $stdout : Rails.root.join("log/#{Rails.env}.log"), level: Logger::WARN)

# What the plugins bring for the whole application: tables beside HTM's, and files for the browser
Htmseek.registry.plugins.each do |plugin|
  plugin.tables.each { HTM::Database.register_extension(it.prefix, migrations: it.migrations.to_s) }
  plugin.assets.each { Rails.application.config.middleware.use(ActionDispatch::Static, it.to_s, headers: Rails.application.config.public_file_server.headers || {}) }
end

ENV["HTMSEEK_STORAGE"] ||= Rails.root.join("storage", Rails.env.test? ? "htmseek_test" : "htmseek").to_s
ENV["HTMSEEK_ENV"] = "test" if Rails.env.test?
require Rails.root.join("lib/htmseek").to_s
HTM::SequelConfig.singleton_class.prepend(Htmseek::ConnectOnce)
RubyLLM.logger.level = Logger::WARN # it writes whole prompts otherwise

Rails.application.config.after_initialize do
  # The railtie of htm gives its jobs to Active Job. The page's few are started
  # beside the request instead; the import runs its own inline, in order.
  HTM.config.job.backend = Rails.env.test? ? :inline : :thread
end

# The process that runs the jobs
SolidQueue.on_start do
  DocumentImport.prepare!
  Document.release_interrupted
  Reading.release_interrupted
end
