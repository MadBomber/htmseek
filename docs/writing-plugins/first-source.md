# Your first plugin gem

This builds `htmseek-pages`, a source that reads the pages that a website's sitemap names. You start with an empty folder and end with a gem that HTMseek loads and whose source can be attached to a collection. It is small, but real.

Every command and every file on this page was run as it is printed here.

## What you need

- Ruby 4.1 and git.
- For the steps from [the whole application](#9-the-whole-application-with-it) on: PostgreSQL with the extensions `vector` and `pg_trgm`, and Google Chrome, as [installation](../running/installation.md) says. The plugin's own tests need neither.

A plugin's tests are run by HTMseek, which is an application and no gem. So you need a checkout of it beside your gem:

```sh
git clone -b develop https://github.com/MadBomber/htmseek.git
cd htmseek
bundle install
cd ..
```

You now write eight files, in a folder beside `htmseek`:

```
htmseek-pages/
  htmseek-pages.gemspec
  lib/htmseek-pages.rb
  lib/htmseek/pages.rb
  lib/htmseek/pages/version.rb
  lib/htmseek/pages/source.rb
  config/settings.yml
  test/source_test.rb
  .rubocop.yml
```

Make the folders first:

```sh
mkdir -p htmseek-pages/lib/htmseek/pages htmseek-pages/config htmseek-pages/test
```

## 1. The gemspec and the version

`htmseek-pages/htmseek-pages.gemspec`

```ruby
# frozen_string_literal: true

require_relative "lib/htmseek/pages/version"

Gem::Specification.new do |spec|
  spec.name        = "htmseek-pages"
  spec.version     = Htmseek::Pages::VERSION
  spec.authors     = [ "Ann Lee" ]
  spec.summary     = "The pages that a sitemap names, as a source for HTMseek"
  spec.license     = "MIT"

  # HTMseek is an application and no gem, so it is no dependency here
  spec.required_ruby_version = ">= 4.1"

  spec.files         = Dir.chdir(__dir__) { Dir.glob(%w[lib/**/*.rb config/**/*.yml test/**/*.rb README.md CHANGELOG.md LICENSE]) }
  spec.require_paths = [ "lib" ]

  spec.add_dependency "nokogiri", ">= 1.18"
end
```

- The name is `htmseek-<name>`. HTMseek finds its plugins among the gems of its bundle by that beginning.
- `spec.files` lists all that the plugin is made of: its code, its settings and its tests. What the list leaves out is not in the package, see [the gem](gem.md#what-the-package-holds).
- A plugin may use the gems that HTMseek has. `nokogiri` is one of them; name what you use all the same.

`htmseek-pages/lib/htmseek/pages/version.rb`

```ruby
# frozen_string_literal: true

module Htmseek
  module Pages
    VERSION = "0.4.0"
  end
end
```

The number is more than a label. Its first two parts are those of the HTMseek the plugin is made for, 0.4 here: HTMseek does not start with a plugin gem of another 0.x. Look at `lib/htmseek/version.rb` of your checkout for the number to take. And [a new number](index.md#the-version) makes each source of this kind ask once more for what it could not take.

## 2. The entry file

`htmseek-pages/lib/htmseek-pages.rb`

```ruby
# frozen_string_literal: true

require_relative "htmseek/pages"

Htmseek.register "htmseek-pages", title: "Pages", role: "The pages that a site's sitemap names" do |plugin|
  plugin.source   Htmseek::Pages::Source
  plugin.facets   *Htmseek::Pages::FACETS
  plugin.settings Pathname(__dir__).join("../config/settings.yml").expand_path
end
```

- The file is `lib/htmseek-<name>.rb`. That is how HTMseek finds it, and what it requires. Nothing else of a plugin is loaded by itself: `require_relative` loads your own code first.
- `Htmseek.register` tells the core what you bring: one source, its facets and its settings.
- The settings file is given as a full path. `Pathname(__dir__)` is the folder of this file, wherever Bundler put the gem. `Pathname` is there already: HTMseek requires it before it loads you.

## 3. The module

`htmseek-pages/lib/htmseek/pages.rb`

```ruby
# frozen_string_literal: true

require_relative "pages/version"

module Htmseek
  # The pages of a website, as its sitemap names them
  module Pages
    FACETS = [
      Facet.new(key: "site", label: "Site", type: :text, narrow: true)
    ].freeze
  end
end

require_relative "pages/source"
```

- Put everything in `Htmseek::<YourName>`. Inside `Htmseek`, the names `Source`, `Facet`, `Document` and the others mean the classes for plugins.
- `FACETS` says which properties your documents may have. `key` is the name in the document's `facets` Hash. `label` is what people read. `narrow: true` offers it beside the results of a search, to narrow by.
- The last require comes after the constants, so that the class can use them.

## 4. The source

`htmseek-pages/lib/htmseek/pages/source.rb`

```ruby
# frozen_string_literal: true

require "date"
require "nokogiri"
require "uri"
require "htmseek/http"

module Htmseek
  module Pages
    # A website, as its sitemap names its pages
    class Source < Htmseek::Source
      # An https address of an XML file, without a query
      SITEMAP = %r{\Ahttps://[^\s/?#]+/[^\s?#]*\.xml\z}

      # What is asked of the server: the sitemap, and a page
      MAP  = Http::Want.new(largest: 1_000_000)
      PAGE = Http::Want.new(largest: 2_000_000, types: %w[text/html], robots: true)

      def self.about
        SourceInfo.new(kind: "pages", title: "Web pages", description: "The pages that a sitemap names",
                       noun: "sitemaps", where_label: "Address of the sitemap",
                       where_hint: "https://example.org/sitemap.xml", limit_setting: "limit", text: "page")
      end

      def self.check(where)
        where.to_s.match?(SITEMAP) ? [] : [ "must be the address of a sitemap, such as https://example.org/sitemap.xml" ]
      end

      def list
        Listing.new(entries: sitemap.css("url").filter_map { entry(it) }, complete: true)
      end

      def fetch(entry)
        address = entry.key
        title, text = words(client.get(address, PAGE).text)
        raise Skip, "it has no words" if text.empty?

        Document.new(title: title.empty? ? address : title, text:, address:, date: day(entry.stamp),
                     facets: { "site" => URI.parse(address).host })
      end

      private

      # One for each reading: it waits between two requests to the server
      def client = @client ||= Http::Client.new(pause: attached.settings.fetch("pause_seconds", 1))

      # @return [Nokogiri::XML::Document]
      # @raise [Htmseek::Unavailable] without the sitemap nothing is known, so nothing may count as gone
      def sitemap
        xml = Nokogiri::XML(client.get(attached.where, MAP).text).remove_namespaces!
        raise Unavailable, "#{attached.where} is no sitemap" unless xml.root&.name == "urlset"

        xml
      rescue Unavailable
        raise
      rescue *Http::PROBLEMS => e
        raise Unavailable, "The sitemap could not be read: #{e.message}"
      end

      # @param url [Nokogiri::XML::Element]
      # @return [Htmseek::Entry, nil] nil for an address on another server than the sitemap's
      def entry(url)
        address, changed = %w[loc lastmod].map { url.at(it)&.text.to_s.strip }
        return unless address.start_with?(URI.join(attached.where, "/").to_s)

        Entry.new(key: address, stamp: (changed unless changed.empty?))
      end

      # @param html [String]
      # @return [Array(String, String)] the title, and the text that a person would read
      def words(html)
        page = Nokogiri::HTML5(html)
        main = page.at("main") || page.at("body")
        main&.css("script, style, nav, header, footer")&.remove
        lines = main ? main.text.lines.map { it.gsub(/\s+/, " ").strip }.reject(&:empty?) : []
        [ page.at("title")&.text.to_s.strip, lines.join("\n\n") ]
      end

      def day(stamp) = (Date.iso8601(stamp[0, 10]) if stamp.to_s.match?(/\A\d{4}-\d\d-\d\d/))
    end
  end
end
```

A source is a subclass of `Htmseek::Source`. It finds documents and fetches them. It never sees a database, and it does not decide what is new: the core does.

- `require "htmseek/http"` loads the core's client for other servers. A plugin asks the network with it and with nothing else: it keeps your server from being sent into its own network, waits between two requests, reads no more than you ask for, and obeys `robots.txt`. See [asking the network](sources.md#asking-the-network).
- `SITEMAP` allows `https` addresses of `.xml` files only. A person types this address into a form, and your server then asks it.
- `MAP` and `PAGE` say what is wanted: at most so many bytes, of a page only HTML, and only what the site's `robots.txt` allows.
- `about` describes the kind of source. `kind` is its name in the tables and settings, and must be the `section` of the settings file. `noun`, `where_label` and `where_hint` are the words of the form. `limit_setting` names the setting that says how many new documents one reading takes. `text` is what one document's text is called.
- `check` returns what is wrong with an address, as sentences. An empty list means it is fine. It must not use the network.
- `list` says what is there now. `complete: true` means that this is everything, so a page that is missing next time is gone.
- `fetch` gets one document. `entry.key` is its address. A page that is not there raises `Htmseek::Gone` inside the client, and one that `robots.txt` closes raises `Htmseek::Skip`: let both pass.
- `raise Skip` is for a page with nothing to keep. It does not count as failed, and is not asked for again until its stamp differs.
- `Document.new` is what you hand to the core. `date` is a `Date` or `nil`. `facets` uses the key you declared, as a String.
- `client` is made once for each reading. `attached` is the source as somebody attached it: `attached.where` is the address, `attached.settings` its settings. The `1` is used when no settings were given.
- `sitemap` reads the XML. Whatever goes wrong, it raises `Unavailable`, also for a 404: an unreadable sitemap must not look like an empty site. `Unavailable` stops the whole reading, and nothing of it is stored.
- `entry` makes one `Entry`. It leaves out addresses on other servers. `stamp` is the sitemap's `lastmod`. When the stamp changes, the core fetches the page again. With `nil`, it fetches it at every reading.
- `words` takes the words out of the HTML: the `<main>` part, or else the `<body>`, without scripts and menus. Hand over what a reader would see and nothing else, see [text is data](text-is-data.md).

[Sources](sources.md) has all of this in full, with the errors and what the core does with the answer.

## 5. The settings

`htmseek-pages/config/settings.yml`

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
    help: Seconds to wait between two requests to the server.
```

- `section` is the kind of the source. `title` and `group` are the heading on the Settings page.
- Each key needs a `type` and a `default`. `help` is required by the contract test.
- `min` and `max` bound a whole number.
- `per_source: true` lets each attached source have its own value. The limit needs it.
- You do not write `when_changed` and `when_deleted`. The core adds them to every source.

## 6. The test

`htmseek-pages/test/source_test.rb`

```ruby
# frozen_string_literal: true

require "minitest/autorun"
require "webmock/minitest"
require "htmseek/contracts"
require_relative "../lib/htmseek-pages"
require "htmseek/http/made_up"

WebMock.disable_net_connect!

class PagesSourceTest < Minitest::Test
  include Htmseek::Contracts::Source

  WHERE = "https://example.org/sitemap.xml"

  # A website that the tests change: path => [ lastmod, text ]
  def setup
    @site = { "/ferns" => [ "2026-01-02", "Ferns like shade." ], "/slugs" => [ "2026-02-03", "Slugs eat hostas." ] }
    stub_request(:get, WHERE).to_return { { body: sitemap } }
    stub_request(:get, %r{\Ahttps://example\.org/(?!sitemap)}).to_return { |request| page(request.uri.path) }
  end

  def teardown
    WebMock.reset!
    Htmseek::Http::Pace.forget
  end

  def sitemap
    urls = @site.map { |path, (day, _)| "<url><loc>https://example.org#{path}</loc><lastmod>#{day}</lastmod></url>" }
    %(<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">#{urls.join}</urlset>)
  end

  def page(path)
    _, text = @site[path]
    return { status: 404 } unless text

    { headers: { "Content-Type" => "text/html; charset=utf-8" },
      body: "<html><head><title>#{path}</title></head><body><nav>Menu</nav><main><p>#{text}</p></main></body></html>" }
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

  def test_a_page_that_is_not_there_is_gone_and_one_that_fails_is_that_page_s_matter_only
    { 404 => Htmseek::Gone, 500 => Htmseek::Http::Trouble }.each do |status, error|
      stub_request(:get, "https://example.org/ferns").to_return(status:)

      assert_raises(error) { source.fetch(Htmseek::Entry.new(key: "https://example.org/ferns")) }
    end
  end

  def test_a_page_without_words_is_skipped
    stub_request(:get, "https://example.org/ferns").to_return(headers: { "Content-Type" => "text/html" }, body: "<html><body><nav>Menu</nav></body></html>")

    assert_raises(Htmseek::Skip) { source.fetch(Htmseek::Entry.new(key: "https://example.org/ferns")) }
  end

  def test_a_sitemap_that_is_not_there_does_not_look_like_an_empty_site
    stub_request(:get, WHERE).to_return(status: 404)

    assert_raises(Htmseek::Unavailable) { source.list }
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

  def settings_file = Pathname(__dir__).join("../config/settings.yml")
end

class PagesNamesTest < Minitest::Test
  include Htmseek::Contracts::Names

  def folder = Pathname(__dir__).join("..")
  def tests  = Pathname(__dir__)
end
```

- `minitest/autorun` lets the file run by itself. `webmock/minitest` fakes the network, and `disable_net_connect!` makes sure that nothing gets out.
- `htmseek/contracts` is the application's test suite for plugins. It is required by its name: the application's `lib` folder is where Ruby looks when its tasks run your tests. Your entry file is required from where it is, which registers the plugin.
- `htmseek/http/made_up` gives every server's name a made-up number, so that nothing asks the network for one. `Pace.forget` ends the waits between two tests.
- `include Htmseek::Contracts::Source` adds the tests that every source must pass. You give them what the five methods after `page` say.
- `setup` makes a fake website with two pages. `sitemap` and `page` write the XML and the HTML from `@site`, so a test can change the site. The second stub also answers for `/robots.txt`, with 404: nothing is closed.
- `source` returns a new source each time. `attached` is a helper of the contract. The pause is set to 0 here.
- `bad_where` is an address that `check` must refuse. `down!` makes the site unreachable. `edit!` changes one page and its `lastmod`. `vanish!` removes a page.
- The five tests after them are the plugin's own. `sample`, `document_of` and `listing_now` are helpers of the contract.
- `PagesFacetsTest` and `PagesSettingsTest` check the facets and the settings file.
- `PagesNamesTest` reads your code and your tests, without running them, and fails for every name of the core that is not on [the list](api.md) of what a plugin may call.

## 7. Run it

The tests are run in HTMseek's folder, by its task, which is given the folder of the gem:

```sh
cd htmseek
bin/rails "htmseek:test:plugin[../htmseek-pages]"
```

It needs no database and no network. The last line is:

```
Plugin pages (/home/you/htmseek-pages): passed, 33 runs, 83 assertions, 0 failures, 0 errors, 0 skips
```

One file by itself, also from HTMseek's folder:

```sh
bundle exec ruby -Ilib ../htmseek-pages/test/source_test.rb
```

## 8. The style

HTMseek's RuboCop reads the gem, with a file of the gem that names the application's style.

`htmseek-pages/.rubocop.yml`

```yaml
# The style of the application, whose RuboCop is run on this folder with this file
inherit_gem: { rubocop-rails-omakase: rubocop.yml }

AllCops:
  TargetRubyVersion: 4.0
  Exclude:
    - tmp/**/*
    - pkg/**/*
```

Still in HTMseek's folder:

```sh
bin/rubocop --config ../htmseek-pages/.rubocop.yml ../htmseek-pages
```

It ends with `6 files inspected, no offenses detected`.

## 9. The whole application, with it

So far the plugin was loaded for its own tests only. HTMseek loads the plugins that are gems of its bundle. Add yours to the group `plugins` of HTMseek's `Gemfile`, by its folder:

```ruby
group :plugins do
  gem "htmseek-pages", path: "../htmseek-pages"
  # ... the lines that are there
end
```

```sh
bundle install
```

Do not commit this change of `Gemfile` and `Gemfile.lock`. It is how a plugin is installed today, see [how somebody gets your plugin](index.md#how-somebody-gets-your-plugin).

Now run the application's own tests with your plugin among the others. They need PostgreSQL. Give the database a name of your own first, so that no other data is touched:

```sh
export HTMSEEK_SERVICE_NAME=htmseekpages
RAILS_ENV=test bin/rails db:prepare htmseek:database
bin/rails test
```

The database is `htmseekpages_test`; the run makes four more beside it, `htmseekpages_w0_test` to `htmseekpages_w3_test`. It takes some minutes. Among much else it holds your plugin to the application's [rules for a plugin's files](rules.md#what-the-application-reads-in-your-files).

**One test fails, and that is expected:** `RealPluginSetsTest#test_every_real_source_has_a_set`. HTMseek tests each source that comes with it once more as the only real plugin, its *set*, and keeps the list of those sources in its own code. A source of yours is not on it. To run that set for yours, add its name to the list in your checkout, in `test/support/plugin_sets.rb`:

```ruby
  SOURCES = %w[pubmed web files obsidian pages].freeze
```

```sh
bin/rails "htmseek:test:source[pages]"
```

It runs the core's tests and your own with `pages` as the only real plugin, and ends with one line:

```
Set pages (pages): passed, 2567 runs, 33504 assertions, 0 failures, 0 errors, 0 skips
```

The numbers grow with the application. With the line in the list, `bin/rails test` still has one failure, now another test of the same file, which spells out the four sets. Do not commit the line either. That a plugin from elsewhere has to change the application to be tested fully is a [known gap](limits.md#known-gaps).

## 10. Use it

Make the databases of the application itself, an account, and start it. The variable from above is still set, so the memory's database is `htmseekpages_development`:

```sh
bin/rails htmseek:database
bin/rails db:prepare
bin/rails htmseek:account EMAIL=you@example.org
bin/dev
```

Open <http://localhost:3000> and sign in. **Plugins** now lists *Web pages*, a source of `htmseek-pages`. Make a collection, open its **Sources**, press **Attach a source**, choose *Web pages*, and type the address of a sitemap. The form has the words of your `about`, the limit of your settings, and beside the address what your `check` says of one that is wrong. **Add and read it** starts the first reading. A reading stores the documents and then hands them to the models, so from here on HTMseek needs its models, see [installation](../running/installation.md).

Plugins are loaded once, at start. Restart `bin/dev` after you change yours.

This plugin is for learning. It does not read a sitemap that lists other sitemaps, and a page of more than 2 MB fails. [`htmseek-web`](https://github.com/MadBomber/htmseek-web) is the full one.

## What comes next

- A `README.md`, a `CHANGELOG.md` and a `LICENSE`, a repository, and the tests in CI: [the gem](gem.md).
- More than a source: [enrichers](enrichers.md), [facets, views and settings](facets-views-settings.md), [domains and themes](domains-themes.md), [pages of your own](pages.md).
- Before you call it done: the [checklist](checklist.md).
