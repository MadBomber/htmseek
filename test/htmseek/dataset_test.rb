# frozen_string_literal: true

require_relative "test_helper"

class HtmseekDatasetTest < Minitest::Test
  def data = @data ||= HtmseekTestRows.dataset

  def test_an_article_has_what_its_propositions_have
    article = data.article(1)

    assert_equal [ 11, 12 ], article.proposition_ids
    assert_equal [ 1, 2, 3 ], article.entity_ids.sort
    assert_equal [ 1, 3 ], article.tag_ids
    assert_equal "Abstract of Trisomy and leukemia.", article.abstract
    assert_equal 2024, article.year
  end

  def test_a_merged_entity_is_the_one_it_went_into
    assert_equal "leukemia", data.entity(4).name
    assert_equal 3, data.entities.size
    assert_equal [ 1 ], data.entity(1).article_ids
    assert_equal [ 11, 12 ], data.entity(1).proposition_ids.sort
  end

  def test_a_tag_says_which_vocabulary_it_is_of
    assert_equal [ "mesh", nil ], [ data.tag(1).vocabulary, data.tag(2).vocabulary ]
    assert_equal [ true, false ], [ data.tag(1).mesh, data.tag(2).mesh ], "the old name"
    assert_equal "down syndrome", data.tag(3).label
    assert_equal [ 1, 2 ], data.tag(3).article_ids.sort
  end

  def test_article_of_takes_either_kind_of_memory
    assert_equal 2, data.article_of(21).id
    assert_equal 2, data.article_of(2).id
    assert_nil data.article_of(99)
  end

  def test_every_article_is_in_the_topic_it_names
    data.articles.each { assert_includes data.topic(it.topic).article_ids, it.id unless it.topic.negative? }
    assert_nil data.topic(-1)
    assert_nil data.topic(nil)
  end
end
