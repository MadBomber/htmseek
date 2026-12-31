ENV["RAILS_ENV"] ||= "test"
# Before any code of the application: when a map is recorded (`minitest-changed record`) only what
# loads after this line is counted, and only a test class that is opened after it is known by its
# file. With recording off it adds nothing to a run. See README.md, "The tests of a change"
require "minitest/changed"
# The same answers on every machine: no settings of the shell's own, one time
# zone, and searches that look at every vector instead of asking an index that
# is built with chance (HNSW). Which database it is, config/htm.rb decides.
require_relative "../config/htm"
ENV.delete_if { |name, _| (name.start_with?("HTM_") && !MemoryNames.for(ENV).key?(name)) || %w[HTMSEEK_MODEL HTMSEEK_PROVIDER HTMSEEK_PARALLEL].include?(name) }
ENV["TZ"]        = "UTC"
ENV["PGOPTIONS"] = "-c timezone=UTC -c enable_indexscan=off"
require_relative "../config/environment"
require "rails/test_help"
require "minitest/mock"
require "webmock/minitest"
require_relative "support/failure_log"
require_relative "support/progress_file"
require_relative "support/one_run"
require_relative "support/memory_fixture"
require_relative "support/collections"
require_relative "support/workers"
require_relative "support/worker_memory"
require_relative "support/lost_workers"
require_relative "support/orphaned"
require_relative "support/nowhere"
require_relative "support/nested_stops"

WebMock.disable_net_connect! # no test asks PubMed or a model
RUN = Orphaned.new
Minitest.register_plugin(FailureLog)
Minitest.register_plugin(Replay)
Minitest.register_plugin(ProgressFile)
Minitest.register_plugin(Nowhere)

ENV.delete("PARALLEL_WORKERS") # Rails' own word for it; Workers::SETTING is ours
begin
  WorkerMemory.refusal&.then { abort it }
  Workers.count
  Replay.begin!(root: Rails.root)
  OneRun.claim!(ENV.fetch("HTM_DATABASE__URL"), checkout: Rails.root)
rescue OneRun::Taken, Workers::Unclear => e
  abort e.message
end

# Every run starts with the filled memory. One that holds something else is
# left as it is; the recordings then fail and say what to do.
begin
  MemoryFixture.new.load!
rescue MemoryFixture::Refused, Sequel::Error => e
  warn "The tests' memory was not loaded: #{e.message}"
end

module ActiveSupport
  class TestCase
    include Collections

    # Several processes, each with a memory of its own; Rails gives each its own SQLite files.
    # A run of a few tests stays in this process, with the database of the service name.
    parallelize(workers: Workers.count)

    parallelize_before_fork do
      WorkerMemory.create(Workers.count)
      HTM.db.disconnect # a worker would have the same connections otherwise, and close them as it ends
    end

    parallelize_setup do |worker|
      RUN.watch { BrowserTest.quit if defined?(BrowserTest) }
      OneRun.shared!
      WorkerMemory.new(worker).use!.fill!
    end

    setup { Rails.cache.clear } # where the limits are counted

    # The address in full: after a request below a plugin's engine the helpers of the routes are the engine's
    def sign_in
      User.create!(email_address: "me@example.org", password: "long enough")
      post "/session", params: { email_address: "me@example.org", password: "long enough" }
    end

    # A feed's XML with an item for each PMID
    def feed_xml(*pmids)
      items = pmids.map { |pmid| <<~XML }
        <item><title>Article #{pmid}</title><content:encoded><![CDATA[<p>About #{pmid}.</p>]]></content:encoded>
          <dc:date>2026-01-02</dc:date><dc:source>J Test</dc:source><dc:identifier>pmid:#{pmid}</dc:identifier></item>
      XML
      %(<rss xmlns:content="c" xmlns:dc="d"><channel>#{items.join}</channel></rss>)
    end
  end
end

# Every page that a test of a controller renders: nothing the Tab key stops at stands in a link or a button
ActiveSupport.on_load(:action_dispatch_integration_test) { include NestedStops }
