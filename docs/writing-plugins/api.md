# What a plugin may call

This is the whole list. A plugin names these and nothing else of the core. They stay as they are when the core changes; everything else in `lib/htmseek`, `app/` and `public/js` may change at any time, see [what a plugin may not touch](limits.md#what-a-plugin-may-not-touch).

A test holds every plugin to the list, see [testing](testing.md#the-names-a-plugin-uses).

| What | For |
|---|---|
| the classes of `lib/htmseek/plugin_api` | the values and the hooks: `Htmseek::Source`, `Htmseek::Document`, `Htmseek::Facet`, `Htmseek::View`, `Htmseek::Skip` and the others that the pages on the [hooks](index.md#the-seven-hooks) name |
| `Htmseek.register` | the entry file, see [registering](index.md#registering). Of the module `Htmseek` itself a plugin calls nothing else |
| `Htmseek::Settings` | `Htmseek::Settings.section("shelf")`: the values of a section of your own, see [settings](facets-views-settings.md#settings) |
| `Htmseek::Http` | requests to other servers: `require "htmseek/http"`, see [sources](sources.md) |
| `Htmseek::PluginController` | what your controllers inherit, [below](#a-controller) |
| `Htmseek::Search` | the documents that match the query in the address, [below](#the-search) |
| `Htmseek::Library` | what the documents of a collection say of themselves, [below](#the-documents-of-a-collection) |
| `Htmseek::Adopting` | taking over documents from before there were collections, [below](#taking-documents-over) |
| `/js/plugin.js` | the one file of the core that a script imports, [below](#in-the-browser) |

## A controller

A controller of your engine inherits from `Htmseek::PluginController`. It answers at `/c/<collection>/api/x/<plugin>/...`, within that collection, see [data for a view](facets-views-settings.md#data-for-a-view).

| Call | What it gives |
|---|---|
| `collection` | the collection in the address. Hand it to `Htmseek::Library.of`; its `slug` and `name` are texts |
| `search` | a `Htmseek::Search` of the query in the address, or of `"query"` in the JSON body of a POST |
| `answer(*about) { Hash }` | answers with `query` and `total` and what the block gives, as JSON. A page that has this answer already is told so (304); `about` is what else the answer depends on, such as a parameter of your own. An answer for which a model was down is not kept by the browser |
| `json(...)` | answers with a value, or with the fields of an object: `json(made: true)` |
| `refuse(status, message)` | ends the request with an error that the page shows |
| `params`, `request`, `allow_unauthenticated_access` | as in any controller of Rails |

```ruby
class Htmseek::Shelf::RoomsController < Htmseek::PluginController
  allow_unauthenticated_access

  def index = answer { { rooms: search.count("room").values } }
end
```

A visitor has a limited number of searches in five minutes. The first use of `search` in a request counts as one of them, together with what the search page asks; beyond the limit the answer is 429, and your action ends there. A query that cannot be read is answered with 400 and a sentence. Write no code for either.

An endpoint that passes `accepts_a_query` does all that a view of a search owes, see [testing](testing.md#an-endpoint).

## The search

`search` is about the documents that match, in this collection only. It asks HTM when it is asked, and each thing once.

| Call | What it returns |
|---|---|
| `search.about` | `{ query: "q=shade", total: 6 }`: what every answer begins with. `answer` puts it in for you |
| `search.total` | how many documents match |
| `search.exact?` | `false` when there are more than `total` |
| `search.ids` | the numbers of the first `Htmseek::Search.limit` documents, in the order of the query |
| `search.complete?` | whether `ids` are all of them |
| `Htmseek::Search.limit` | 1,000: HTM lists no more ids, and counts no more values of a facet |
| `search.everything?` | whether nothing narrows it: it is the whole collection |
| `search.by_meaning?` | whether it is a search by meaning. Every further question about it then asks a model again, so ask few |
| `search.trouble` | `nil`, or what went wrong with a model, in words for the page. The words alone were looked for then |
| `search.count(facet)` | the stored values of a facet of yours among the documents: `search.count("room")` gives a `Counted` with `values`, `{ "hall" => 5, "attic" => 4 }`, and `capped`, which is `true` when these are minimums. At most `Htmseek::Search.limit` values |
| `search.total_with(facet, value)` | how many documents are left after choosing the value: `search.total_with("room", "hall")`. 0 when no address can say the value |
| `search.among(ids)` | which of these documents match, as a `Set`: `search.among([7, 8, 9])` gives `#<Set: {7}>`. Any number of ids; each `Htmseek::Search.limit` of them is one question |
| `search.chosen(facet)` | the values of a facet that the search is narrowed by, each a `Choice` with `value` and `filter` |
| `search.filter(facet, value)` | the filter that chooses a value, as a text for `context.narrow` in the browser: `"facet.room.hall"`. `nil` when no address can say it |
| `search.suggestions` | filters that would narrow a large result well, as `api/results` has them: a list of Hashes |
| `search.column_values` | how many values a list beside the results shows, as the installation has set it |
| `search.documents` | the `Htmseek::Library` of the collection |
| `search.keep(name) { ... }` | what the block works out of this search, whatever its page. It is made once and kept for the last few searches, until the collection changes. Nothing is kept when a model was down |

`total_with` and `among` narrow the search by one more filter. A search that has twenty already cannot take it; the visitor then gets a 400 with a sentence, and you write nothing for it.

```ruby
def index = answer { search.keep(:teams) { teams_of(search.documents.cards(search.ids)) } }
```

## The documents of a collection

A plugin sees no database. `Htmseek::Library` reads for it what the documents say beside their texts.

| Call | What it returns |
|---|---|
| `Htmseek::Library.of(collection)` | the library of a collection. A facet's `means:` and `ids:` are given the collection; a controller has `search.documents` |
| `library.people` | who made each document that a search can find: `{ 12 => [#<Htmseek::Person name="Ann Lee" places=["Oslo"]>] }`. A document that names nobody is left out. One statement |
| `library.cards(ids)` | of these documents, by number: a `Card` each with `id`, `date` (a `Date` or `nil`), `title` and `people`. Forgotten documents and those of another collection are left out. One statement, without the texts |
| `library.keep(name) { ... }` | what the block works out of the whole collection: made once, and kept until the collection changes |

```ruby
FACET = Htmseek::Facet.new(key: "authors", label: "Authors", type: :list, read: ->(document) { document.people.map(&:name) },
                           means: ->(collection, name) { Authors.of(collection).spellings(name) })

def self.of(collection)
  library = Htmseek::Library.of(collection)
  library.keep(:authors) { new(library.people) }
end
```

Read what a search finds with `cards(search.ids)`, not all documents, wherever that will do: a collection may have very many.

## Taking documents over

For a plugin whose documents were stored somewhere before there were collections, and whose memories HTM has already. You say what there was, as values; the core makes the collection, the sources, the documents and their history, and leaves the memories as they are. It can be done again: what is there is left alone. The PubMed plugin does this (`plugins/pubmed/lib/htmseek/pubmed/adoption.rb`).

```ruby
require "htmseek/adopting"

adopting = Htmseek::Adopting.new(collection: { slug: "old-ones", name: "Old ones", domain: "general", public: true,
                                               namespace: "default", answers_namespace: "answers" }, kind: "shelf")
report   = adopting.call(sources:   [ Htmseek::Adopting::Source.new(ref: 7, name: "Hall", where: "hall") ],
                         documents: [ Htmseek::Adopting::Document.new(key: "ferns", title: "Ferns", text: "They like shade.", memory: 41) ],
                         listings:  [ Htmseek::Adopting::Listed.new(source: 7, key: "ferns", at: Time.now) ],
                         readings:  [])
report.counts   # => { sources: 1, documents: 1, listings: 1, readings: 0 }
```

| Name | What it is |
|---|---|
| `Htmseek::Adopting.new(collection:, kind:, ...)` | `collection`: its `slug`, `name`, `domain`, `public`, and the `namespace` the memories are in; it is found by that namespace, or made. `kind`: the name of your source. Also `vocabularies:`, `same_place:`, `gifts:` and `apart:`, below |
| `#call(sources:, documents:, listings:, readings:)` | does all of it in one change, and returns a `Report`. Raises `Refused`, with nothing done |
| `Htmseek::Adopting::Source` | a place that was read: `ref` (what your listings and readings call it), `name`, `where`, and if you know them `every_hours`, `overrides`, `paused`, `next_read_at` |
| `Htmseek::Adopting::Document` | `key`, `title`, `text`, and if you know them `address`, `date`, `facets` and `details` (plain JSON with text keys, as your source would bring them), `memory` (the number of the memory HTM has of its text), `stamp`, `created_at`, `imported_at`, `waiting` (`attempts:`, `error:`, `failed_at:` for one without a memory) |
| `Htmseek::Adopting::Listed` | that a source listed a document: `source` (its ref), `key`, `at` |
| `Htmseek::Adopting::Read` | one reading as it ended: `source`, `trigger`, `state`, `created_at`, and `found`, `added`, `left_over`, `error`, `finished_at` |
| `Htmseek::Adopting::Remembered` | what HTM has of a document's text, given to `gifts:`: `id`, `metadata`, and `terms` of the `vocabularies:` you named |
| `Htmseek::Adopting::Report` | `counts` (what was made anew), `shared` (`[key, memory, number]` of a document whose memory another has too), `missing` (keys whose memory is gone; they wait to be imported), `repaired` |
| `Htmseek::Adopting::Refused` | another collection has the name or the address, in another namespace. The message says what to do |
| `Htmseek::Adopting::OldFile` | a SQLite file from before, read only: `OldFile.new(path).rows(:feeds)` gives its rows by id, with text keys, and none for a table that is not there. `OldFile.own` is the file of the application's own database |
| `Htmseek::Adopting::One`, `Htmseek::Adopting::Mending` | how the core does it. Not for you to call |
| `Htmseek::Adopting.ready?` | whether the memory's database has the tables of the documents |
| `Htmseek::Adopting.into` | the name of that database, for a message |
| `Htmseek::Adopting.move_pages(slug)` | moves what the crew wrote before there were collections into the folder of that one; returns how many |

A document gets the number of its memory, so that links stay right; of two with one memory the second gets a new number.

- `same_place: ->(where) { ... }` gives what two addresses of one place have in common, so that a source is known again however it is written.
- `gifts: ->(document, remembered) { { "headings" => { "terms" => [...] } } }` says what was asked for after reading and is known to the memory only, by the name of your enricher. It is stored as what that enricher gave, so nobody is asked again. `remembered` is `nil` for a memory that is gone.
- `apart: ->(own) { [own_of_the_source, { "enricher" => gave }] }` is for documents that an earlier version took over with both mixed.

## In the browser

A script of a view imports `/js/plugin.js`, its own files, and nothing else:

```js
import { h, href, plural } from '/js/plugin.js';
```

| Name | What it does |
|---|---|
| `h(what, attributes, ...children)` | makes an element: `h('button.link', { type: 'button', onclick }, 'More')`. Texts are put in as texts, never as HTML |
| `count(number)` | `"1,234"` |
| `plural(number, one, many)` | `"2 documents"`; `plural(1, 'body', 'bodies')` is `"1 body"` |
| `capital(text)` | `"Oslo"` for `"oslo"` |
| `list(words)` | `"a, b and c"` |
| `day(date)` | `"Mar 1, 2024"` for `"2024-03-01"`; `""` for nothing |
| `href(change)` | the address of the page with something changed, for a link: `href({ query: query.with(filter('facet', 'authors', 'Ann Lee')) })`, also `{ tab: 'graph' }` |
| `asView(chart, address)` | a chart in the frame of the core's own, for the slot `observatory`. It asks the address with the present query, draws, and gives `mount`, `update` and `unmount` to export. `chart` has `name`, `title`, `about`, `empty(data)`, `none(data)`, `says(data)`, `spec({ data, width })` in Vega-Lite, `click(datum, context)` and `table(data, context)` |
| `INK`, `FIELD`, `ARTICLE`, `SPAN` | colours of the theme for the marks of a chart, by name, so that they follow dark and light: text, the ground behind the marks, a document, a line that joins marks |
| `fit(text, width)` | the text cut to so many pixels in the charts' font, at a word when it can: `"A long…"` |

```js
import { ARTICLE, asView } from '/js/plugin.js';

const view = asView(chart, '/api/x/shelf/rooms');
export const mount = view.mount;
export const update = view.update;
export const unmount = view.unmount;
```

The rest comes with the call: `mount(element, context)`, see [views](facets-views-settings.md#views). Of `context` a script uses:

| Name | What it is |
|---|---|
| `collection` | `slug`, `name`, `domain`, `public`, `path` |
| `item` | what the view is about, which each slot says |
| `api(path)` | GET JSON of this collection |
| `ask(path)` | the same with the present query added: for an endpoint that uses `search` |
| `query` | what is searched now. `query.with(filter)` is the query with one more filter, `query.has(filter)` says whether it has it, `query.toString()` is how the address has it, `query.sortedBy(null)` is the same in no order, `query.words` and `query.meaning` are what was typed and whether it is by meaning |
| `answer` | what `api/results` answered, or `null` while it is on its way |
| `filter(kind, key, value)` | makes the text of a filter: `filter('facet', 'authors', 'Ann Lee')` |
| `narrow(filter)` | adds a filter to the search, or takes it away |
| `open(kind, id)` | opens something in the drawer |
| `theme()` | `"dark"` or `"light"` |
