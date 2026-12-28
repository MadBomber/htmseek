# frozen_string_literal: true

require_relative "test_helper"

# The steps of Htmseek::Observatory::Layout, each on its own
class HtmseekLayoutPartsTest < Minitest::Test
  Layout = Htmseek::Observatory::Layout

  # The forces in one loop over all pairs, the order of the operations being the
  # one every map has been drawn with
  def looped_forces(pull, xs, ys, exaggeration)
    close = Array.new(xs.size) { [] }
    total = 0.0
    each_pair(xs.size) { |i, j| total += close[i][j] = 1.0 / (1.0 + ((xs[i] - xs[j]) * (xs[i] - xs[j])) + ((ys[i] - ys[j]) * (ys[i] - ys[j]))) }
    total *= 2
    fxs, fys = Array.new(xs.size, 0.0), Array.new(xs.size, 0.0)
    each_pair(xs.size) do |i, j|
      force  = 4 * ((exaggeration * pull[i][j]) - (close[i][j] / total)) * close[i][j]
      dx, dy = force * (xs[i] - xs[j]), force * (ys[i] - ys[j])
      fxs[i] += dx
      fys[i] += dy
      fxs[j] -= dx
      fys[j] -= dy
    end
    [ fxs, fys ]
  end

  def each_pair(size) = size.times { |i| i.times { |j| yield i, j } }

  def looped_refine(cosines, points, rounds)
    size     = points.size
    pull     = Layout.attraction(cosines)
    scale    = 1e-2 / points.map { it[0].abs }.max
    xs, ys   = points.transpose.map { |axis| axis.map { it * scale } }
    dxs, dys = Array.new(size, 0.0), Array.new(size, 0.0)
    rounds.times do |round|
      fxs, fys = looped_forces(pull, xs, ys, round < 120 ? 6.0 : 1.0)
      keep     = round < 120 ? 0.5 : 0.8
      size.times do |i|
        dxs[i] = (dxs[i] * keep) - (size * 0.35 * fxs[i])
        dys[i] = (dys[i] * keep) - (size * 0.35 * fys[i])
        xs[i] += dxs[i]
        ys[i] += dys[i]
      end
    end
    xs.zip(ys)
  end

  def cosines(size)
    random = Random.new(11)
    Layout.cosines(Array.new(size) { |i| Array.new(6) { |k| random.rand(-0.3..0.3) + (k == i % 3 ? 1 : 0) } })
  end

  # Not one bit may differ: over 600 rounds it would become another map
  def test_the_map_is_the_same_to_the_last_bit
    cosines = cosines(14)
    start   = Layout.start(cosines)

    assert_equal looped_forces(Layout.attraction(cosines), *start.transpose, 6.0), Layout.forces(Layout.attraction(cosines), *start.transpose, 6.0)
    assert_equal looped_refine(cosines, start, 600), Layout.refine(cosines, start)
  end

  def test_numbers_are_added_in_order_and_not_as_array_sum_does
    rows = [ [], [ 1e16 ], [ 1.0, -1e16 ] ]

    assert_equal [ 0.0, 1.0 ], [ Layout::Forces.in_order(rows), rows.flatten.sum ]
  end

  def test_closeness_looks_only_at_the_points_before
    rows = [ 0, 1, 2 ].map { |own| Layout::Forces.closeness([ 0.0, 1.0, 2.0 ], [ 0.0, 0.0, 0.0 ], own) }

    assert_equal [ [], [ 0.5 ], [ 0.2, 0.5 ] ], rows
  end

  def test_strengths_are_above_zero_for_a_pull_and_below_for_a_push
    pull, push = Layout::Forces.strengths([ 0.5, 0.5 ], [ 1.0, 0.0 ], 1.0, 1.0)

    assert_equal [ 1.0, -1.0 ], [ pull, push ]
  end

  def test_a_force_acts_on_both_the_other_way
    assert_equal [ -4.0, 4.0 ], Layout::Forces.along([ 0.0, 2.0 ], [ [], [ 2.0 ] ])
  end

  # ── descent ──
  def test_the_start_is_shrunk_by_its_widest_x
    assert_equal [ [ -0.01, 0.02 ], [ 0.005, 0.0 ] ], Layout::Descent.shrink([ [ -2.0, 4.0 ], [ 1.0, 0.0 ] ])
    assert_equal [ [ 0.0, 0.02 ] ], Layout::Descent.shrink([ [ 0.0, 2.0 ] ])
  end

  def test_a_step_keeps_some_of_the_last_and_goes_against_the_force
    steps = Layout::Descent.turn([ [ 1.0, 0.0 ], [ 0.0, 0.0 ] ], [ [ 0.0, 1.0 ], [ 0.0, -1.0 ] ], 0.5)

    assert_equal [ [ 0.5, -0.7 ], [ 0.0, 0.7 ] ], steps
    assert_equal [ [ 1.5, 0.3 ], [ 0.0, 0.7 ] ], Layout::Descent.move([ [ 1.0, 1.0 ], [ 0.0, 0.0 ] ], steps).map { |axis| axis.map { it.round(12) } }
  end

  # ── attraction ──
  def test_shares_have_the_wanted_entropy_and_add_up_to_one
    shares = Layout::Attraction.shares([ 0.0, 0.5, 1.0, 1.5, 2.0 ], 0, Math.log(2))

    assert_in_delta 1.0, shares.sum
    assert_in_delta Math.log(2), Layout::Attraction.entropy(shares), 1e-4
    assert_equal shares.drop(1).sort.reverse, shares.drop(1)
    assert_in_delta 0.0, shares.first
  end

  def test_the_search_for_the_sharpness_doubles_until_it_has_an_upper_bound_and_then_halves
    assert_equal [ 1.0, nil, 2.0 ], Layout::Attraction.narrow(0.0, nil, 1.0, 0.3)
    assert_equal [ 0.0, 1.0, 0.5 ], Layout::Attraction.narrow(0.0, nil, 1.0, -0.3)
    assert_equal [ 1.0, 4.0, 2.5 ], Layout::Attraction.narrow(1.0, 4.0, 1.0, 0.3)
  end

  def test_attraction_is_the_same_both_ways
    pull = Layout::Attraction.of(cosines(6))

    assert_equal pull.transpose, pull
    assert_in_delta 1.0, pull.flatten.sum
  end

  # ── main directions ──
  def test_centred_products_add_up_to_nothing
    Layout::PrincipalAxes.centre([ [ 4.0, 2.0 ], [ 2.0, 1.0 ] ]).each { assert_in_delta 0.0, it.sum }
  end

  def test_square_to_takes_off_a_direction
    assert_equal [ 0.0, 3.0 ], Layout::PrincipalAxes.square_to([ 1.0, 0.0 ], [ 2.0, 3.0 ])
    assert_equal [ 2.0, 3.0 ], Layout::PrincipalAxes.square_to(nil, [ 2.0, 3.0 ])
  end

  def test_a_matrix_of_nothing_has_no_direction
    assert_equal [ [ 0.0, 0.0 ], 0.0 ], Layout::PrincipalAxes.power([ [ 0.0, 0.0 ], [ 0.0, 0.0 ] ])
    assert_empty Layout::PrincipalAxes.start([])
  end

  # ── vectors and the picture ──
  def test_a_unit_vector_is_filled_up_to_the_width
    assert_equal [ 0.6, 0.8, 0.0 ], Layout.unit([ 3.0, 4.0 ], 3)
    assert_equal [ 0.0, 0.0 ], Layout.unit([ 0.0 ], 2)
  end

  def test_the_longer_side_of_the_picture_is_across
    assert_equal [ [ 0.0, 0.0 ], [ 1.0, 1.0 ] ], Layout.spread([ [ 0.0, 0.0 ], [ 1.0, 5.0 ] ])
    assert_equal [ [ 0.0, 1.0 ], [ 0.5, 0.5 ], [ 1.0, 0.0 ] ], Layout.spread([ [ 1.0, 0.0 ], [ 0.5, 4.0 ], [ 0.0, 8.0 ] ])
    assert_equal [ [ 0.5, 0.5 ] ], Layout.spread([ [ 3.0, 4.0 ] ])
  end

  def test_an_axis_without_width_is_in_the_middle
    assert_equal [ 0.5, 0.5 ], Layout.fill([ 2.0, 2.0 ])
  end

  def test_faithful_counts_neighbours_that_are_near_on_the_map_too
    cosines = [ [ 1.0, 0.9, 0.1 ], [ 0.9, 1.0, 0.2 ], [ 0.1, 0.2, 1.0 ] ]

    assert_in_delta 1.0, Layout.faithful(cosines, [ [ 0.0, 0.0 ], [ 0.1, 0.0 ], [ 1.0, 0.0 ] ], near: 1)
    assert_in_delta 0.0, Layout.faithful(cosines, [ [ 0.0, 0.0 ], [ 1.0, 0.0 ], [ 0.1, 0.0 ] ], near: 1)
    assert_in_delta 25.0, Layout.apart([ 0.0, 0.0 ], [ 3.0, 4.0 ])
  end

  # ── chains ──
  def alike = ->(one, other) { -(one - other).abs }

  def test_chains_are_joined_at_their_most_alike_ends
    assert_equal [ 5, 3, 2, 1 ], Layout::Chains.join([ 3, 5 ], [ 1, 2 ], &alike)
    assert_equal [ [ 1 ], [ 2 ] ], Layout::Chains.closest([ [ 1 ], [ 9 ], [ 2 ] ], &alike)
    assert_in_delta(-1.5, Layout::Chains.likeness([ 1 ], [ 2, 3 ], &alike))
    assert_empty Layout.seriate([], &alike)
  end
end
