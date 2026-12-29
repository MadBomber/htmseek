# frozen_string_literal: true

require_relative "pins/pins_helper"

# The parts a chart of Htmseek::Crew is made of
class CrewChartPartsTest < Minitest::Test
  include PinWorld

  Crew = Htmseek::Crew

  Article = Data.define(:id, :year)

  def timeline(name, *years, per_year: { 2016 => 2, 2017 => 2, 2018 => 2, 2019 => 2 })
    Crew::Timeline.new(name, years.each_with_index.map { |year, i| Article.new(i + 1, year) }, per_year, 9)
  end

  def test_a_span_of_years
    span = Crew::Span.over([ { year: 2016, articles: 1, of: 2 }, { year: 2017, articles: 0, of: 1 } ])

    assert_equal [ "2016 to 2017", 1, 3, 33 ], [ span.years, span.number, span.of, span.share ]
    assert_equal "33% (1 of the 3 articles of 2016 to 2017)", span.told("articles of")
    assert_equal 0, Crew::Span.share(0, 0)
  end

  def test_a_timeline_has_a_row_for_each_year
    rows = timeline("knee", 2017, 2017).rows

    assert_equal [ 0, 2, 0, 0 ], rows.map { it[:articles] }
    assert_equal({ year: 2017, about: "knee", articles: 2, of: 2, ids: [ 1, 2 ] }, rows[1])
  end

  def test_the_course_of_a_share
    assert_equal [ "rose", "fell", "stayed about the same", "stayed about the same" ], [ 3, -3, 2, -2 ].map { Crew::Timeline.course(it) }
  end

  def test_a_trend_needs_four_years
    one = timeline("knee", 2018, 2019)

    assert_equal "Change: the share of articles about knee rose, from 0% (0 of the 4 articles of 2016 to 2017) to 50% (2 of the 4 of 2018 to 2019).", one.trend(one.rows)
    assert_nil one.trend(one.rows.first(3))
    assert_equal "2016 to 2017: 0 articles. 2018 to 2019: 2 articles.", timeline("", 2018, 2019).then { it.trend(it.rows) }
  end

  def test_the_most_and_the_fewest_in_a_year
    one = timeline("knee", 2018, 2019)

    assert_equal "Most in one year: 1, in 2018 and 2019. Fewest: 0, in 2016 and 2017.", one.extremes(one.rows)
    assert_nil timeline("knee", 2016, 2017, 2018, 2019).then { it.extremes(it.rows) }
    assert_equal "2 of 9 articles (22%) are about knee.", one.size
  end

  def test_the_subjects_of_a_comparison
    assert_equal %w[knee hip eye], Crew::Comparison.subjects("knee vs hip, eye; ear")
    assert_equal [ "" ], Crew::Comparison.subjects("")
  end

  def test_a_comparison_leaves_out_who_has_no_articles
    all      = [ Article.new(1, 2016), Article.new(2, nil) ]
    compared = Crew::Comparison.of("knee vs hip", all) { it == "knee" ? all : [] }

    assert_equal [ %w[knee], [ 1, 2 ], "Articles about knee by year" ], [ compared.names, compared.article_ids, compared.title ]
    assert_predicate Crew::Comparison.of("knee", [ all.last ]) { all }, :empty?
  end

  def list(size) = Crew::Ranking.new(what: "Journals", all: (1..size).map { { name: "j#{it}", articles: 20 - it, ids: [] } })

  def test_a_list_that_is_shown_whole_leaves_nothing_out
    assert_equal({ which: "all journals", rest: nil, note: nil }, list(2).scope)
    assert_equal "Here, all journals, with the number of articles: j1 (19), j2 (18).", list(2).facts("Here")
  end

  def test_a_long_list_says_what_is_left_out
    assert_equal({ which: "the 12 of 14 journals that are in the most articles", note: "The 12 in the most articles, of 14.",
                   rest: " The other 2 are in 7 or fewer each and not shown." }, list(14).scope)
  end

  def test_a_choice_that_is_none
    error = assert_raises(ArgumentError) { Crew::Chart.must_be_one_of!(%w[a b], "chart", "c") }

    assert_equal 'There is no chart "c". Choose one of: a, b.', error.message
    assert_nil Crew::Chart.must_be_one_of!(%w[a b], "chart", "a")
  end

  def test_two_charts_with_the_same_words_are_alike
    one = Crew::Chart.new(number: 1, by: "a", shows: "x", title: "T", caption: "", facts: "F", spec: {}, article_ids: [])

    assert one.like?(one.with(number: 2, by: "b"))
    refute one.like?(one.with(facts: "G"))
  end

  def test_what_an_article_counts_for
    data     = PinWorld.dataset(articles: [ 1 ], tags: [ tag(1, "a:knee"), tag(2, "a:hip"), tag(3, "a:eye", mesh: false) ], taggings: { 1 => [ 1, 2, 3 ] })
    charting = Crew::Charting.new(data, Crew::Order.new(about: "knee", type: nil, number: 1, by: "analyst", query: ""))
    article  = data.articles.first

    assert_equal %w[hip], charting.send(:terms_of, article)
    assert_equal [ { name: "x", articles: 1, ids: [ 1 ] } ], Crew::Charting.new(data, Crew::Order.new(about: "", type: nil, number: 1, by: "analyst", query: "")).send(:tally) { [ "x", nil ] }
  end

  def test_the_tooltip_and_the_colors
    assert_equal %w[Name Articles], Crew::Vega.bar_tooltip([ { name: "a" } ]).map { it[:title] }
    assert_equal %w[Name Type Articles], Crew::Vega.bar_tooltip([ { name: "a", type: "b" } ]).map { it[:title] }
    assert_equal %w[token:c1 token:c2], Crew::Vega.line_colors(%w[a b]).dig(:scale, :range)
  end
end
