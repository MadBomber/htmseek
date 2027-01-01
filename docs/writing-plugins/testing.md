# Testing a plugin

A plugin's tests are in its gem, in `test/`. They need the application, which is no gem: its contracts, its stand-ins, its gems. So they are run in a checkout of HTMseek, by HTMseek's tasks, which are given the folder of the plugin. [Your first plugin gem](first-source.md#7-run-it) shows it from the start.

## The three kinds of test

| Kind | Where it lives | What it may use | How it runs |
|---|---|---|---|
| The plugin's own tests | the gem, `test/` | [the list](api.md) and `Htmseek::Contracts` | `bin/rails "htmseek:test:plugin[../htmseek-pages]"`, without a database |
| The core's tests with the plugin installed | the application | anything | `bin/rails test`, and for a source its set, `bin/rails "htmseek:test:source[pages]"` |
| The tests of HTMseek with the plugin installed | the gem, `test/installed/` | anything | `bin/rails "htmseek:test:installed[../htmseek-pages]"`, and with `bin/rails test` once the gem is in the bundle |

All commands are run in HTMseek's folder. The first and the third kind are what a gem brings. The second and the third need the test database.

## Where a test must live

A test belongs to the gem when it names nothing of the core but [the list](api.md) and `Htmseek::Contracts`, and needs no database and no browser. The names test holds a gem's tests to that.

A test that needs the core's own classes is a test of the application with the plugin installed: a document read through the jobs and looked at in its table, what a page says, an endpoint asked through the application's routes, anything in a browser. It needs the application's `test/support` and the database. It belongs to the gem too, in a folder of its own, `test/installed/`. Each file there begins with a guard, before it asks for anything else:

```ruby
require "htmseek/contracts/installed"
return unless Htmseek::Contracts::Installed.run?(__FILE__)

require "test_helper"
```

When the plugin is tested on its own, the file is one skipped test that says so. When HTMseek is tested with the plugin installed, the file is run: by `bin/rails test` for every plugin that is loaded, by a source's set, and by `htmseek:test:installed`. The application's test files are found by their names, such as `require "support/browser_test"`, and your own from where the file is, such as `require_relative "../pages_case"`. The names test does not read this folder.

The application's `test/support` is not on [the list](api.md): it can change without notice, and then these tests of yours change with it. A change of HTMseek that breaks them is seen in HTMseek's own suite for the plugins of its bundle, and for any other when its CI runs.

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
| `Contracts::Names` | `folder`; `tests` for your own tests |
| `Contracts::Engine` | an address, with `accepts_a_query`: a test of the application, see [an endpoint](#an-endpoint) |

A test file of a gem begins like this. The application's `lib` folder is where Ruby looks when its tasks run your tests, so the contracts are required by their name, and your own entry file from where it is:

```ruby
require "minitest/autorun"
require "htmseek/contracts"
require_relative "../lib/htmseek-pages"
```

### A source

- `source`: a new source each time, of a place that lists at least two documents. `attached(where:, settings:)` makes its argument.
- `bad_where`: a place that `check` must refuse.
- `down!`: make the place unreachable. `list` must then raise `Unavailable`.
- `edit!`: change one of the first five documents, with its stamp.
- `vanish!`: take one away. Either the listing shows it with `gone: true`, or `fetch` of the old entry raises `Gone`.

The suite checks that `check` and `new` use no network; that nothing uses a database, not even through a driver or a connection that was taken before; that keys are unique texts; that a second listing has nothing new; that title and text are not empty and `date` is a `Date`; that `details` is plain JSON; that facets and vocabularies are declared and typed; and that edits, losses and outages are seen.

It fetches the first five entries only. It does not check your limits or what you do with `robots.txt`. Test those yourself.

What the refusal of a database does not cover yet is in [issue 120](https://github.com/MadBomber/htmseek/issues/120): code that loads HTM inside the test and connects by itself is not stopped in a gem's own tests. That a plugin names no database is held by the names test, below.

### An enricher

```ruby
class ShelfStickersTest < Minitest::Test
  include Htmseek::Contracts::Enricher

  def enricher    = Htmseek::Shelf::Stickers.new(Htmseek::Settings.section("shelf"))
  def stored_list = [ Htmseek::Stored.new(id: 1, kind: "shelf", key: "a", title: "A", text: "a") ]
end
```

`stored_list` needs at least as many documents as your `batch`. `call` runs without a database; fake the network. At least one document must get an answer.

### A domain

The contract of a domain asks HTM for the profile, so its test loads the application before the plugin:

```ruby
require "minitest/autorun"
require "htmseek/contracts"
require Htmseek::Contracts::Names::ROOT.join("config/environment").to_s
require_relative "../lib/htmseek-garden"
```

On a development machine that asks no database. Where the application loads all of its code at once, as it does under CI, it does: the CI of such a gem prepares the database before the gem's own tests. `htmseek-biomedical` is the one to copy.

### Views, settings, themes

```ruby
class ShelfViewsTest < Minitest::Test
  include Htmseek::Contracts::Views

  def views       = Htmseek::Shelf::VIEWS
  def assets      = Pathname(__dir__).join("../public")
  def plugin_name = "shelf"
end
```

It checks that each script is there and exports `mount`.

### The names a plugin uses

```ruby
class PagesNamesTest < Minitest::Test
  include Htmseek::Contracts::Names

  def folder = Pathname(__dir__).join("..")
  def tests  = Pathname(__dir__)          # your own tests, held to the same list
end
```

It reads the Ruby files and the scripts of the folder, without running them, and fails when one names something of the core that is not on [the list](api.md): a constant, a database, a table that is not yours, a call of the module `Htmseek` other than `register`, the core's own settings, or a script other than `/js/plugin.js`. The message names each with its file and line. [What a plugin may not touch](limits.md#what-a-plugin-may-not-touch) says what to use instead.

Every gem has this test among its own. The application runs it as well, for every plugin gem of its bundle and for every folder in `plugins/`, with no exceptions (`test/htmseek_plugins/names_test.rb`). In your tests you may name `Htmseek::Contracts` as well, and a script of a test may import your own scripts, `/js/plugin.js` and what Node brings (`node:test`).

The plugin is known by its entry file, `lib/htmseek-<name>.rb`, not by the name of its folder: Bundler calls the folder of a gem that it fetched from a repository `htmseek-<name>-<revision>`.

### A search that is made up

What your code does with a `search` is tested without a database, with a search that is made up: `Htmseek::Contracts::Searches.of([ 1, 2, 3 ], values: { "room" => { "hall" => 3 } })`, see [the list](api.md#in-your-tests). The stand-in is made of the application's classes, so such a test loads the application first, as the test of a domain does. The tests of `htmseek-authors` do so (`test/authors_case.rb` there).

### An endpoint

A controller that uses `search` owes what every view of a search does: the same total as the results for every kind of filter, a sentence for a query that cannot be read, nothing of another collection, 404 for a private one, an answer that the page may keep until the collection changes, and the limit for visitors. `Htmseek::PluginController` does these when you answer with `answer`. The contract checks it:

```ruby
class RoomsControllerTest < ActionDispatch::IntegrationTest
  include AcceptsAQuery               # test/support: two collections, and Htmseek::Contracts::Engine

  accepts_a_query "/api/x/shelf/rooms"
end
```

It needs the application's routes, its `test/support` and the database: it is a test of HTMseek with the plugin installed, in `test/installed/`, see [above](#where-a-test-must-live).

### Scripts

A script of a view can be tested under Node, started by a Ruby test. It imports `/js/plugin.js`, which is the application's, so the test is told where the application is. `htmseek-authors` does it this way: its Ruby test hands `HTMSEEK_ROOT` (from `Htmseek::Contracts::Names::ROOT`) to `node --test`, and the `.mjs` file imports the application's script from there and its own from `../public/plugins/authors/`.

## Fakes and recorded replies

No test asks the real network. Fake it with [WebMock](https://github.com/bblimke/webmock), as [the walk-through](first-source.md#6-the-test) does. WebMock stops the request, but not the question for a server's number: `require "htmseek/http/made_up"` gives every name a made-up one, and `Htmseek::Http::Pace.forget` in `teardown` ends the waits between two tests.

To test against a real reply, save it once by hand in your `test/` folder, and give it to the stub:

```ruby
stub_request(:get, WHERE).to_return(body: File.read(File.join(__dir__, "sitemap.xml")))
```

Cut it down to what the test needs, and take out anything private. The file must be among the [files of the gem](gem.md#what-the-package-holds). The application's own recordings in `test/recordings` are answers of the core's endpoints; a plugin does not change them to make a test pass.

The smallest fakes of each hook are the made-up plugins in the application's `test/fixtures/plugins`: `shelf` (sources, enrichers, facets, a view, settings, routes), `garden` (domain, theme, extension), `ward` (a domain only). They are folders and no gems. Their tests are in `test/htmseek_plugins/fakes_test.rb`.

Do not copy `shelf`'s `place.js`: it reads `item.facets` as an object. It is a list, see [views](facets-views-settings.md#views).

## Running

All of this in HTMseek's folder, with the gem beside it.

### The plugin's own tests

```sh
bin/rails "htmseek:test:plugin[../htmseek-pages]"
```

It runs the tests that the gem brings and no others, with the folder as the only real plugin, beside the made-up ones and the plugin gems that its gemspec depends on. The last line says how it ended. A gem needs no `Rakefile` for this: the task is HTMseek's.

One file by itself:

```sh
bundle exec ruby -Ilib ../htmseek-pages/test/source_test.rb
```

RuboCop is HTMseek's too, with the gem's own `.rubocop.yml`, see [the walk-through](first-source.md#8-the-style):

```sh
bin/rubocop --config ../htmseek-pages/.rubocop.yml ../htmseek-pages
```

When your plugin [needs another](index.md#a-plugin-that-needs-another), its own tests run with the other as HTMseek's bundle has it. To run them with a checkout of the other, put its `lib` folder first and start the tests directly, `RUBYLIB=$PWD/lib:$PWD/../htmseek-files/lib bin/rails test ../htmseek-obsidian/test`. The tasks cannot do this: they load the application, and the library would be loaded from both places.

### The database

Everything below needs PostgreSQL. Use a database name of your own, so that no other data is touched:

```sh
export HTMSEEK_SERVICE_NAME=htmseekpages
RAILS_ENV=test bin/rails db:prepare htmseek:database
```

The database is then `htmseekpages_test`. The whole suite runs in four processes, each with a database of its own beside it (`htmseekpages_w0_test` and so on); `HTMSEEK_TEST_WORKERS=1` keeps it to one. A run of a few files is one process. One test run at a time: they share the databases, so a second one ends at once with a sentence. So do the commands above while a run is under way.

### The whole suite, with your plugin

With the gem in HTMseek's bundle, by a [line in its `Gemfile`](first-source.md#9-the-whole-application-with-it):

```sh
bin/rails test
```

A plugin of the bundle is loaded for every test, so it can change what the core's pages answer. This run also reads your gem for the names it uses and for the [application's rules for a plugin's files](rules.md#what-the-application-reads-in-your-files): no colour written out, nothing lit up, nothing of a search kept in the browser, a query with its namespace. The messages name your file as `htmseek-pages/<path>`.

A source from elsewhere makes one test fail, `RealPluginSetsTest#test_every_real_source_has_a_set`: the application holds that each source of its bundle has a set, see next. With its name in the list of sets, another test of that file fails instead, the one that spells out the four sets.

### A source's set

```sh
bin/rails "htmseek:test:source[pages]"
bin/rails "htmseek:test:source[pages,../htmseek-pages]"
```

A set is the core's tests and the source's own with that source as the only real plugin, beside the plugins it declares with `plugin.needs`. It shows that the core does not depend on another plugin being there, and that yours does not either. The second form takes the source from the folder and not as it is installed. The set runs the rules for a plugin's files too.

The sets are a list in the application, `PluginSets::SOURCES` in `test/support/plugin_sets.rb`. A source that does not come with HTMseek is not on it: add its name in your checkout, and do not commit that. `bin/rails htmseek:test:sources` runs every set in turn.

### HTMseek with the plugin installed

```sh
bin/rails "htmseek:test:installed[../htmseek-authors]"
```

It runs the tests in the plugin's `test/installed/` beside all that comes with HTMseek, as the whole suite does, with the plugin from the folder in the place of the gem, and the rules for a plugin's files read from that folder. A plugin that is no source, such as a domain or one with pages, has no set: this is what its CI runs. It stops when the plugin has no such tests.

### Without any real plugin

```sh
bin/rails htmseek:test:core
```

The core with the made-up plugins only, and its pages with none. It is the application's own check that the core knows no plugin; a change of the core needs it, a plugin does not.

### What the application's gate runs

The application's whole suite does not run a gem's own tests. Its gate does, for the revision that `Gemfile.lock` names: `bin/rails htmseek:test:gems` runs the own tests of every plugin gem of the bundle, one after the other as `htmseek:test:plugin` runs them, and ends with one line, `Plugin gems: pages passed, 33 runs, ...`. In the owner's workspace `asgard quality` runs the suite, the core alone and the plugin gems as three of its checks.
