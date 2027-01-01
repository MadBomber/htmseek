# The filled memory the tests read. See test/fixtures/memory/README.md
namespace :htmseek do
  namespace :fixture do
    desc "Load the tests' memory into the database (RAILS_ENV=test; REPLACE=1 deletes other memories that are in it)"
    task load: :environment do
      require Rails.root.join("test/support/memory_fixture").to_s
      require Rails.root.join("test/support/one_run").to_s
      OneRun.task(OneRun::Database.new(ENV.fetch("HTM_DATABASE__URL"))) { puts MemoryFixture.task(replace: ENV["REPLACE"] == "1") }
    end

    desc "Cut the tests' memory anew out of a filled one, which is only read: FROM=postgresql://localhost/htmseek_development"
    task cut: :environment do
      require Rails.root.join("test/support/memory_slice").to_s
      MemorySlice.cut(ENV.fetch("FROM")).each { |table, rows| puts "#{table}: #{rows}" }
    end
  end
end
