# Puts one document into the memory. From then on it is found by its words; what
# the models make of it are jobs of their own, which are asked for here.
class DocumentImport
  attr_reader :document, :collection

  def initialize(document)
    @document   = document
    @collection = document.collection
  end

  # Does what is not done yet, so it can be run again after an interruption. Not within a
  # transaction: the queue is another database, and the jobs look for what is stored.
  #
  # @return [Array<Integer>] the document's memories
  # @raise [StandardError]
  def call
    version = document.versions_dataset.order(:number).last
    collection.within do
      Htmseek::Memory::Store.new(collection).store(document, version).tap { Htmseek::Memory::Steps.ask(it) }
    end
  end
end
