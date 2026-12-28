# The text of a document as it was read at a time
class Version < HtmseekRecord
  many_to_one :document
  one_to_many :pieces, order: :position

  # @param text [String]
  # @return [String] the same for texts that differ in white space only
  def self.digest(text) = Digest::SHA256.hexdigest(text.squish)

  # A new text of a document. It becomes the current one when it is in the memory.
  #
  # @param document [Document]
  # @param text [String]
  # @return [Version]
  def self.receive(document, text)
    number = where(document_id: document.id).max(:number).to_i + 1
    create(document_id: document.id, number:, text:, digest: digest(text), fetched_at: Time.current)
  end

  def current? = current
end
