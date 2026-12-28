# How far a document is on its way into the memory. Whether its text is there says
# the table of versions: the newest is the current one, or not yet. What the models
# do with it then is not written down here either, see Pipeline.
#
# started_at  - somebody is storing it now
# failed_at   - storing it failed for good, until there is another text; with error and attempts
# imported_at - its last step was done, and whoever keeps what they read was told
module Document::Progress
  extend ActiveSupport::Concern

  ID = Sequel[:htmseek_documents][:id] # the documents of a source are joined with its listings

  included do
    dataset_module do
      # Its text is in the memory; there may be a newer one that waits
      def stored = where(ID => Version.where(current: true).select(:document_id))

      # It has a text that is not in the memory yet
      def unstored = where(ID => Version.ahead.select(:document_id))

      def waiting         = unstored.where(started_at: nil, failed_at: nil)
      def being_stored    = exclude(started_at: nil)
      def failed_to_store = unstored.where(started_at: nil).exclude(failed_at: nil)
    end
  end

  class_methods do
    # Takes the next one. Two workers never get the same.
    #
    # @return [Document, nil]
    def claim
      while (id = importable.order(:id).get(:id))
        now     = Time.current
        claimed = waiting.where(id:).update(started_at: now, error: nil, updated_at: now)
        return self[id] if claimed == 1
      end
    end

    # After a restart: nobody works on these any more
    #
    # @param before [Time, nil] when the work on them began at the latest; nil: at any time
    # @return [Integer] how many
    def release_interrupted(before: nil)
      now  = Time.current
      left = being_stored.where { started_at <= (before || now) }
      left.exclude(forgotten_at: nil).all.each { Htmseek::Memory::Store.new(it.collection).clear_forgotten(it) }
      left.update(started_at: nil, updated_at: now)
    end
  end

  # Whether its text can be found
  def stored? = !current_version_dataset.empty?

  # Puts it into the memory
  #
  # @raise [StandardError] see DocumentImport#call
  def import
    update(attempts: attempts + 1)
    DocumentImport.new(self).call
    stored!
  end

  # Waits again when another try may do it, but not for ever
  #
  # @param problem [ImportProblem]
  # @param tries [Integer]
  def not_imported(problem, tries:)
    attempts < tries && problem.passing? ? put_back(problem.message) : fail_with(problem.short)
  end

  def stored! = settle(error: nil, attempts: 0)

  # Tries again later; for what is not the document's fault
  def put_back(message = nil) = settle(error: message&.truncate(300))
  def fail_with(message)      = settle(failed_at: Time.current, error: self.class.short(message))
  def retry                   = update(failed_at: nil, error: nil, attempts: 0)

  private
    # When its source brought another text meanwhile, what became of the old one says nothing about that
    def settle(**outcome)
      db.transaction do
        lock!
        another = another_text_since?(started_at)
        update(started_at: nil, **outcome)
        another ? self.retry : self
      end
    end

    # @param began [Time, nil]
    # @return [Boolean]
    def another_text_since?(began) = !began.nil? && !versions_dataset.where { fetched_at > began }.empty?
end
