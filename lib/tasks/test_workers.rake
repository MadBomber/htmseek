# What the workers of the parallel test runs leave on purpose: a memory and SQLite files for each,
# kept for the next run. See test/support/worker_memory.rb
namespace :htmseek do
  namespace :test do
    desc "List the workers' databases and files of this service name (RAILS_ENV=test; DROP=1 removes them, not beside a test run)"
    task workers: :environment do
      require Rails.root.join("test/support/worker_memory").to_s
      puts WorkerMemory.task(drop: ENV["DROP"] == "1")
    end
  end
end
