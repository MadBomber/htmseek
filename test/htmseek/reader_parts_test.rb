# frozen_string_literal: true

require_relative "test_helper"

# The small objects behind the drawer: tag paths, likeness, contrast, company
class TagPathTest < Minitest::Test
  Path = Htmseek::TagPath

  def test_the_levels_of_a_path
    assert_equal %w[a a:b a:b:c-d], Path.levels("a:b:c-d")
    assert_equal [ 0, 1, 3 ], [ "", "a", "a:b:c" ].map { Path.depth(it) }
    assert_equal "c d", Path.label("a:b:c-d")
    assert_equal [ "a", "c d" ], Path.in_words("a:c-d")
  end

  def test_below_is_not_the_same_as_within
    assert Path.below?("a:b", "a")
    assert Path.below?("a", "")
    refute Path.below?("a", "a")
    refute Path.below?("ab", "a")
    assert Path.within?("a", "a")
    assert Path.within?("a:b", "a")
    refute Path.within?("ab", "a")
  end

  def test_between_leaves_out_both_ends
    assert_equal %w[a:b a:b:c], Path.between("a:b:c:d", "a")
    assert_equal %w[a], Path.between("a:b", "")
    assert_empty Path.between("a:b", "a")
  end
end

class ReaderPartsTest < Minitest::Test
  def data = @data ||= HtmseekTestRows.dataset

  def test_a_name_is_tried_with_its_case_or_without
    pattern = Htmseek::Mentions.pattern([ "AS" ], [ "leukemia" ])

    assert_equal [ "AS", "Leukemia" ], "as AS Leukemia".scan(pattern)
    refute_match pattern, "non-AS"
  end

  def test_share_is_lifted_by_what_the_others_lack
    share = Htmseek::Reader::Contrast::Share

    assert_operator share.new(here: 1, there: 0, here_of: 1, there_of: 4).lift, :>, 1
    assert_in_delta 0, share.new(here: 1, there: 4, here_of: 1, there_of: 4).lift
    assert_in_delta share.new(here: 1, there: 0, here_of: 1, there_of: 1).lift, share.new(here: 1, there: 0, here_of: 1, there_of: 0).lift
  end

  def test_of_more_than_three_articles_two_must_have_a_thing
    article  = Data.define(:tag_ids)
    all      = [ [ 1, 2 ], [ 1 ], [], [], [ 2 ] ].map { article.new(it) }
    contrast = Htmseek::Reader::Contrast.new(all)

    assert_equal [ 1 ], contrast.shares(all.first(4), :tag_ids).keys
    assert_equal [ 1, 2 ], contrast.shares(all.first(3), :tag_ids).keys
  end

  def test_company_counts_the_sentences
    company = Htmseek::Reader::Company
    fern, slug = { id: 1, name: "fern", type: "plant" }, { id: 2, name: "slug", type: "pest" }

    assert_equal({ 1 => 2, 2 => 1, 3 => 1 }, company.new(data).tally([ 11, 12 ]).sort.to_h)
    assert_equal [ { type: "pest", entities: 1, sentences: 2, top: [ { **slug, sentences: 2 } ] } ], company.beside(1, { 7 => [ fern, slug ], 8 => [ fern, slug ], 9 => [ fern ] })
  end

  def test_an_entity_that_most_articles_have_is_not_shared
    lookup   = Data.define(:size)
    likeness = Htmseek::Reader::Likeness.new(data, nil, lookup.new(10))
    naming   = { 1 => [ 1, 2, 3, 4 ], 2 => [ 1, 2 ], 3 => [ 1, 2, 3 ] }

    assert_equal({ 2 => [ 2 ] }, likeness.shared_entities(data.article(1), naming))
    assert_equal({ 2 => [ 2, 3, 1 ] }, Htmseek::Reader::Likeness.new(data, nil, lookup.new(20)).shared_entities(data.article(1), naming).slice(2))
  end

  # The comparison without the index can run into HTM's time for a query
  def test_no_article_is_close_when_the_database_fails_and_the_log_is_told
    failing = Object.new
    def failing.neighbours(*) = raise(Sequel::DatabaseError, "canceling statement due to statement timeout")
    told = 0

    Htmseek::Memory::VectorIndex.stub(:tell, -> { told += 1 }) do
      assert_empty Htmseek::Reader::Likeness.new(data, failing, nil).close_articles(data.article(1))
    end
    assert_equal 1, told
  end

  def test_another_error_than_the_database_s_is_not_hidden
    broken = Object.new
    def broken.neighbours(*) = raise(ArgumentError, "a mistake of ours")

    assert_raises(ArgumentError) { Htmseek::Reader::Likeness.new(data, broken, nil).close_articles(data.article(1)) }
  end
end
