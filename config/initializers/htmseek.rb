# frozen_string_literal: true

# HTM's settings for the whole application, then the Atlas. Only the jobs that
# import articles turn extraction on (PubmedImport.prepare!).
HTM.configure do |config|
  models = Rails.application.config_for(:models)
  %i[embedding tag proposition entity robots].each do |role|
    config.public_send(role).provider = models.dig(role, :provider).to_sym
    config.public_send(role).model    = models.dig(role, :model)
  end
  config.domain.profiles = %w[biomedical] # genes, diseases, chemicals, ...
  config.entity.enabled = false      # what the robots note down is not analysed again
  config.proposition.enabled = false
  config.recall_log.enabled = true   # the Memory view shows what was asked
  config.telemetry_enabled = false
end
# A logger of its own: the railtie gives HTM the one of Rails, whose level must stay
HTM.config.logger = ActiveSupport::TaggedLogging.logger(Rails.env.production? ? $stdout : Rails.root.join("log/#{Rails.env}.log"), level: Logger::WARN)

ENV["ATLAS_STORAGE"] ||= Rails.root.join("storage", Rails.env.test? ? "atlas_test" : "atlas").to_s
ENV["ATLAS_ENV"] = "test" if Rails.env.test?
require Rails.root.join("lib/atlas").to_s
HTM::SequelConfig.singleton_class.prepend(Atlas::ConnectOnce)
RubyLLM.logger.level = Logger::WARN # it writes whole prompts otherwise

Rails.application.config.after_initialize do
  # The railtie of htm gives its jobs to Active Job. The page's few are started
  # beside the request instead; the import runs its own inline, in order.
  HTM.config.job.backend = Rails.env.test? ? :inline : :thread
  Atlas::Dataset.revision = -> { ImportQueue.revision }
end

# The process that runs the jobs
SolidQueue.on_start do
  PubmedImport.prepare!
  Article.release_interrupted
  FeedRun.release_interrupted
end
