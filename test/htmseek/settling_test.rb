# frozen_string_literal: true

require_relative "test_helper"

# One round of the Louvain method. test/htmseek/pins/clusters_test.rb has whole rounds
class HtmseekSettlingTest < Minitest::Test
  Network = Htmseek::Clusters::Settling::Network

  def settling(size, edges, resolution = 1.0) = Htmseek::Clusters::Settling.new(Network.of(size, edges), resolution)

  def test_a_network_knows_its_ties_from_both_ends
    network = Network.of(3, [ [ 0, 1, 2.0 ], [ 1, 1, 0.5 ] ])

    assert_equal [ 2.0, 3.0, 0.0 ], network.degree
    assert_equal [ { 1 => 2.0 }, { 0 => 2.0 }, {} ], network.beside
    assert_in_delta 5.0, network.double
  end

  def test_a_member_moves_to_the_group_it_is_tied_to_and_then_stays
    pair = settling(2, [ [ 0, 1, 1.0 ] ])

    assert pair.move(0)
    refute pair.move(1)
    assert_equal [ 1, 1 ], pair.call
  end

  def test_a_pass_says_whether_anyone_moved
    pair = settling(2, [ [ 0, 1, 1.0 ] ])

    assert pair.pass
    refute pair.pass
    refute settling(2, [ [ 0, 1, 1.0 ] ], 100.0).pass, "too high a resolution for any move"
  end
end
