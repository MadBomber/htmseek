# frozen_string_literal: true

require_relative "test_helper"
require "htmseek/drawing"

module Htmseek
  class DrawingSizeTest < Minitest::Test
    SETTINGS = { "graph_limit" => 60, "graph_most" => 500 }.freeze

    def test_what_nobody_chose_is_as_the_setting_says
      assert_equal [ 60, 28, 500 ], read.to_h.values
    end

    def test_the_start_is_never_above_the_most
      assert_equal 20, read(settings: { "graph_limit" => 60, "graph_most" => 20 }).documents
    end

    def test_what_is_chosen_has_an_end
      assert_equal [ 120, 60 ], read(documents: "120", shared: "60").then { [ it.documents, it.shared ] }
      assert_equal [ 500, 120 ], read(documents: "9999", shared: "9999").then { [ it.documents, it.shared ] }
      assert_equal 500, read(documents: "all").documents
    end

    def test_what_is_no_number_is_refused
      [ "0", "-1", "", "1.5", "many", "1234567" ].each { |text| assert_raises(Query::Malformed, text) { read(documents: text) } }
      assert_raises(Query::Malformed) { read(shared: "all") }
    end

    def test_the_choices_end_with_all_that_can_be_drawn
      { 30 => [], 31 => [ 30, 31 ], 60 => [ 30, 60 ], 483 => [ 30, 60, 120, 250, 483 ], 2_000 => [ 30, 60, 120, 250, 500 ] }.each do |total, offered|
        assert_equal offered, read.choices(total:, shared: 0)[:documents], total.to_s
      end
    end

    def test_a_number_of_ones_own_is_among_the_choices
      assert_equal [ 30, 60, 80, 120, 200 ], read(documents: "80").choices(total: 200, shared: 0)[:documents]
    end

    def test_the_choices_of_shared_things_end_where_all_are_drawn
      { 0 => [], 28 => [], 29 => [ 28, 60 ], 61 => [ 28, 60, 120 ], 900 => [ 28, 60, 120 ] }.each do |shared, offered|
        assert_equal offered, read.choices(total: 5, shared:)[:shared], shared.to_s
      end
    end

    private

    def read(settings: SETTINGS, **) = Drawing::Size.read(settings:, **)
  end
end
