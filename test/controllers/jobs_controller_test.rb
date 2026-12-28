require "test_helper"

class JobsControllerTest < ActionDispatch::IntegrationTest
  test "the page is still being built, and says so" do
    sign_in
    get jobs_path
    assert_response :not_implemented
    assert_select "h2", "Jobs"
    assert_select "#rail-jobs[aria-current=page]"
  end
end
