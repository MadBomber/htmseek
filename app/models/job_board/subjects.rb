# What jobs are about, for a page of them at once: the documents that memories belong to, documents, and
# the sources of readings. What is gone since is left out.
class JobBoard::Subjects
  # place: the number that the views know the document by; nil: it is not in the memory
  Subject = Data.define(:name, :collection, :document, :source, :place) do
    def initialize(name:, collection:, document: nil, source: nil, place: nil) = super
  end

  # @param abouts [Array<Hash{String => Array<Integer>}>] as in Run
  def initialize(abouts) = @abouts = abouts

  # @param about [Hash{String => Array<Integer>}] one of them
  # @return [Array<Subject>]
  def of(about)
    nodes, papers, readings = about.values_at("nodes", "documents", "readings").map(&:to_a)
    papers |= owners.values_at(*nodes).flatten.compact # a memory may belong to several
    [ *documents.values_at(*papers), *sources.values_at(*readings) ].compact.uniq
  end

  private
    # @param kind [String]
    # @return [Array<Integer>] of all of them
    def numbers(kind) = @abouts.flat_map { it[kind].to_a }.uniq

    # @return [Hash{Integer => Array<Integer>}] memory => its documents
    def owners = @owners ||= Pipeline::Memories.owners(numbers("nodes"))

    # @return [Hash{Integer => Subject}]
    def documents
      @documents ||= begin
        rows   = Document.where(id: numbers("documents") | owners.values.flatten).eager(:collection).as_hash(:id)
        stored = Document.where(id: rows.keys).live.stored.select_map(:id)
        rows.to_h { |id, document| [ id, Subject.new(name: document.title, collection: document.collection, document:, place: ([ id ] & stored).first) ] }
      end
    end

    # @return [Hash{Integer => Subject}] reading => its source
    def sources
      @sources ||= Reading.where(id: numbers("readings")).eager(source: :collection).all.to_h { [ it.id, it.source ] }
                          .transform_values { |source| Subject.new(name: source.name, collection: source.collection, source:) }
    end
end
