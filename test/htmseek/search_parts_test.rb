# frozen_string_literal: true

require_relative "test_helper"

# How a request is read, and what the filters offer
class SearchPartsTest < Minitest::Test
  Request = Htmseek::Search::Request
  Choices = Htmseek::Search::Choices

  def test_what_says_nothing_is_left_out_of_a_request
    assert_equal({ "q" => "x", "n" => 0, "f" => false }, Request.tidy({ "q" => " x ", "a" => " ", "b" => nil, "n" => 0, "f" => false }))
  end

  def test_a_number_that_need_not_be_text_is_no_reason_to_refuse
    assert_nil Request.check!({ "min_confidence" => 0.5 }, "x")
    assert_raises(Htmseek::Search::Refused) { Request.check!({ "branch" => 5 }, "x") }
  end

  def test_the_commonest_come_first_then_by_name
    assert_equal [ [ "b", 2 ], [ "a", 1 ], [ "c", 1 ] ], Choices.commonest(%w[c b a b])
  end

  def test_an_article_in_two_tags_of_a_branch_counts_once
    tag = Data.define(:name, :article_ids)

    assert_equal({ "a" => [ 1, 2 ], "a:b" => [ 1 ], "a:c" => [ 1, 2 ] }, Choices.upper_levels([ tag.new("a:b:x", [ 1 ]), tag.new("a:c", [ 1, 2 ]) ]))
  end
end
