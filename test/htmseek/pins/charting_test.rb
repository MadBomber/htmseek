# frozen_string_literal: true

require_relative "pins_helper"

# Htmseek::Crew::Charting#articles_by_year, through Chart.build
class ChartingPinTest < Minitest::Test
  # 2018: knee; 2020: knee and hip, eye
  def data
    @data ||= PinWorld.dataset(articles: [ [ 1, "Knee", 2018 ], [ 2, "Knee and hip", 2020 ], [ 3, "Eye", 2020 ] ].map do |id, title, year|
      HtmseekTestRows.article(id, title, occurred_at: Time.new(year, 5, 5))
    end)
  end

  def chart(about = nil, from: data) = Htmseek::Crew::Chart.build(from, shows: "articles_by_year", about:, number: 3, by: "cataloguer")

  def rows(chart) = chart.spec[:data][:values]

  def test_all_articles_as_bars
    made = chart

    assert_equal [ 3, "cataloguer", "articles_by_year", "Articles by year", [ 1, 2, 3 ] ], made.to_h.values_at(:number, :by, :shows, :title, :article_ids)
    assert_equal "3 of 3 articles. All years: 2018: 1, 2019: 0, 2020: 2.", made.facts
    assert_equal [ { year: 2018, about: "", articles: 1, of: 1, ids: [ 1 ] }, { year: 2019, about: "", articles: 0, of: 0, ids: [] },
                  { year: 2020, about: "", articles: 2, of: 2, ids: [ 2, 3 ] } ], rows(made)
    assert_equal 200, made.spec[:height]
    assert_equal "Counted in this memory: 3 of its 3 articles.", made.caption
  end

  def test_one_subject_is_named
    made = chart("knee")

    assert_equal [ "Articles about knee by year", [ 1, 2 ], 200 ], [ made.title, made.article_ids, made.spec[:height] ]
    assert_equal "2 of 3 articles (67%) are about knee. All years: 2018: 1, 2019: 0, 2020: 1.", made.facts
  end

  def test_several_subjects_are_lines_however_they_are_joined
    [ "knee vs hip", "knee vs. hip", "knee versus hip", "knee and hip", "knee, hip", "knee;hip" ].each do |about|
      made = chart(about)

      assert_equal "Articles about knee and hip by year", made.title, about
      assert_equal %w[knee hip], made.spec.dig(:encoding, :color, :scale, :domain)
      assert_equal [ [ 1, 2 ], 220, 2 ], [ made.article_ids, made.spec[:height], made.facts.lines.size ]
    end
  end

  def test_no_more_than_three_subjects_and_none_twice
    assert_equal %w[knee hip eye], chart("knee, knee, hip, eye, and").spec.dig(:encoding, :color, :scale, :domain)
    assert_equal "Articles about knee and hip and eye by year", chart("knee, hip, eye, ear").title
  end

  def test_a_subject_without_articles_is_left_out
    assert_equal [ "Articles about knee by year", 200 ], [ chart("knee vs zebra").title, chart("knee vs zebra").spec[:height] ]
  end

  def test_nothing_to_count
    assert_nil chart("zebra")
    assert_nil chart(nil, from: PinWorld.dataset(articles: []))
    assert_nil chart(nil, from: PinWorld.dataset(articles: [ HtmseekTestRows.article(1, "Undated", occurred_at: nil) ]))
  end
end
