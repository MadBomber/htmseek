# Facets, views and settings

## Facets

A facet is a property that documents are counted and narrowed by.

```ruby
Facet.new(key: "journal", label: "Journal", type: :text, narrow: true)
Facet.new(key: "doi", label: "DOI", type: :text, address: "https://doi.org/%s")
Facet.new(key: "authors", label: "Authors", type: :list, read: ->(document) { document.people.map(&:name) })
```

| Member | Meaning |
|---|---|
| `key` | name in `Document#facets`: lower case letters, digits, `_` |
| `label` | what people read |
| `type` | see below |
| `narrow` | offered to narrow by. Not together with `ids` or `means` |
| `address` | makes the value a link; `%s` is the value |
| `read` | a lambda that works the value out from the `Document`. Without it, `document.facets[key]` |
| `ids` | `->(collection, value, limit) { [ids] }`, for a facet that finds the documents of a value itself, such as a person under any spelling. `nil` when nobody knows the value. Such a facet is not counted beside the results, and HTMseek does not start when it has `narrow: true` |
| `means` | `->(collection, value) { [stored values] }`, for a facet whose value stands for several stored ones, such as the spellings of a name. Not with `narrow: true` either: the stored values are counted, and the number beside one would not be what choosing it finds |

| `type` | Ruby value |
|---|---|
| `:text` | String |
| `:list` | Array of String |
| `:number` | Integer or Float |
| `:date` | `Date` |
| `:boolean` | `true` or `false` |

`nil` means no value. Some values are converted: a number to a `:text`, `"2024"` to a `:number`, an ISO date String to a `:date`.

These keys are reserved: `document_id`, `piece`, `kind`, `source_ids`, `dated`, `date`, `lacks`, `enrichment`, `write_gate`, `robot_review`, `cursor`, `speaker`. The core has a facet `source` of type `:list`; do not use that key.

A plugin with sources declares facets of its own documents. A plugin without sources declares facets that any document has, as the authors plugin does. Two plugins may use one key only with one type. They are then one facet: the one with `means` or `ids` is taken as it is declared, or else the first. So give what others have too the key that they have, as the sources do with `authors`: under two keys one person is two points of the Graph tab.

A `read` lambda gets the stored document, with `facets["source_ids"]` added. If it raises, the facet counts as having no value there, and the log says so once.

### What a facet does today

- The drawer shows each value with its label, as a link when there is an `address`.
- The **first** `:text` facet with `narrow: true` is the *venue*: the word beside a document's title, and what some charts and the robots count by.
- Its values are written beside every piece in HTM, so searches and counts can use them.

- A facet with `narrow: true` is offered in the column beside the results of a search: its values with their numbers, and a click narrows the search to one.

## Views

A view is a part of the page that your JavaScript draws.

```ruby
plugin.views  View.new(id: "shelf.place", slot: :drawer, title: "On the shelf", script: "/plugins/shelf/place.js", kinds: %w[shelf])
plugin.assets Pathname(__dir__).join("../public").expand_path
```

| Member | Default | Meaning |
|---|---|---|
| `id` | required | `<plugin>.<name>` |
| `slot` | required | where it goes, see below |
| `title` | required | its name |
| `script` | required | address of a module, beginning with `/` |
| `order` | `100` | lower comes first |
| `domain`, `kinds` | `nil` | only in collections with that domain, or with a source of one of those kinds |
| `replaces` | `nil` | `"people"`: your drawer view takes the place of the line of names |
| `icon` | `nil` | not used yet |

With `assets`, the file `public/plugins/shelf/place.js` of the plugin is served as `/plugins/shelf/place.js`. The folder is named from the entry file, so it is found wherever the gem is installed.

| Slot | Where | `item` |
|---|---|---|
| `:drawer` | the drawer, of a document only | the document: `name` (its title), `id`, `url`, `venue`, `date`, `people` (names), `facets` |
| `:observatory` | among the charts of the Distributions tab | `null`: see `query`, `ask` and `narrow` below |
| `:search_panel` | below the column of the search page | `null`: see `query` and `answer` below. Export `update(element, context)` to follow the search; without it the view is mounted again for each search. When the search failed, `answer` is `null` and `context.failed` says why, in words: no answer comes then, so stop waiting for one |
| `:overview` | **nowhere any more**; the start page took the place of the overview | |
| `:page` | **nowhere yet** | |

The script exports `mount`, and `unmount` if it leaves something behind.

```js
export function mount(element, { item }) {
  const room = item.facets.find(facet => facet.key === 'room');
  element.textContent = room?.values[0].text ?? 'Nowhere';
}

export function unmount(element) {
  element.replaceChildren();
}
```

In `item`, `facets` is a list of `{ key, label, values: [{ text, address }] }`, not an object.

The second argument also has:

| Name | What it is |
|---|---|
| `collection` | `slug`, `name`, `domain`, `public`, `path` |
| `api(path)` | GET JSON of this collection: `api('/api/x/shelf/items')` |
| `open(kind, id)` | opens something in the drawer |
| `theme()` | `"dark"` or `"light"`, the name of the theme shown |

A script imports `/js/plugin.js` and nothing else of the core: it has `h` for elements, words such as `plural`, and `href` for links, see [in the browser](api.md#in-the-browser).

For a chart, `/js/plugin.js` gives `asView(chart, address)`, which draws it in the frame of the core's charts, asks the address with the present query and gives `mount`, `update` and `unmount` to export; a click on a mark should narrow, with `narrow(filter)`. The controller behind the address counts what its `search` holds.

Use the colours of the theme, never your own, see [themes](domains-themes.md#themes).

### Data for a view

A view's numbers come from your own controllers. Give the plugin an engine; [a plugin with pages](pages.md) builds one step by step, with its script and style sheet, in a gem.

```ruby
# lib/htmseek/shelf/engine.rb
module Htmseek
  module Shelf
    class Engine < Rails::Engine
      isolate_namespace Htmseek::Shelf
    end
  end
end
```

```ruby
# in lib/htmseek-shelf.rb, inside the registration
if defined?(Rails::Engine)
  require_relative "htmseek/shelf/engine"
  plugin.engine Htmseek::Shelf::Engine
end
```

```ruby
# config/routes.rb
Htmseek::Shelf::Engine.routes.draw do
  get "items" => "items#index"
end
```

```ruby
# app/controllers/htmseek/shelf/items_controller.rb
class Htmseek::Shelf::ItemsController < Htmseek::PluginController
  allow_unauthenticated_access only: :index

  def index = json(collection: collection.slug)
end
```

The route answers at `/c/<collection>/api/x/shelf/items`. Everything in it happens within that collection. Every action needs a login unless you allow it. A visitor never reaches a private collection. `json(...)` answers, `refuse(status, message)` ends with an error that the page can show.

A view of the search asks about the documents that match:

```ruby
# app/controllers/htmseek/shelf/rooms_controller.rb
class Htmseek::Shelf::RoomsController < Htmseek::PluginController
  allow_unauthenticated_access

  def index = answer { { rooms: search.count("room").values } }
end
```

The script asks it with `context.ask('/api/x/shelf/rooms')`, which adds the present query. `search` and `answer` are all that such a controller needs; what they give is in [what a plugin may call](api.md#a-controller).

## Settings

```yaml
section: pages
title: Web pages
group: Sources        # Core, Sources, Domains or Extensions
keys:
  limit:
    type: integer
    default: 20
    min: 1
    max: 200
    per_source: true
    help: New pages taken in one reading.
```

```ruby
plugin.settings Pathname(__dir__).join("../config/settings.yml").expand_path
```

| Option | Meaning |
|---|---|
| `type` | `integer`, `boolean`, `string`, `time` (`"04:00"`) or `choice` |
| `default` | required, and of the type |
| `help` | one or two sentences for people |
| `min`, `max` | of an integer |
| `choices` | list of texts, of a choice |
| `per_source` | each attached source may have its own |
| `env` | environment variable that takes the place of the default |
| `restart` | the page says that a change needs a restart |
| `wired` | `false` while no code reads it; the page says "not in use yet" |

There is no type for a decimal or a list.

The first that has a value wins: the source's own, the saved one, the environment variable, the default. Saved values are read the next time somebody asks.

**Reading them.** A source has `attached.settings`, an enricher `settings`: Hashes with String keys and typed values. Other code of the plugin calls `Htmseek::Settings.get("pages", "limit")`.

In a contract test `attached.settings` is empty unless you pass it: `attached(where: WHERE, settings: { "limit" => 5 })`. Use `fetch` with a fallback in the source, or pass `Htmseek::Settings.section("pages")`.
