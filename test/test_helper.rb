ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
require "rails/test_help"
require "minitest/mock"
require "webmock/minitest"

WebMock.disable_net_connect! # no test asks PubMed or a model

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
