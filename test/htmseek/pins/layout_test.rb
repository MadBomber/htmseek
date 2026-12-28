# frozen_string_literal: true

require_relative "pins_helper"
require "minitest/mock"

# Htmseek::Observatory::Layout.forces and .refine
class LayoutPinTest < Minitest::Test
  Layout = Htmseek::Observatory::Layout

  XS = [ 0.0, 1.0, -0.5, 0.25 ].freeze
  YS = [ 0.0, 0.5, 2.0, -1.0 ].freeze
  PULL = [ [ 1e-12, 0.2, 0.05, 0.05 ], [ 0.2, 1e-12, 0.03, 0.02 ], [ 0.05, 0.03, 1e-12, 0.05 ], [ 0.05, 0.02, 0.05, 1e-12 ] ].freeze

  # The gradient of t-SNE, written the plain way:
  # sum over j of 4 (ex p - q / total) q (x_i - x_j), q = 1 / (1 + distance squared)
  def plain_forces(pull, xs, ys, exaggeration)
    q     = ->(i, j) { i == j ? 0.0 : 1.0 / (1.0 + ((xs[i] - xs[j])**2) + ((ys[i] - ys[j])**2)) }
    all   = xs.each_index.to_a
    total = all.product(all).sum { |i, j| q.(i, j) }
    [ xs, ys ].map do |axis|
      all.map { |i| all.sum { |j| 4 * ((exaggeration * pull[i][j]) - (q.(i, j) / total)) * q.(i, j) * (axis[i] - axis[j]) } }
    end
  end

  def assert_close(expected, actual, delta = 1e-9)
    assert_equal expected.map(&:size), actual.map(&:size)
    expected.flatten.zip(actual.flatten).each { |one, other| assert_in_delta one, other, delta }
  end

  def test_forces_pull_and_push_each_pair_by_the_same_amount
    [ 1.0, 6.0 ].each do |exaggeration|
      found = Layout.forces(PULL, XS, YS, exaggeration)

      assert_close plain_forces(PULL, XS, YS, exaggeration), found
      found.each { assert_in_delta 0.0, it.sum, 1e-12 }
    end
  end

  def test_forces_leave_their_arguments_alone
    xs, ys = XS.dup, YS.dup
    Layout.forces(PULL, xs, ys, 6.0)

    assert_equal [ XS, YS ], [ xs, ys ]
  end

  COSINES = Array.new(5) { |i| Array.new(5) { |j| i == j ? 1.0 : 1.0 - (0.1 * (i - j).abs) - (0.01 * (i + j)) } }.freeze
  START   = [ [ 2.0, 0.0 ], [ 1.0, 1.0 ], [ 0.0, -1.0 ], [ -1.0, 0.5 ], [ -4.0, 0.0 ] ].freeze

  # Gradient descent with momentum: exaggeration and less momentum for the first 120 rounds
  def plain_refine(cosines, start, rounds)
    pull  = Layout.attraction(cosines)
    scale = 1e-2 / start.map { it[0].abs }.max
    at    = start.transpose.map { |axis| axis.map { it * scale } }
    step  = at.map { |axis| axis.map { 0.0 } }
    rounds.times do |round|
      force = plain_forces(pull, *at, round < 120 ? 6.0 : 1.0)
      step  = step.zip(force).map { |was, now| was.zip(now).map { |d, f| (d * (round < 120 ? 0.5 : 0.8)) - (start.size * 0.35 * f) } }
      at    = at.zip(step).map { |was, by| was.zip(by).map(&:sum) }
    end
    at.transpose
  end

  # Only short runs are compared: over many rounds the rounding of another order
  # of sums grows until the two have nothing in common
  def test_refine_descends_from_the_scaled_start
    [ 1, 3, 10 ].each do |rounds|
      assert_close plain_refine(COSINES, START, rounds), Layout.refine(COSINES, START, rounds:)
    end
  end

  # With a force of 1 everywhere the path follows from the pace alone
  def test_refine_exaggerates_and_damps_more_in_the_first_120_rounds
    asked = []
    force = ->(_pull, xs, _ys, exaggeration) { (asked << exaggeration) && [ Array.new(xs.size, 1.0), Array.new(xs.size, 0.0) ] }
    found = Layout.stub(:forces, force) { Layout.refine(COSINES, START, rounds: 122) }

    step, moved = 0.0, 0.0
    122.times { |round| moved += (step = (step * (round < 120 ? 0.5 : 0.8)) - (START.size * 0.35)) }

    assert_equal ([ 6.0 ] * 120) + [ 1.0, 1.0 ], asked
    assert_close START.map { |x, y| [ (x * 0.0025) + moved, y * 0.0025 ] }, found
  end

  def test_refine_without_rounds_only_scales
    assert_close START.map { |x, y| [ x * 0.0025, y * 0.0025 ] }, Layout.refine(COSINES, START, rounds: 0)
  end

  def test_a_start_with_every_x_at_zero_is_scaled_as_if_the_widest_were_one
    start = [ [ 0.0, 1.0 ], [ 0.0, 2.0 ], [ 0.0, 3.0 ], [ 0.0, 4.0 ], [ 0.0, 5.0 ] ]

    assert_close start.map { |x, y| [ x, y * 0.01 ] }, Layout.refine(COSINES, start, rounds: 0)
  end

  def test_fewer_than_five_points_stay_where_they_are
    start = START.first(4)

    assert_same start, Layout.refine(COSINES, start)
  end
end
