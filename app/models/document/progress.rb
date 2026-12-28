# How far a document is on its way into the memory
module Document::Progress
  extend ActiveSupport::Concern

  class_methods do
    # Takes the next one. Two workers never get the same.
    #
    # @return [Document, nil]
    def claim
      while (id = importable.order(:id).get(:id))
        now     = Time.current
        claimed = waiting.where(id:).update(state: "importing", started_at: now, error: nil, updated_at: now)
        return self[id] if claimed == 1
      end
    end

    # After a restart: nobody works on these any more
    #
    # @return [Integer] how many
    def release_interrupted
      importing.exclude(forgotten_at: nil).all.each { Htmseek::Memory::Store.new(it.collection).clear_forgotten(it) }
      importing.update(state: "waiting", updated_at: Time.current)
    end
  end

  # Puts it into the memory, which takes about a minute
  #
  # @raise [StandardError] see DocumentImport#call
  def import
    update(attempts: attempts + 1)
    DocumentImport.new(self).call
    imported!
  end

  # Waits again when another try may do it, but not for ever
  #
  # @param problem [ImportProblem]
  # @param tries [Integer]
  def not_imported(problem, tries:)
    attempts < tries && problem.passing? ? put_back(problem.message) : fail_with(problem.short)
  end

  def imported! = settle(state: "imported", error: nil, imported_at: Time.current)

  # Tries again later; for what is not the document's fault
  def put_back(message = nil) = settle(state: "waiting", error: message&.truncate(300))
  def fail_with(message)      = settle(state: "failed", error: self.class.short(message))
  def retry                   = update(state: "waiting", error: nil, attempts: 0)

  private
    # When its source brought another text while the models were at work, that one waits now
    def settle(**outcome)
      db.transaction do
        lock!
        update(**outcome)
        importing_again? ? self.retry : self
      end
    end

    # @return [Boolean]
    def importing_again?
      began = started_at or return false
      !versions_dataset.where { fetched_at > began }.empty?
    end
end
