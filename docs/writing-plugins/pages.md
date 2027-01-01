# A plugin with pages

A plugin can draw a part of a page and answer for it: a view, a script, a style sheet, and a controller with a route behind them. In Rails' words it is then an engine. This page adds such a part to `htmseek-pages` of [the walk-through](first-source.md): a list of the sites among the documents that a search finds, below the column of the search page. Every file here was run as printed, and the panel was seen in a browser.

[`htmseek-authors`](https://github.com/MadBomber/htmseek-authors) is the full example: three views, two endpoints, three scripts and a style sheet, and no source. Where this page says "as authors does", look there.

What a view is, the slots, and what a script is given are in [facets, views and settings](facets-views-settings.md#views); what a controller may call is in [what a plugin may call](api.md#a-controller).

## Where the files are

```
htmseek-pages/
  lib/htmseek/pages/engine.rb                         the engine
  config/routes.rb                                    its routes
  app/controllers/htmseek/pages/sites_controller.rb   a controller
  public/plugins/pages/sites.js                       the script of the view
  public/plugins/pages/sites.css                      its style sheet
```

HTMseek mounts the engine's routes at `/c/<collection>/api/x/<plugin>/`, and serves the folder `public` of the gem from the root of the site, from wherever Bundler put the gem. So `public/plugins/pages/sites.js` is `/plugins/pages/sites.js`. Keep everything below `public/plugins/<your name>/`: nothing checks that a plugin serves files under its own name only, and of two files at one address the first plugin by name wins ([issue 122](https://github.com/MadBomber/htmseek/issues/122)).

Make the folders, in the gem's folder. From HTMseek's, where the walk-through ended:

```sh
cd ../htmseek-pages
mkdir -p app/controllers/htmseek/pages public/plugins/pages
```

## 1. The engine

`htmseek-pages/lib/htmseek/pages/engine.rb`

```ruby
# frozen_string_literal: true

module Htmseek
  module Pages
    # The controllers and routes, for when Rails is there. The core mounts the
    # routes at /c/:collection/api/x/pages
    class Engine < Rails::Engine
      isolate_namespace Htmseek::Pages
    end
  end
end
```

## 2. The registration

The entry file now names the view, the folder of the files, and the engine.

`htmseek-pages/lib/htmseek-pages.rb`

```ruby
# frozen_string_literal: true

require_relative "htmseek/pages"

Htmseek.register "htmseek-pages", title: "Pages", role: "The pages that a site's sitemap names" do |plugin|
  plugin.source   Htmseek::Pages::Source
  plugin.facets   *Htmseek::Pages::FACETS
  plugin.settings Pathname(__dir__).join("../config/settings.yml").expand_path
  plugin.views    *Htmseek::Pages::VIEWS
  plugin.assets   Pathname(__dir__).join("../public").expand_path
  if defined?(Rails::Engine)
    require_relative "htmseek/pages/engine"
    plugin.engine Htmseek::Pages::Engine
  end
end
```

- `plugin.assets` is given the folder from the entry file, so it is right in a checkout, in Bundler's folder and in an installed gem.
- The engine is required only where Rails is there. A test that needs no Rails loads the plugin without it.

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

    # Below the column of the search page, in collections with a source of this kind
    VIEWS = [
      View.new(id: "pages.sites", slot: :search_panel, title: "Sites", script: "/plugins/pages/sites.js", kinds: %w[pages])
    ].freeze
  end
end

require_relative "pages/source"
```

`kinds` keeps the view out of collections that have no source of this kind. The id begins with the plugin's short name.

## 3. The route and the controller

`htmseek-pages/config/routes.rb`

```ruby
# frozen_string_literal: true

Htmseek::Pages::Engine.routes.draw do
  get "sites" => "sites#index"
end
```

`htmseek-pages/app/controllers/htmseek/pages/sites_controller.rb`

```ruby
# frozen_string_literal: true

# How many of the documents that match the query each site has
class Htmseek::Pages::SitesController < Htmseek::PluginController
  allow_unauthenticated_access

  def index = answer { { sites: search.count("site").values } }
end
```

- A controller of a plugin inherits from `Htmseek::PluginController`, and from nothing else of the application.
- The route answers at `/c/<collection>/api/x/pages/sites`. Everything in it happens within that collection.
- Every action needs a login unless you allow it. A visitor never reaches a private collection either way.
- `search` is the documents that match the query in the address. `answer` puts `query` and `total` before what the block gives, tells a page that has this answer already so, and keeps to the limit for visitors. Write no code for any of that.
- The controller sees no database and no model: it asks `search`, and `Htmseek::Library` for what the documents say of themselves.

For an empty collection the answer is:

```json
{"query":"","total":0,"sites":{}}
```

## 4. The script and the style sheet

`htmseek-pages/public/plugins/pages/sites.js`

```js
// The sites of the documents that match the search, each with its number. A click narrows the search to one
import { count, h } from '/js/plugin.js';

function style() {
  if (document.getElementById('style-pages')) return;
  document.head.append(Object.assign(document.createElement('link'), { id: 'style-pages', rel: 'stylesheet', href: '/plugins/pages/sites.css' }));
}

/** One line for each site: [["example.org", 2]] */
export const lines = sites => Object.entries(sites).sort(([, a], [, b]) => b - a);

async function draw(element, context) {
  const { sites } = await context.ask('/api/x/pages/sites');
  const narrow = site => () => context.narrow(context.filter('facet', 'site', site));
  const line = ([site, documents]) => h('li', h('button.link', { type: 'button', onclick: narrow(site) }, site), ' ', h('span.pages-count', count(documents)));
  const found = lines(sites);
  element.replaceChildren(found.length ? h('ul.pages-sites', found.map(line)) : h('p.pages-none', 'No pages among these documents.'));
}

export function mount(element, context) {
  style();
  return draw(element, context);
}

export function update(element, context) {
  return draw(element, context);
}

export function unmount(element) {
  element.replaceChildren();
}
```

`htmseek-pages/public/plugins/pages/sites.css`

```css
.pages-sites { margin: 0; padding: 0; list-style: none; }
.pages-count, .pages-none { color: var(--ink-2); }
```

- A script imports `/js/plugin.js`, its own files, and nothing else: not `/js/ui.js`, nothing under `/vendor`, no script of another plugin.
- It exports `mount`. With `update` the view follows the search; without it the view is mounted again for each search.
- `context.ask` asks your endpoint with the present query added. `context.narrow` adds a filter to the search, and `context.filter` makes its text.
- `h` puts texts in as texts, never as HTML. A site's name comes from a document: treat everything that comes from documents so.
- The core loads no style sheet for a view. The script adds its own once, as authors does.
- Name your classes after your plugin (`pages-…`): the style sheet is in the page with everybody else's.
- The colour is a colour of the theme, `var(--ink-2)`. That is a rule, see below.

## 5. The gemspec and the test

The package needs the new files. In `htmseek-pages.gemspec`:

```ruby
  spec.files         = Dir.chdir(__dir__) { Dir.glob(%w[lib/**/*.rb app/**/*.rb config/**/*.{rb,yml} public/**/*.{js,css} test/**/*.rb docs/manual.md README.md CHANGELOG.md LICENSE]) }
```

Add to `htmseek-pages/test/source_test.rb`:

```ruby
class PagesViewsTest < Minitest::Test
  include Htmseek::Contracts::Views

  def views       = Htmseek::Pages::VIEWS
  def assets      = Pathname(__dir__).join("../public")
  def plugin_name = "pages"
end
```

It checks that each view is well formed, that its script is there and exports `mount`. The names test of the walk-through now reads the controller and the script as well. In HTMseek's folder:

```sh
cd ../htmseek
bin/rails "htmseek:test:plugin[../htmseek-pages]"
bin/rubocop --config ../htmseek-pages/.rubocop.yml ../htmseek-pages
```

The first ends with `passed, 36 runs, 93 assertions`, the second with `9 files inspected, no offenses detected`.

Restart HTMseek. In a collection with a source of the kind *Web pages*, the search page shows **Sites** below its column, once a search has results.

## The rules that this code must pass

The application reads the files of every plugin of its bundle and holds them to its own rules. They are tests of the application, so they run with `bin/rails test`, with a source's set and with `htmseek:test:installed`, not with the plugin's own tests, see [rules](rules.md#what-the-application-reads-in-your-files).

| Rule | What it means for you |
|---|---|
| No colour is written out | no `#rrggbb`, `rgb(…)` or colour name in a style sheet, a script or Ruby. Use the theme's: `var(--ink)`, `var(--c1)`, and in a chart `INK`, `FIELD`, `ARTICLE`, `SPAN` from `/js/plugin.js` |
| No view lights anything up in the others | the old way of marking, across the views, what the pointer is over is gone, and no script brings it back: one that imports, exports, sends or hears a `focus` of the page, or calls `lighten`, is refused. What the views share is the search in the address |
| Nothing of a search is kept in the browser | no `sessionStorage` in a script |
| A query names its namespace | a statement in Ruby that reads the memory's tables names the collection's namespace. A plugin has no such statement at all: it sees no database |
| Only the list | the names test: nothing of the core but [what a plugin may call](api.md), and of scripts only `/js/plugin.js` |
| The shared client | no `Net::HTTP` and no open-uri, see [asking the network](sources.md#asking-the-network) |

What these rules do not read yet is in [issue 122](https://github.com/MadBomber/htmseek/issues/122): they read `lib`, `app`, `config` and `public` of a plugin, so files that `plugin.assets` serves from a folder of another name are not held to them, and neither are `.mjs` files.

## Tooltips

The application has tooltips of its own, which stay clear of a large pointer, and its pages use no `title` attribute. A view has them with `tipped(element, 'The hint')` of `/js/plugin.js`, see [in the browser](api.md#in-the-browser). A finger does not bring them, so say nothing in a tooltip only. The marks of a chart have the application's tooltip too; a `tooltip` in the `usermeta.embedOptions` of a specification is ignored.

## Testing more than the contract

- **The script** by itself, under Node, as authors does, see [testing](testing.md#scripts).
- **The endpoint**, with `accepts_a_query`: a test of the application with the plugin installed, see [testing](testing.md#an-endpoint).
- **In a browser**: the same. `htmseek-authors` has such tests in `test/installed/browser_test.rb`. Its CI does not run them.
