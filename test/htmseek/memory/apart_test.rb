require "test_helper"
require "support/free_tags"

# HTM and its robots leave the tags alone that came with the documents
class ApartTest < ActiveSupport::TestCase
  include FreeTagging

  Curator = HTM::Robots::Teams::TagCurator

  setup do
    tag_book(:one, "garden/plant", "garden/plants")
    read
    @node = book("one").node_id
    @collection.within { HTM::Models::NodeTag.link_names(node_id: @node, names: %w[garden:plant garden:plants]) }
  end

  test "the model is shown its own tags only, and as many as before" do
    names = (1..150).map { "own:labels:new-#{it}" }
    @collection.within do
      HTM.db[:tags].import(%i[name namespace created_at], names.map { [ it, @collection.namespace, Time.now + 60 ] })
      assert_equal %w[garden:plant garden:plants], HTM::TagUsage.sample_names.sort
      assert_equal %w[garden:plant garden:plants], HTM::TagUsage.sample_names(limit: 2, max_share: 1.0).sort
    end
  end

  test "nor does a question show them" do
    popular = Htmseek::Memory.with(namespace: @collection.namespace) { |htm| htm.long_term_memory.popular_tags(limit: 100) }
    assert_equal %w[garden:plant garden:plants], popular.map { it[:name] }.sort
  end

  test "a model makes none among them, alone or for several texts" do
    said = [ "own:labels:invented", "garden:spade", "own:labels" ]
    assert_equal %w[garden:spade], HTM::TagService.validate_and_filter_tags(said)

    before = HTM.config.tag_extractor
    HTM.config.tag_extractor = ->(_text, _known) { said }
    @collection.within do
      HTM::EnrichmentStamp.clear([ @node ], HTM::EnrichmentStamp::TAGS)
      HTM::Jobs::GenerateTagsJob.perform(node_id: @node)
    end
    assert_equal %w[garden:plant garden:plants garden:spade own:labels:garden:plant own:labels:garden:plants], tags_on(@node)
  ensure
    HTM.config.tag_extractor = before
  end

  test "the tag curator has no case with one of them" do
    cases = @collection.within { Curator.new.pending(50_000) }
    assert_equal [ %w[garden:plant garden:plants] ], cases.map { it.values_at(:a, :b).sort }
  end

  test "a merge that touches one is refused, also of the level above all of them" do
    pairs = [ %w[own:labels:garden:plants own:labels:garden:plant], %w[garden:plant own:labels:garden:plant], %w[own:labels:garden:plant garden:plant], %w[own garden:plant] ]
    pairs.each do |from, into|
      kind  = Htmseek::Caretakers::Kinds.of("tag_curator", { a: from, b: into })
      error = assert_raises(ArgumentError) { Htmseek::Caretakers::Bounds.check!(kind, :merge_tags, { from:, into: }) }
      assert_match(/comes with the documents/, error.message)
    end
    kind = Htmseek::Caretakers::Kinds.of("tag_curator", { a: "garden:plants", b: "garden:plant" })
    assert_nil Htmseek::Caretakers::Bounds.check!(kind, :merge_tags, { from: "garden:plants", into: "garden:plant" })
  end

  test "without an open vocabulary HTM's own queries are asked" do
    Htmseek::FreeTags.stub(:vocabularies, []) do
      @collection.within do
        assert_includes HTM::TagUsage.sample_names, "own:labels:garden:plant"
        assert_operator Curator.new.pending(50_000).size, :>, 1
      end
    end
  end
end
