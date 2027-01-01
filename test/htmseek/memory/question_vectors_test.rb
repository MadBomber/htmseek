require "test_helper"

# The model is asked once for the vector of the same words
class QuestionVectorsTest < ActiveSupport::TestCase
  Vectors = Htmseek::Memory::QuestionVectors

  setup { Vectors.clear }
  teardown { Vectors.clear }

  # @return [Array<String>] what the model was asked
  def asked(answer: ->(words) { [ words.size.to_f ] })
    asked = []
    HTM.stub(:embed_query, ->(words) { (asked << words) && answer.call(words) }) { yield }
    asked
  end

  test "the same words are asked for once, and other words again" do
    said = nil
    assert_equal %w[shade sun], asked { said = %w[shade shade sun].map { Vectors.embed_query(it) } }
    assert_equal [ [ 5.0 ], [ 5.0 ], [ 3.0 ] ], said
    assert_equal [ true, false ], %w[shade moon].map { Vectors.known?(it) }
  end

  test "another model is asked again" do
    asked { Vectors.embed_query("shade") }
    HTM::EmbeddingProfile.stub(:query_key, %w[another]) { refute Vectors.known?("shade") }
  end

  test "what is no vector, or did not come, is not kept" do
    asked(answer: ->(_) { [] }) { Vectors.embed_query("shade") }
    assert_raises(HTM::EmbeddingError) { asked(answer: ->(_) { raise HTM::EmbeddingError, "down" }) { Vectors.embed_query("shade") } }
    refute Vectors.known?("shade")
  end

  test "the ones used last are kept" do
    asked do
      Vectors::MOST.times { Vectors.embed_query("word #{it}") }
      Vectors.embed_query("word 0")
      Vectors.embed_query("one more")
    end
    assert_equal [ true, false, true ], [ "word 0", "word 1", "one more" ].map { Vectors.known?(it) }
  end

  test "a reset of the memory forgets them" do
    asked { Vectors.embed_query("shade") }
    Htmseek::Memory.reset!
    refute Vectors.known?("shade")
  end
end
