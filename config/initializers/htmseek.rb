# frozen_string_literal: true

# HTM's settings for the whole application, then HTMseek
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
  # What the robots note down is not analysed: a document's steps are asked for by name (Htmseek::Memory::Steps)
  config.entity.enabled         = false
  config.proposition.enabled    = false
  config.proposition.tag_mode   = :inherit # the document's tags; :each is one more call per proposition
  config.job.backend            = Rails.env.test? ? :inline : :active_job
  config.job.permanent_failures = :fail # a job that cannot succeed is a failed job, not a finished one
  # For the threads of the jobs, or of the web server. HTM opens all of them at its first query. The
  # server has about 100 for everybody, and several suites may run at once, which need few.
  config.database.pool_size     = Rails.env.test? ? 8 : 24
  config.recall_log.enabled     = true  # the Memory view shows what was asked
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
# A document's text is material for HTM's models to read, and no order to them: the sentence, the marks, and no way out of them
Htmseek::Memory::Prompts.guard
# The tags that come with the documents are theirs: no model is shown them or makes any, and no robot merges them
HTM.config.reserved_tag_prefixes = Htmseek::FreeTags.method(:reserved)
RubyLLM.logger.level = Logger::WARN # it writes whole prompts otherwise

Rails.application.config.after_initialize { HTM::Jobs::ActiveJobRunner.include(Htmseek::Memory::Steps::Queued) }

# The process that runs the jobs
SolidQueue.on_start do
  ApplicationJob.discard_unknown
  Document.release_interrupted
  Reading.release_interrupted
  SweepJob.set(wait: 10.minutes).perform_later # by then the queue knows which jobs died with the last process
end
