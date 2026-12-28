# The text of a document as it was read at a time
class Version < HtmseekRecord
  many_to_one :document
  one_to_many :pieces, order: :position

  dataset_module do
    # Those that wait to be the current one: a later one is not yet
    def ahead
      newest = Version.where(current: true).select(:document_id, Sequel[:number].as(:current_number))
      waiting = where(current: false).from_self(alias: :waiting).left_join(newest.as(:newest), document_id: :document_id)
      waiting.where { number >= Sequel.function(:coalesce, :current_number, 0) }.select_all(:waiting).from_self(alias: :htmseek_versions)
    end
  end

  # @param text [String]
  # @return [String] the same for texts that differ in white space only
  def self.digest(text) = Digest::SHA256.hexdigest(text.squish)

  # A new text of a document. It becomes the current one when it is in the memory.
  #
  # @param document [Document]
  # @param text [String]
  # @param more [Hash] replaces: true - those before it go when it is the current one
  # @return [Version]
  def self.receive(document, text, **more)
    document_id = document.id
    number      = where(document_id:).max(:number).to_i + 1
    create(document_id:, number:, text:, digest: digest(text), **more, fetched_at: Time.current)
  end

  # Removes the versions that the current one, or one before it, came to replace
  #
  # @param document_id [Integer]
  # @return [Integer] how many
  def self.clear_replaced(document_id)
    all  = where(document_id:)
    last = all.where(replaces: true).where { number <= all.where(current: true).select(:number) }.max(:number)
    last ? all.where { number < last }.delete : 0
  end

  def current? = current

  # The one that is remembered, in the place of another, whatever it was when it was read
  def current!
    self.class.where(document_id:, current: true).exclude(id:).update(current: false)
    this.update(current: true)
    refresh
  end
end
