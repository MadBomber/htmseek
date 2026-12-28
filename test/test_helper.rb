ENV["RAILS_ENV"] ||= "test"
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
require_relative "support/memory_fixture"

WebMock.disable_net_connect! # no test asks PubMed or a model

# Every run starts with the filled memory. One that holds something else is
# left as it is; the recordings then fail and say what to do.
begin
  MemoryFixture.new.load!
rescue MemoryFixture::Refused, Sequel::Error => e
  warn "The tests' memory was not loaded: #{e.message}"
end

module ActiveSupport
  class TestCase
    # One process: HTM's database is one for all tests, not a copy for each worker
    parallelize(workers: 1)

    setup { Rails.cache.clear } # where the limits are counted

    def sign_in
      User.create!(email_address: "me@example.org", password: "long enough")
      post session_path, params: { email_address: "me@example.org", password: "long enough" }
    end

    # A feed's XML with an item for each PMID
    def feed_xml(*pmids)
      items = pmids.map { |pmid| <<~XML }
        <item><title>Article #{pmid}</title><content:encoded><![CDATA[<p>About #{pmid}.</p>]]></content:encoded>
          <dc:date>2026-01-02</dc:date><dc:source>J Test</dc:source><dc:identifier>pmid:#{pmid}</dc:identifier></item>
      XML
      %(<rss xmlns:content="c" xmlns:dc="d"><channel>#{items.join}</channel></rss>)
    end

    def make_feed(token = "abc", **) = Feed.create!(name: "Feed #{token}", url: "https://pubmed.ncbi.nlm.nih.gov/rss/search/#{token}/?limit=100", **)
  end
end
