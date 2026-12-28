# Your first source

This builds `htmseek-pages`, a source that reads the pages that a web site's sitemap names. It is small, but real: it can be attached to a collection when you are done.

You need a checkout of HTMseek that can run its tests, see [installation](../running/installation.md). You write six files:

```
plugins/pages/lib/htmseek-pages.rb
plugins/pages/lib/htmseek/pages.rb
plugins/pages/lib/htmseek/pages/web.rb
plugins/pages/lib/htmseek/pages/source.rb
plugins/pages/config/settings.yml
test/plugins/pages/contracts_test.rb
```

Make the folders first:

```sh
mkdir -p plugins/pages/lib/htmseek/pages plugins/pages/config test/plugins/pages
```

## 1. The entry file

`plugins/pages/lib/htmseek-pages.rb`

```ruby
# frozen_string_literal: true

require_relative "htmseek/pages"

Htmseek.register "htmseek-pages", title: "Pages", role: "The pages that a site's sitemap names" do |plugin|
  plugin.source   Htmseek::Pages::Source
  plugin.facets   Htmseek::Pages::FACETS
  plugin.settings Pathname(__dir__).join("../config/settings.yml").expand_path
end
```

- The file name must begin with `htmseek-` and be in a `lib` folder. That is how it is found.
- `require_relative` loads your own code first. Nothing in a plugin is loaded by itself.
- `Htmseek.register` tells the core what you bring: one source, its facets and its settings.
- The settings file is given as a full path. `Pathname(__dir__)` is the folder of this file.

`Pathname` is there already: HTMseek requires it before it loads you.

## 2. The module

`plugins/pages/lib/htmseek/pages.rb`

```ruby
# frozen_string_literal: true

module Htmseek
  # The pages of a web site, as its sitemap names them
  module Pages
    FACETS = [
      Facet.new(key: "site", label: "Site", type: :text, narrow: true)
    ].freeze
  end
end

require_relative "pages/web"
require_relative "pages/source"
```

- Put everything in `Htmseek::<YourName>`. Inside `Htmseek`, the names `Source`, `Facet`, `Document` and the others mean the plugin classes.
- `FACETS` says which properties your documents may have. `key` is the name in the document's `facets` Hash. `label` is what people read. `type` is `:text`. `narrow: true` marks it as one to narrow by.
- The two requires come after the constants, so the classes can use them.

## 3. Asking the web

`plugins/pages/lib/htmseek/pages/web.rb`

```ruby
# frozen_string_literal: true

require "nokogiri"
require "open-uri"
require "openssl"
require "socket"
require "uri"

module Htmseek
  module Pages
    # Asks a web server for one address, says in the core's words what went wrong,
    # and takes the words out of a page
    module Web
      TIMEOUT = 20        # seconds to connect, and to wait for more
      LARGEST = 2_000_000 # bytes
      AGENT   = "HTMseek-pages"

      # What says that the server cannot be reached now
      DOWN = [ SocketError, SystemCallError, Timeout::Error, OpenSSL::SSL::SSLError, IOError ].freeze

      module_function

      # @param address [String]
      # @return [String] the body
      # @raise [Htmseek::Gone] the server says that there is no such page
      # @raise [Htmseek::Unavailable] the server cannot be asked now
      # @raise [StandardError] anything else: this one address cannot be read
      def get(address)
        large = ->(size) { raise "#{address} is too large" if size > LARGEST }
        URI.parse(address).open("User-Agent" => AGENT, open_timeout: TIMEOUT, read_timeout: TIMEOUT,
                                redirect: false, progress_proc: large, &:read)
      rescue OpenURI::HTTPError => e
        refused(address, e.io.status.first)
      rescue *DOWN => e
        raise Unavailable, "#{address} could not be read: #{e.message}"
      end

      # @param html [String]
      # @return [Array(String, String)] its title, and the text a person would read,
      #   with a blank line between its lines
      def read(html)
        page = Nokogiri::HTML5(html)
        main = page.at("main") || page.at("body")
        main.css("script, style, nav, header, footer").remove
        lines = main.text.lines.map { it.gsub(/\s+/, " ").strip }.reject(&:empty?)
        [ page.at("title")&.text.to_s.strip, lines.join("\n\n") ]
      end

      # @param status [String] such as "404"
      def refused(address, status)
        raise Gone, "#{address} is not there" if %w[404 410].include?(status)
        raise Unavailable, "#{address} answered #{status}" if %w[429 503].include?(status)

        raise "#{address} answered #{status}"
      end
    end
  end
end
```

This file is plain Ruby. The core gives a source no HTTP client, so the manners are yours.

- The `require` lines load what the file uses. `nokogiri` comes with Rails.
- `TIMEOUT`, `LARGEST` and `AGENT`: wait 20 seconds at most, read 2 MB at most, and say who you are.
- `DOWN` lists what means "the network or the server is in trouble".
- `module_function` lets you call `Web.get` without an object. It is easy to test by itself.
- `get` opens the address. `redirect: false` keeps a server from sending you somewhere else. `progress_proc` is called with the number of bytes read so far, and stops a page that is too large. `&:read` returns the body.
- `rescue OpenURI::HTTPError` is for an answer that is not a success, such as 404 or a redirect. `e.io.status.first` is the status, as text.
- `rescue *DOWN` turns network trouble into `Htmseek::Unavailable`: try again later.
- `read` takes the words out of the HTML: the `<main>` part, or else the `<body>`, without scripts and menus, one line for each line with words. It also takes the `<title>`.
- `refused` picks the error. It matters, see [the three errors](sources.md#errors). A page that is not there is `Gone`. A server that is busy is `Unavailable`. Any other failure is an ordinary error, which fails this one page only.

## 4. The source

`plugins/pages/lib/htmseek/pages/source.rb`

```ruby
# frozen_string_literal: true

require "date"
require "rexml/document"

module Htmseek
  module Pages
    # A web site, as its sitemap names its pages
    class Source < Htmseek::Source
      # An https address of an XML file, without a query
      SITEMAP = %r{\Ahttps://[^\s/?#]+/[^\s?#]*\.xml\z}

      def self.about
        SourceInfo.new(kind: "pages", title: "Web pages", description: "The pages that a sitemap names",
                       noun: "sitemaps", where_label: "Address of the sitemap",
                       where_hint: "https://example.org/sitemap.xml", limit_setting: "limit", text: "page")
      end

      def self.check(where)
        where.to_s.match?(SITEMAP) ? [] : [ "must be the address of a sitemap, such as https://example.org/sitemap.xml" ]
      end

      def list
        entries = sitemap.get_elements("/urlset/url").filter_map { entry(it) }
        Listing.new(entries:, complete: true)
      end

      def fetch(entry)
        address = entry.key
        sleep attached.settings.fetch("pause_seconds", 1)
        title, text = Web.read(Web.get(address)).map { it.empty? ? address : it }
        Document.new(title:, text:, address:, date: day(entry.stamp), facets: { "site" => URI.parse(address).host })
      end

      private

      # @return [REXML::Document]
      # @raise [Htmseek::Unavailable] without the sitemap nothing is known, so nothing may count as gone
      def sitemap
        where = attached.where
        xml = REXML::Document.new(Web.get(where))
        raise Unavailable, "#{where} is no sitemap" unless xml.root&.name == "urlset"

        xml
      rescue Unavailable
        raise
      rescue StandardError => e
        raise Unavailable, "The sitemap could not be read: #{e.message.lines.first&.strip}"
      end

      # @param url [REXML::Element]
      # @return [Entry, nil] nil for an address on another server than the sitemap's
      def entry(url)
        address, changed = %w[loc lastmod].map { url.elements[it]&.text.to_s.strip }
        return unless address.start_with?(URI.join(attached.where, "/").to_s)

        Entry.new(key: address, stamp: (changed unless changed.empty?))
      end

      def day(stamp) = (Date.iso8601(stamp[0, 10]) if stamp.to_s.match?(/\A\d{4}-\d\d-\d\d/))
    end
  end
end
```

- A source is a subclass of `Htmseek::Source`. It never sees a database.
- `SITEMAP` allows `https` addresses of `.xml` files only. A person types this address into a form, and your server then asks it.
- `about` describes the kind of source. `kind` is its name in the tables and settings, and must be the `section` of the settings file. `noun`, `where_label` and `where_hint` are the words of the form. `limit_setting` names the setting that says how many new documents one reading takes. `text` is what one document's text is called.
- `check` returns what is wrong with an address, as sentences. An empty list means it is fine. It must not use the network.
- `list` says what is there now. `complete: true` means that this is everything, so a page that is missing next time is gone.
- `fetch` gets one document. `entry.key` is its address.
- `sleep` waits before each page, so you do not press the server. The number is a setting.
- `attached` is the source as somebody attached it: `attached.where` is the address, `attached.settings` its settings. The `1` is used when no settings were given.
- `Web.read(...)` returns the title and the text. When one is empty, the address takes its place, as a document needs both.
- `Document.new` is what you hand to the core. `date` is a `Date` or `nil`. `facets` uses the key you declared, as a String.
- `sitemap` reads the XML. If it cannot, it raises `Unavailable` for every reason, also for a 404. Otherwise an unreadable sitemap could look like an empty site.
- `entry` makes one `Entry`. It leaves out addresses on other servers. `stamp` is the sitemap's `lastmod`. When the stamp changes, the core fetches the page again. With `nil`, it fetches it at every reading.
- `day` makes a `Date` from the start of `lastmod`.

## 5. The settings

`plugins/pages/config/settings.yml`

```yaml
section: pages
title: Web pages
group: Sources
keys:
  limit:
    type: integer
    default: 20
    min: 1
    max: 200
    per_source: true
    help: New pages taken in one reading.
  pause_seconds:
    type: integer
    default: 1
    min: 0
    max: 60
    help: Seconds to wait before each page is asked for.
```

- `section` is the kind of the source. `title` and `group` are the heading on the Settings page.
- Each key needs a `type` and a `default`. `help` is required by the contract test.
- `min` and `max` bound a whole number.
- `per_source: true` lets each attached source have its own value. The limit needs it.
- You do not write `when_changed` and `when_deleted`. The core adds them to every source.

## 6. The test

`test/plugins/pages/contracts_test.rb`

```ruby
# frozen_string_literal: true

require "minitest/autorun"
require "webmock/minitest"
require_relative "../../../lib/htmseek/contracts"
require_relative "../../../plugins/pages/lib/htmseek-pages"

WebMock.disable_net_connect!

class PagesSourceTest < Minitest::Test
  include Htmseek::Contracts::Source

  WHERE = "https://example.org/sitemap.xml"

  # A web site that the tests change: path => [ lastmod, text ]
  def setup
    @site = { "/ferns" => [ "2026-01-02", "Ferns like shade." ], "/slugs" => [ "2026-02-03", "Slugs eat hostas." ] }
    stub_request(:get, WHERE).to_return { { body: sitemap } }
    stub_request(:get, %r{\Ahttps://example\.org/(?!sitemap)}).to_return { |request| page(request.uri.path) }
  end

  def teardown = WebMock.reset!

  def sitemap
    urls = @site.map { |path, (day, _)| "<url><loc>https://example.org#{path}</loc><lastmod>#{day}</lastmod></url>" }
    %(<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">#{urls.join}</urlset>)
  end

  def page(path)
    _, text = @site[path]
    return { status: 404 } unless text

    { body: "<html><head><title>#{path}</title></head><body><nav>Menu</nav><main><p>#{text}</p></main></body></html>" }
  end

  # What the contract asks for
  def source    = Htmseek::Pages::Source.new(attached(where: WHERE, settings: { "pause_seconds" => 0 }))
  def bad_where = "https://example.org/"
  def down!     = stub_request(:get, WHERE).to_timeout
  def edit!     = @site["/ferns"] = [ "2026-03-04", "Ferns like rain." ]
  def vanish!   = @site.delete("/slugs")

  # And what is this plugin's own
  def test_it_reads_the_words_of_a_page_without_its_menu
    assert_equal "Ferns like shade.", document_of(sample.first).text
  end

  def test_a_page_that_fails_is_that_page_s_matter_only
    { 404 => Htmseek::Gone, 503 => Htmseek::Unavailable, 500 => RuntimeError }.each do |status, error|
      stub_request(:get, "https://example.org/ferns").to_return(status:)

      assert_raises(error) { source.fetch(Htmseek::Entry.new(key: "https://example.org/ferns")) }
    end
  end

  def test_it_does_not_take_a_page_that_is_too_large
    stub_request(:get, "https://example.org/ferns").to_return(body: "a" * (Htmseek::Pages::Web::LARGEST + 1))

    error = assert_raises(RuntimeError) { source.fetch(Htmseek::Entry.new(key: "https://example.org/ferns")) }
    assert_includes error.message, "too large"
  end

  def test_it_leaves_out_pages_of_other_servers
    stub_request(:get, WHERE).to_return(body: "<urlset><url><loc>https://elsewhere.org/a</loc></url></urlset>")

    assert_empty listing_now.entries
  end
end

class PagesFacetsTest < Minitest::Test
  include Htmseek::Contracts::Facets

  def facets    = Htmseek::Pages::FACETS
  def documents = [ Htmseek::Document.new(title: "A", text: "a", facets: { "site" => "example.org" }) ]
end

class PagesSettingsTest < Minitest::Test
  include Htmseek::Contracts::Settings

  def settings_file = Pathname(__dir__).join("../../../plugins/pages/config/settings.yml")
end
```

- `minitest/autorun` lets the file run by itself. `webmock/minitest` fakes the network, and `disable_net_connect!` makes sure that nothing gets out.
- `contracts` is the core's test suite for plugins. Your entry file is required next, which registers the plugin.
- `include Htmseek::Contracts::Source` adds the tests that every source must pass. You give them what the last six methods say.
- `setup` makes a fake web site with two pages. `stub_request` answers for it. `teardown` forgets the fakes.
- `sitemap` and `page` write the fake XML and HTML from `@site`, so a test can change the site.
- `source` returns a new source each time. `attached` is a helper of the contract. The pause is set to 0 here.
- `bad_where` is an address that `check` must refuse.
- `down!` makes the site unreachable. `edit!` changes one page and its `lastmod`. `vanish!` removes a page.
- The last four tests are the plugin's own. `sample`, `document_of` and `listing_now` are helpers of the contract.
- `PagesFacetsTest` and `PagesSettingsTest` check the facets and the settings file.

## 7. Run it

```sh
bundle exec ruby test/plugins/pages/contracts_test.rb
```

This needs no database and no network. You should see 25 runs and no failures.

The application's test runner runs it too, with everything else. It needs the test database, see [testing](testing.md):

```sh
bin/rails test test/plugins/pages
```

## 8. Use it

Restart HTMseek. **Plugins** now shows *Pages*. Sign in as an administrator, open a collection's **Sources**, press **Attach a source**, choose *Web pages*, and type the address of a sitemap. Press **Add and read it**.

This plugin is for learning. Before you point it at sites that are not yours, give it what the [rules](rules.md#network-manners) ask for: it does not read `robots.txt`, and it does not read a sitemap that lists other sitemaps.
