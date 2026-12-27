# Stands in for the models a search asks: one makes a vector of the question,
# one reads it for tags. Both go by the words, so the same question always
# finds the same, and near what it would find.
class FakeModels
  # @param fixture [MemoryFixture]
  def initialize(fixture)
    @nodes = fixture.rows(:nodes).map { [ words(it["content"]), it["embedding"] ] }
    @tags  = fixture.rows(:tags).map { it["name"] }
  end

  # Uses them for all that HTM asks while the block runs
  #
  # @param broken [Array<Symbol>] :embedding and :tag do not answer
  def during(config = HTM.config, broken: [])
    before = [ config.embedding_generator, config.tag_extractor ]
    config.embedding_generator = ->(text) { broken.include?(:embedding) ? raise("refused") : embedding(text) }
    config.tag_extractor       = ->(text, _known) { broken.include?(:tag) ? raise("refused") : tags(text) }
    yield
  ensure
    config.embedding_generator, config.tag_extractor = before
    [ HTM::EmbeddingService, HTM::TagService ].each(&:reset_circuit_breaker!)
  end

  # @return [Array<Float>] of the memory that shares most of its words with the text
  def embedding(text)
    asked = words(text)
    best  = @nodes.each_with_index.max_by { |(own, _), at| [ (own & asked).size.fdiv(Math.sqrt(own.size)), -at ] }.first
    best.last.unpack1("m0").unpack("c*").map { it / 127.0 }
  end

  # @return [Array<String>] tags whose last part is in the text
  def tags(text)
    asked = words(text)
    @tags.select { |name| (words(name.split(":").last) - asked).empty? }.first(3)
  end

  private
    def words(text) = text.downcase.scan(/[[:alnum:]]+/).uniq
end
