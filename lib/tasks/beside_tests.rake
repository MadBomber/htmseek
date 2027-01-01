# Rails' own tasks for the SQLite files ask for the lock that a test run has on its checkout, when the files they
# change are those of the tests: a run that is under way would find its tables emptied or migrated. They end with a
# sentence then, and have the lock themselves meanwhile. htmseek:database and htmseek:fixture:load do the same for the memory.
#
# db:test:prepare is also what Rails calls as a test run begins, when a migration is new: that is before the run has the lock.
# Nothing of test/ is loaded for the files of another environment, so a server starts without it.
changes_the_tests_files = {
  "db:prepare"      => -> { Rails.env.test? || (Rails.env.development? && !ENV["SKIP_TEST_DATABASE"] && !ENV["DATABASE_URL"]) }, # as Rails decides it
  "db:test:prepare" => -> { true }
}

changes_the_tests_files.each do |name, asked|
  task = Rake::Task[name]
  work = task.actions.dup
  task.clear_actions.enhance do |_, given|
    run = -> { work.each { it.call(task, given) } }
    next run.call unless asked.call

    require Rails.root.join("test/support/one_run").to_s
    hint = "SKIP_TEST_DATABASE=1 leaves the tests' files out." if Rails.env.development? && name == "db:prepare"
    OneRun.task(OneRun::Checkout.new(Rails.root.join("tmp/test_run.lock")), hint:, &run)
  end
end
