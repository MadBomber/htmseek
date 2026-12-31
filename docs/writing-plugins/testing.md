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

The application runs it for every plugin in `plugins/` with its tests in `test/plugins/<name>`, and for every gem of the bundle that is a plugin with the tests in its folder `test/` (`test/htmseek_plugins/names_test.rb`), with no exceptions. A gem has the same test among its own, with `folder` its own root. In your tests you may name `Htmseek::Contracts` as well, and a script of a test may import your own scripts, `/js/plugin.js` and what Node brings (`node:test`).

What your code does with a `search` is tested without a database, with a search that is made up: `Htmseek::Contracts::Searches.of([ 1, 2, 3 ], values: { "room" => { "hall" => 3 } })`, see [the list](api.md#in-your-tests).

A test that needs the core's own classes (a document read through the jobs and looked at in its table) is no test of your plugin but of the application with it: those are in `test/plugins/installed/<name>`, and the names test does not read them. They stay in the application when the plugin is a gem, and need the gem in the bundle.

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

When your plugin [needs another](index.md#a-plugin-that-needs-another) and requires its library by name, such a test has to find that library, since nothing has loaded the plugins. When the other is a gem of HTMseek's bundle, as `htmseek-files` is, Bundler has put its `lib` folder where Ruby looks and there is nothing to do: `test/obsidian_case.rb` of `htmseek-obsidian` requires only its own library. When the other is a folder, say where it is before your own require: `$LOAD_PATH.push(File.expand_path("../../../plugins/shed/lib", __dir__))`.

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

`bin/rails htmseek:test:sources` runs the core's tests and a source's own with that source as the only real plugin, for each source that comes with HTMseek in turn; the plugins it declares with `plugin.needs` are in its set. The source's own tests are those of `test/plugins/installed/<name>`, with those of `test/plugins/<name>` for a folder of `plugins/`, or those that its gem brings. A new source gets its set by a line in `PluginSets::SOURCES` (`test/support/plugin_sets.rb`).

## A plugin that is a gem

Its own tests are in its repository, in `test/`. They need the application, which is no gem: its contracts, its stand-ins, its gems. So they run in a checkout of HTMseek, and the application has three tasks for it, which take the folder of the plugin:

```sh
bin/rails "htmseek:test:plugin[../htmseek-pages]"        # the plugin's own tests, and no others
bin/rails "htmseek:test:source[pages,../htmseek-pages]"  # a source's set, with the source from that folder and not as it is installed
bin/rails "htmseek:test:installed[../htmseek-pages]"     # the application's tests of the plugin as it is installed, with the plugin from that folder
```

The first two run with the folder as the only real plugin, beside the made-up ones and the plugins that it needs: for the first, the gems that its gemspec depends on. The application's `lib` folder is where Ruby looks in these runs, so a test requires `htmseek/contracts` by its name, and its own entry file from where it is:

```ruby
require "htmseek/contracts"
require_relative "../lib/htmseek-pages"
```

A gem needs no `Rakefile` for this, and those that come with HTMseek have none: the tasks are HTMseek's, and they are run in its folder, `cd ../htmseek && bin/rails "htmseek:test:plugin[../htmseek-pages]"`. RuboCop is HTMseek's too, with the gem's own `.rubocop.yml`: `bin/rubocop --config ../htmseek-pages/.rubocop.yml ../htmseek-pages`. The CI of a gem checks HTMseek out at `develop` beside it and runs the same commands; the workflow of `htmseek-web` is the one to copy.

One file by itself, from the application's folder: `bundle exec ruby -Ilib ../htmseek-pages/test/source_test.rb`.

**The third task is for what cannot be among the gem's own tests.** A test that names the core's own classes, needs the database, or uses the application's `test/support` is a test of the application with the plugin installed, and stays in the application's `test/plugins/installed/<name>`. A source's set runs those with the source from the folder. A plugin that is no source, such as a domain, has no set: `htmseek:test:installed[folder]` runs them for it, beside all that comes with HTMseek, as the whole suite does, with the plugin from the folder in the place of the gem. It needs the test database. The CI of `htmseek-biomedical` and of `htmseek-authors` runs it.

**HTMseek's rules for its own files hold for a plugin's too**, in `plugins/` or in a gem: no colour is written out (a style sheet, a script and Ruby name a colour of the theme), no view lights anything up, nothing of a search is kept in the browser, and a query names its namespace. They are tests of the application (`test/htmseek/colour_literals_test.rb`, `focus_test.rb`, `raw_queries_test.rb`, `test/plugins/focus_test.rb`), which read every plugin where it is. They are not contracts that a gem includes: they change with the application, and what they forbid is the application's to say. The whole suite reads each gem as the bundle has it. A set and `htmseek:test:installed[folder]` run them as well and read the plugin from the folder, so a change of a gem is held to them in the gem's CI, before HTMseek's lock names it.

**A gem's own tests need no database, with one exception.** Most contracts need neither Rails nor a database, and a test of a gem that requires only `htmseek/contracts` and its own entry file runs before any database is made. The contract of a domain asks HTM for the profile, so its test loads the application (`require Htmseek::Contracts::Names::ROOT.join("config/environment").to_s`). On a development machine that asks no database. Where the application loads all of its code at once, as it does under CI, it does: the CI of such a gem prepares the database before the gem's own tests, and its README says so.

The application's whole suite does not run a gem's tests. Its gate does, for the revision that `Gemfile.lock` names: `bin/rails htmseek:test:gems` runs the own tests of every plugin gem of the bundle, one after the other as `htmseek:test:plugin` runs them, and ends with one line, `Plugin gems: pages passed, 135 runs, ...`. `asgard quality` runs it after *Core Alone*, as its check *Plugin Gems*; `asgard plugin_gems_check` runs the three test gates in their order. The source's set runs them too, and does not run at all when the gem brought no tests. And the suite reads every plugin gem of the bundle for the names it uses.

The whole suite runs in four processes, each with a database of its own beside yours (`htmseekplugin_w0_test` and so on); `HTMSEEK_TEST_WORKERS=1` keeps it to one. A run of a few files is one process. A test run opens at most 8 connections to PostgreSQL for each process, and one more.
