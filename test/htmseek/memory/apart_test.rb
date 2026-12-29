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

  # As the jobs do it, so that it is noticed when they ask HTM for the examples in another way
  test "what the extractor is given has none of them, for one text and for several" do
    shown     = []
    extractor = ->(_text, known) { shown << known and [ "garden:spade" ] }
    extractor.define_singleton_method(:batch) { |texts, known| shown << known and texts.map { [ "garden:spade" ] } }
    other = @collection.within { HTM.db[:nodes].insert(content: "Spades are for gardens.", content_hash: SecureRandom.hex, namespace: @collection.namespace) }
    with_extractor(extractor) do
      HTM::Jobs::GenerateTagsJob.perform(node_id: @node)
      HTM::EnrichmentStamp.clear([ @node, other ], HTM::EnrichmentStamp::TAGS)
      HTM::Jobs::GenerateTagsBatchJob.perform(node_ids: [ @node, other ])
    end
    assert_equal 2, shown.size
    assert_equal [ %w[garden:plant garden:plants], %w[garden:plant garden:plants garden:spade] ], shown.map(&:sort)
  end

  # Two methods of lib/htmseek/memory/apart.rb repeat a query of HTM. When this fails, HTM has changed it: compare
  # the method in HTM with the copy, bring over what changed, and write the new digest here.
  COPIED = {
    Htmseek::Memory::Apart::Examples => [ HTM::TagUsage.singleton_class, :sample_names, "1c648ed58a63be77" ],
    Htmseek::Memory::Apart::Pairs    => [ Curator, :similar_pairs, "8e2a0e4c8aaced77" ]
  }.freeze

  test "what is repeated of HTM is as it was when it was copied" do
    COPIED.each do |copy, (owner, name, digest)|
      own = owner.instance_method(name)
      assert_equal copy, own.owner
      file, line = own.super_method.source_location
      assert_equal digest, digest_of(file, line), "HTM has another #{name} now (#{file}:#{line}). Compare it with #{copy}, and then write its digest here."
    end
  end

  test "the archivist groups by the model's tags only, and names no other" do
    @collection.within do
      HTM::Models::Node.where(id: @node).update(last_accessed: Time.now - 10.years, access_count: 0, restated_count: 1, source_id: nil)
      other = HTM.db[:nodes].insert(content: "Only that.", content_hash: SecureRandom.hex, namespace: @collection.namespace, last_accessed: Time.now - 10.years)
      HTM::Models::NodeTag.link_names(node_id: other, names: %w[own:labels:garden:plant])
      assert_equal [ { tag: "garden:plants", node_ids: [ @node ] } ], HTM::Robots::Teams::Archivist.new.send(:cold_groups)
    end
  end

  test "a digest has none of them, as no document would take it away again" do
    @collection.within do
      htm = Htmseek::Memory.with(namespace: @collection.namespace) { it }
      nodes = HTM::Models::Node.where(id: @node).all
      given = nil
      htm.stub(:remember, ->(_text, tags:, **) { given = tags and @node }) { HTM::Robots::Actions.send(:remember_digest, htm, nodes, "In short.", 0.9) }
      assert_equal %w[garden:plant garden:plants], given.sort
    end
  end

  test "nor does a question show them" do
    popular = Htmseek::Memory.with(namespace: @collection.namespace) { |htm| htm.long_term_memory.popular_tags(limit: 100) }
    assert_equal %w[garden:plant garden:plants], popular.map { it[:name] }.sort
  end

  test "a model makes none among them, alone or for several texts" do
    said = [ "own:labels:invented", "garden:spade", "own:labels" ]
    assert_equal %w[garden:spade], @collection.within { HTM::TagService.validate_and_filter_tags(said) }

    with_extractor(->(_text, _known) { said }) { HTM::Jobs::GenerateTagsJob.perform(node_id: @node) }
    assert_equal %w[garden:plant garden:plants garden:spade own:labels:garden:plant own:labels:garden:plants], tags_on(@node)
  end

  test "an HTM that no longer has what is gone before is refused at once, by name" do
    apart = Htmseek::Memory::Apart
    error = assert_raises(RuntimeError) { apart.before(Class.new, apart::Digests) }
    assert_match(/shared_tags/, error.message)
    assert_match(/HTM/, error.message)

    assert_equal 6, apart::PLACES.size
    apart::PLACES.each { |own, target| assert_empty apart.lost(target, own), own.name }
  end

  test "the tag curator has no case with one of them" do
    cases = @collection.within { Curator.new.pending(50_000) }
    assert_equal [ %w[garden:plant garden:plants] ], cases.map { it.values_at(:a, :b).sort }
  end

  test "a merge that touches one is refused, also of the level above all of them" do
    pairs = [ %w[own:labels:garden:plants own:labels:garden:plant], %w[garden:plant own:labels:garden:plant], %w[own:labels:garden:plant garden:plant], %w[own garden:plant] ]
    pairs.each do |from, into|
      kind  = Htmseek::Caretakers::Kinds.of("tag_curator", { a: from, b: into })
      error = assert_raises(ArgumentError) { @collection.within { Htmseek::Caretakers::Bounds.check!(kind, :merge_tags, { from:, into: }) } }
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

  private
    # Runs the block in the collection, with this in place of the model
    def with_extractor(extractor)
      before = HTM.config.tag_extractor
      HTM.config.tag_extractor = extractor
      @collection.within do
        HTM::EnrichmentStamp.clear([ @node ], HTM::EnrichmentStamp::TAGS)
        yield
      end
    ensure
      HTM.config.tag_extractor = before
    end

    # @return [String] of the lines from def to the end that stands below it
    def digest_of(file, line)
      lines = File.readlines(file).drop(line - 1)
      last  = "#{lines.first[/\A */]}end\n"
      Digest::SHA256.hexdigest(lines.take(lines.index(last) + 1).join)[0, 16]
    end
end
