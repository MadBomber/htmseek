# frozen_string_literal: true

require_relative "test_helper"
require_relative "../../lib/htmseek/one_zone"
require "tmpdir"

class OneZoneTest < Minitest::Test
  def in_folder = Dir.mktmpdir { |folder| yield ->(*zone) { Htmseek::OneZone.new(folder, zone:) } }

  def test_the_same_zone_is_nothing_to_say
    in_folder do |at|
      assert_nil at.(-21_600, -18_000).check("web")
      assert_nil at.(-21_600, -18_000).check("jobs")
    end
  end

  def test_two_zones_are_said_until_one_is_changed
    in_folder do |at|
      at.(-21_600, -18_000).check("web")

      assert_match(/of jobs is not that of web/, at.(0, 0).check("jobs"))
      assert_nil at.(-21_600, -18_000).check("jobs")
    end
  end

  def test_its_own_former_zone_does_not_count
    in_folder do |at|
      at.(0, 0).check("web")

      assert_nil at.(3_600, 7_200).check("web")
    end
  end

  def test_here = assert_equal([ Time.new(2_026, 1, 1).utc_offset, Time.new(2_026, 7, 1).utc_offset ], Htmseek::OneZone.here(2_026))
end
