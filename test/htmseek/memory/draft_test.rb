# frozen_string_literal: true

require "test_helper"

class DraftTest < ActiveSupport::TestCase
  def whole(title, text) = Htmseek::Memory::Draft.titled(title, text)

  test "a title that the text begins with is not put before it again" do
    assert_equal "Ann", whole("Ann", "Ann")
    assert_equal "Ann\nA report", whole("Ann", "Ann\nA report")
    assert_equal "Ann wrote this.", whole("Ann", "Ann wrote this.")
    assert_equal "Ferns (all) grow.", whole("Ferns (all)", "Ferns (all) grow.")
  end

  test "a title that only begins a word, or is cut with a sign, is put before the text" do
    assert_equal "Ann\n\nAnnual report", whole("Ann", "Annual report")
    assert_equal "Ren\n\nRené wrote", whole("Ren", "René wrote")
    assert_equal "Ferns like…\n\nFerns like shade.", whole("Ferns like…", "Ferns like shade.")
  end
end
