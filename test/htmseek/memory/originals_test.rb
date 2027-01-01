# frozen_string_literal: true

require "test_helper"

class OriginalsTest < ActiveSupport::TestCase
  Originals = Htmseek::Memory::Originals
  Piece     = Struct.new(:content, :metadata)

  def joined(*pieces) = Originals.joined(pieces.map { |text, cursor| Piece.new(text, cursor && { "cursor" => cursor }) })

  test "a title is the first line, and a long one ends with a word" do
    assert_equal "Beds", Originals.title("\n## Beds\n\nFerns.")
    assert_equal "#fern is a tag", Originals.title("#fern is a tag")
    assert_equal "a" * 80, Originals.title("a" * 100)
    long = "Ferns like shade and water " * 5
    assert_equal "Ferns like shade and water Ferns like shade and water Ferns like shade and water", Originals.title(long)
  end

  test "pieces are put together as they were in the file" do
    assert_equal "One two. Three.", joined([ "One two.", 0 ], [ "two. Three.", 4 ]), "what is in both comes once"
    assert_equal "One\nTwo", joined([ "One", 0 ], [ "Two", 4 ])
    assert_equal "One\n\nTwo", joined([ "One", 0 ], [ "Two", 5 ])
    assert_equal "OneTwo", joined([ "One", 0 ], [ "Two", 3 ])
    assert_equal "One\n\nTwo", joined([ "One", nil ], [ "Two", 5 ]), "HTM does not say where"
  end
end
