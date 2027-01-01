require "test_helper"
require "rake"

# The tasks that change what a test run reads, called while one is under way: this one
class BesideTestsTest < ActiveSupport::TestCase
  # Of the service name, whose lock the run has: a worker's own memory is another
  MEMORY  = ENV.fetch("HTM_DATABASE__URL")
  REFUSED = /\AAnother test run \(process \d+\) uses (this checkout|the database \w+)\..*\nNothing was changed\./

  setup { Rails.application.load_tasks unless Rake::Task.task_defined?("htmseek:database") }

  # @param env [Hash{String => String, nil}] what the task finds in its environment
  # @return [String] what it said as it ended, or "" when it did its work
  def said(name, environment: "test", **env)
    given  = { "HTM_DATABASE__URL" => MEMORY, "SKIP_TEST_DATABASE" => nil, "DATABASE_URL" => nil, **env.transform_keys(&:to_s) }
    before = given.keys.to_h { [ it, ENV[it] ] }
    ENV.update(given)
    capture_io do
      Rails.stub(:env, environment.inquiry) { Rake::Task[name].execute }
    rescue SystemExit => e
      assert_equal 1, e.status
    end.last
  ensure
    ENV.update(before)
  end

  # @return [Integer] how often the block had Rails prepare the files, which it does not do here
  def prepared(&)
    times = 0
    ActiveRecord::Tasks::DatabaseTasks.stub(:prepare_all, -> { times += 1 }, &)
    times
  end

  test "the tests' files are not touched beside a test run" do
    assert_equal 0, prepared { assert_match REFUSED, said("db:prepare") }
    assert_match REFUSED, said("db:test:prepare")
  end

  test "nor is their memory" do
    never = ->(*) { flunk "it was changed" }
    HTM::Database.stub(:setup, never) { assert_match REFUSED, said("htmseek:database") }
    MemoryFixture.stub(:new, never) { assert_match REFUSED, said("htmseek:fixture:load") }
  end

  # Rails prepares the tests' files with those of the development, unless it is told not to
  test "db:prepare of the development says how to leave the tests' files out, and is let through without them" do
    assert_equal 0, prepared { assert_match(/#{REFUSED}.*SKIP_TEST_DATABASE=1/m, said("db:prepare", environment: "development")) }
    assert_equal 1, prepared { assert_empty said("db:prepare", environment: "development", SKIP_TEST_DATABASE: "1") }
  end

  test "another environment asks for no lock" do
    assert_equal 1, prepared { assert_empty said("db:prepare", environment: "production") }

    done = 0
    HTM::Database.stub(:setup, -> { done += 1 }) do
      Htmseek::Memory::Leftovers.stub(:told, "") { %w[production development].each { assert_empty said("htmseek:database", environment: it) } }
    end
    assert_equal 2, done
  end
end
