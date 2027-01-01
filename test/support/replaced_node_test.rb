# frozen_string_literal: true

require "test_helper"
require_relative "replaced_node"

class ReplacedNodeTest < ActiveSupport::TestCase
  Errors = Selenium::WebDriver::Error

  # What Chrome answered when a test failed by it
  GONE = 'unknown error: unhandled inspector error: {"code":-32000,"message":"Node with given id does not belong to the document"}'

  def answer(message) = Selenium::WebDriver::Remote::Response.new(500, "value" => { "error" => "unknown error", "message" => message, "stacktrace" => "" })

  test "a part of the page that was replaced is a stale one, so Capybara looks again" do
    error = assert_raises(Errors::StaleElementReferenceError) { answer(GONE) }

    assert_includes error.message, GONE
  end

  test "any other unknown error stays one" do
    assert_raises(Errors::UnknownError) { answer("unknown error: cannot determine loading status") }
  end

  test "an answer without an error has none" do
    assert_nil ReplacedNode.named(nil)
    assert_nil Selenium::WebDriver::Remote::Response.new(200, "value" => 1).error
  end
end
