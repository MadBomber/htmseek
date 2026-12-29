require "test_helper"
require "support/accepts_a_query"

# That the contract of an engine finds what is wrong: the items of the tests' shelf answer whatever the query is
class EngineContractTest < ActionDispatch::IntegrationTest
  include AcceptsAQuery

  accepts_a_query "/api/x/shelf/items"

  # Its tests are tried here, and are not tests of this class
  PROMISES = instance_methods(false).grep(/\Atest_/).each do |name|
    alias_method name.to_s.sub("test_", "promise_"), name
    remove_method name
  end

  def kept?(promise)
    send(promise.to_s.sub("test_", "promise_"))
    true
  rescue Minitest::Assertion, StandardError
    false
  end

  test "the contract has a promise for all that an endpoint owes" do
    assert_equal 8, PROMISES.size
  end

  PROMISES.each do |promise|
    test "an endpoint that knows no query breaks: #{promise.to_s.split("items_").last}" do
      assert_not kept?(promise)
    end
  end
end
