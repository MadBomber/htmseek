require "test_helper"
require "rake"

# bin/rails htmseek:account, and who it makes an administrator
class AccountTaskTest < ActiveSupport::TestCase
  EMAIL = "new@example.org"

  setup { Rails.application.load_tasks unless Rake::Task.task_defined?("htmseek:account") }

  def account(admin = nil, password: "long enough")
    given  = { "EMAIL" => EMAIL, "PASSWORD" => password, "ADMIN" => admin }
    before = given.keys.to_h { [ it, ENV[it] ] }
    ENV.update(given)
    Rake::Task["htmseek:account"].tap(&:reenable)
    capture_io { Rake::Task["htmseek:account"].invoke }.first
  ensure
    ENV.update(before)
  end

  def user = User.find_by(email_address: EMAIL)

  test "a new account is an administrator unless it says no" do
    assert_match(/#{EMAIL} can sign in, as an administrator/, account)
    assert_predicate user, :admin?
    user.destroy!
    assert_match(/not an administrator/, account("no"))
    assert_not user.admin?
  end

  test "without ADMIN the role stays, yes and no change it" do
    account("no")
    assert_match(/not an administrator/, account(password: "another long one"))
    assert_not user.admin?
    account("YES")
    assert_predicate user, :admin?
    account("")
    assert_predicate user, :admin?
  end

  test "anything else stops it and changes nothing" do
    account
    digest = user.password_digest
    %w[true 1 nope].each do |odd|
      message = assert_raises(SystemExit) { account(odd, password: "another long one") }.message # what it says is caught in #account
      assert_equal "ADMIN is yes or no, not #{odd.inspect}. Nothing was changed.", message
    end
    assert_predicate user, :admin?
    assert_equal digest, user.password_digest
  end
end
