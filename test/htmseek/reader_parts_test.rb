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
    company = Htmseek::Reader::Company.new(data)

    assert_equal({ 1 => 2, 2 => 1, 3 => 1 }, company.tally([ 11, 12 ]).sort.to_h)
    assert_equal [ { id: 1, name: "leukemia", type: "disease", sentences: 2 } ], company.most_named([ [ 2, 1 ], [ 1, 2 ] ], limit: 1)
  end

  def test_an_entity_that_most_articles_have_is_not_shared
    facts    = Data.define(:near) { def neighbours(_id) = near }
    likeness = Htmseek::Reader::Likeness.new(data, facts.new({ 2 => 0.5 }))

    assert_equal [ [ 2, 0.5, [] ] ], likeness.articles(data.article(1)).map { it.values_at(:id, :text, :shared) }
    assert_empty likeness.shared_entities(data.article(1))
  end

  def test_a_topic_in_a_few_words
    assert_equal({ id: 4, name: "t", size: 2 }, Htmseek::Reader::Briefs.topic(Htmseek::Dataset::Topic.new(id: 4, name: "t", article_ids: [ 1, 2 ])))
  end
end
