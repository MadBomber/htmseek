# Stands in for the four models that work on a document. What they say goes by the
# text, and each call is written down.
module ScriptedModels
  extend ActiveSupport::Concern

  ROLES = %i[embedding_generator tag_extractor proposition_extractor entity_extractor].freeze

  # The queue holds HTM's jobs, as it does outside of the tests, until #work
  #
  # @param broken [Hash{Symbol => Exception}] of ROLES => what it raises
  def with_models(broken: {}, config: HTM.config)
    before = ROLES.index_with { config.public_send(it) }
    ROLES.each { |role| config.public_send(:"#{role}=", scripted(role, broken)) }
    config.job.backend = :active_job
    yield
  ensure
    before.each { |role, model| config.public_send(:"#{role}=", model) }
    config.job.backend = :inline
    reset_breakers
  end

  # @return [Array<Symbol>] of ROLES, in the order they were asked
  def asked = @asked ||= []

  # Does the jobs that wait in the queue htm and those that follow from them, one after
  # the other as a worker does. One that fails for good stays with the queue, and one
  # that is to be tried again later waits there.
  def work
    while (job = waiting_steps.find { !it[:at] })
      do_step(job)
    end
  end

  # @param job [Hash] of the queue
  def do_step(job)
    queue_adapter.enqueued_jobs.delete(job)
    ActiveJob::Base.execute(job)
  rescue HTM::Jobs::PermanentFailure => e
    failed_steps << e.message
  end

  # @return [Array<String>] what jobs that failed for good said
  def failed_steps = @failed_steps ||= []

  # @return [Array<Array(String, Integer)>] names of HTM's jobs that wait, with the memory each is for
  def queued_steps
    waiting_steps.map { it["arguments"].then { |name, params| [ name.demodulize, params["node_id"] || params["node_ids"] ] } }
  end

  def reset_breakers = [ HTM::EmbeddingService, HTM::TagService, HTM::PropositionService, HTM::EntityService ].each(&:reset_circuit_breaker!)

  private
    def waiting_steps = enqueued_jobs.select { it["job_class"] == "HTM::Jobs::ActiveJobRunner" }

    def scripted(role, broken)
      lambda do |text, *|
        asked << role
        raise broken[role] if broken[role]

        answer(role, text)
      end
    end

    def answer(role, text)
      case role
      when :embedding_generator   then Array.new(8) { |at| (text.sum * (at + 1) % 97) / 97.0 }
      when :tag_extractor         then [ "plants:shade" ]
      when :proposition_extractor then [ "It is said that #{text.split.last(3).join(" ")}" ]
      else [ { "name" => "fern", "type" => "concept" } ]
      end
    end
end
