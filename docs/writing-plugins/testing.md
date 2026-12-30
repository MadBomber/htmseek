# Testing a plugin

## The contract suite

`lib/htmseek/contracts.rb` holds, for each hook, what it promises, as tests. Include the module and give it what it asks for. Only tests load this file.

| Module | You define |
|---|---|
| `Contracts::Source` | `source`, `bad_where`, `down!`, `edit!`, `vanish!`; `facets` and `vocabularies` if not the registered ones |
| `Contracts::Enricher` | `enricher`, `stored_list`; `facets` and `vocabularies` if not the registered ones |
| `Contracts::Facets` | `facets`, `documents` |
| `Contracts::Views` | `views`, `assets`, `plugin_name` |
| `Contracts::Settings` | `settings_file` |
| `Contracts::Theme` | `theme` |
| `Contracts::Domain` | `domain`; `domains` if not the registered ones |
| `Contracts::Names` | `folder` |
| `Contracts::Engine` | an address, with `accepts_a_query` |

### A source

- `source`: a new source each time, of a place that lists at least two documents. `attached(where:, settings:)` makes its argument.
- `bad_where`: a place that `check` must refuse.
- `down!`: make the place unreachable. `list` must then raise `Unavailable`.
- `edit!`: change one of the first five documents, with its stamp.
- `vanish!`: take one away. Either the listing shows it with `gone: true`, or `fetch` of the old entry raises `Gone`.

The suite checks that `check` and `new` use no network; that nothing uses a database, not even through a driver or a connection that was taken before; that keys are unique texts; that a second listing has nothing new; that title and text are not empty and `date` is a `Date`; that `details` is plain JSON; that facets and vocabularies are declared and typed; and that edits, losses and outages are seen.

It fetches the first five entries only. It does not check your timeouts, your rate, or `robots.txt`. Test those yourself.

### An enricher

```ruby
class ShelfStickersTest < Minitest::Test
  include Htmseek::Contracts::Enricher

  def enricher    = Htmseek::Shelf::Stickers.new(Htmseek::Settings.section("shelf"))
  def stored_list = [ Htmseek::Stored.new(id: 1, kind: "shelf", key: "a", title: "A", text: "a") ]
end
```

`stored_list` needs at least as many documents as your `batch`. `call` runs without a database; fake the network. At least one document must get an answer.

A test of a `Domain` needs HTM loaded, so require the application's test helper.

### Views, settings, themes

```ruby
class ShelfViewsTest < Minitest::Test
  include Htmseek::Contracts::Views

  def views       = Htmseek::Shelf::VIEWS
  def assets      = Pathname(__dir__).join("../../../plugins/shelf/public")
  def plugin_name = "shelf"
end
```

It checks that each script is there and exports `mount`.

### The names a plugin uses

```ruby
class ShelfNamesTest < Minitest::Test
  include Htmseek::Contracts::Names

  def folder = Pathname(__dir__).join("../../../plugins/shelf")
  def tests  = Pathname(__dir__)          # your own tests, held to the same list
end
```

It reads the Ruby files and the scripts of the folder, without running them, and fails when one names something of the core that is not on [the list](api.md): a constant, a database, a table that is not yours, a call of the module `Htmseek` other than `register`, the core's own settings, or a script other than `/js/plugin.js`. The message names each with its file and line. [What a plugin may not touch](limits.md#what-a-plugin-may-not-touch) says what to use instead.

The application runs it for every plugin in `plugins/` and for its tests in `test/plugins/<name>` (`test/htmseek_plugins/names_test.rb`), with no exceptions. In your tests you may name `Htmseek::Contracts` as well, and a script of a test may import your own scripts, `/js/plugin.js` and what Node brings (`node:test`).

What your code does with a `search` is tested without a database, with a search that is made up: `Htmseek::Contracts::Searches.of([ 1, 2, 3 ], values: { "room" => { "hall" => 3 } })`, see [the list](api.md#in-your-tests).

A test that needs the core's own classes (a document read through the jobs and looked at in its table) is no test of your plugin but of the application with it: those are in `test/plugins/installed/<name>`, and the names test does not read them.

### An endpoint

A controller that uses `search` owes what every view of a search does: the same total as the results for every kind of filter, a sentence for a query that cannot be read, nothing of another collection, 404 for a private one, an answer that the page may keep until the collection changes, and the limit for visitors. `Htmseek::PluginController` does these when you answer with `answer`. The contract checks it:

```ruby
class RoomsControllerTest < ActionDispatch::IntegrationTest
  include AcceptsAQuery               # test/support: two collections, and Htmseek::Contracts::Engine

  accepts_a_query "/api/x/shelf/rooms"
end
```

## Fakes and recorded replies

No test asks the real network. Fake it with [WebMock](https://github.com/bblimke/webmock), as [the walk-through](first-source.md#6-the-test) does.

To test against a real reply, save it once by hand in `test/plugins/<name>/`, and give it to the stub:

```ruby
stub_request(:get, WHERE).to_return(body: File.read(File.join(__dir__, "sitemap.xml")))
```

Cut it down to what the test needs, and take out anything private. The application's own recordings in `test/recordings` are answers of the core's endpoints; a plugin does not change them to make a test pass.

The smallest fakes of each hook are the plugins in `test/fixtures/plugins`: `shelf` (sources, enrichers, facets, a view, settings, routes), `garden` (domain, theme, extension), `ward` (a domain only). Their tests are in `test/htmseek_plugins/fakes_test.rb`.

Do not copy `shelf`'s `place.js`: it reads `item.facets` as an object. It is a list, see [views](facets-views-settings.md#views).

## Running

A test that requires only `lib/htmseek/contracts` and your entry file runs by itself:

```sh
bundle exec ruby test/plugins/pages/contracts_test.rb
```

When your plugin [needs another](index.md#a-plugin-that-needs-another) and requires its library by name, such a test has to say where that library is, since nothing has loaded the plugins: `$LOAD_PATH.push(File.expand_path("../../../plugins/files/lib", __dir__))` before your own require, as `test/plugins/obsidian/obsidian_case.rb` does.

The application's runner needs PostgreSQL. Use a database name of your own, so that no real data is touched:

```sh
export HTMSEEK_SERVICE_NAME=htmseekplugin
RAILS_ENV=test bin/rails db:prepare htmseek:database
bin/rails test test/plugins/pages
```

The runner loads `plugins/` and the test fakes. A test file of yours that needs the whole application begins with `require "test_helper"`.

Run the whole suite before you are done. A plugin in `plugins/` is loaded for every test, so it can change what the core's pages answer.

```sh
bin/rails test
bin/rails htmseek:test:core
```

The second runs the core with the fake plugins only. It does not run `test/plugins`. Do not run the two at once: they share the test database. `asgard quality` runs it for you, after the whole suite, as its check *Core Alone*, and so does CI.

`bin/rails htmseek:test:sources` runs the core's tests and a source's own with that source as the only real plugin, for each source of `plugins/` in turn; the plugins it declares with `plugin.needs` are in its set. A new source of `plugins/` gets its set by a line in `PluginSets::SOURCES` (`test/support/plugin_sets.rb`).

The whole suite runs in four processes, each with a database of its own beside yours (`htmseekplugin_w0_test` and so on); `HTMSEEK_TEST_WORKERS=1` keeps it to one. A run of a few files is one process. A test run opens at most 8 connections to PostgreSQL for each process, and one more.
