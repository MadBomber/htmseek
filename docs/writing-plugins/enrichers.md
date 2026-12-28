# Enrichers

An enricher asks somebody for more about documents that are stored, and returns what it heard. It writes nothing. The core knows which documents still need it.

## The class

```ruby
class Stickers < Htmseek::Enricher
  def self.about = EnricherInfo.new(name: "stickers", title: "Stickers", description: "Whether a book has a sticker")

  def call(stored_list) = stored_list.to_h { [ it.id, Enrichment.new(facets: { "sticker" => true }) ] }
end
```

```ruby
plugin.enricher Htmseek::Shelf::Stickers
```

`plugin.facets` must declare `sticker` as `:boolean`.

### `.about`

| Member | Default | Meaning |
|---|---|---|
| `name`, `title`, `description` | required | `name` is unique among all plugins |
| `kinds` | `nil` | kinds of source whose documents it works on; `nil` is any. Not an empty list |
| `needs_domain` | `nil` | the collection's domain must be this one |
| `needs_extension` | `nil` | an extension of this name must be installed |
| `batch` | `1` | documents it takes at once |
| `every` | `24` | hours until it is asked again about what it said `:later` to |

It runs in a collection when every need is met. A need of something that is not installed is no error: it just never runs.

### `#needs?(stored)`

Optional; `true` by default. Return `false` when nothing has to be asked. The document is then done.

### `#call(stored_list)`

Returns `{ id => Enrichment or :later }`. An id that you leave out is `:later`. Ids that you were not given are ignored. All documents of one batch are from one source.

A `Stored` has `id`, `kind`, `key`, `title`, `text`, `facets`, `people` and `details`. `details` is without people, terms and links. `id` is only for filing your answer.

An `Enrichment` has four members, each `nil` to leave things as they are:

| Member | Effect |
|---|---|
| `facets` | Hash. Added to the document's; yours win |
| `terms` | `Array<Term>`. Added to the document's |
| `people` | `Array<Person>`. If the source named people, only their places are added, matched by name. If it named none, yours are taken |
| `details` | Hash. Added to the document's; the keys `people`, `terms`, `links` are ignored |

### Settings

`settings` is the Hash of your plugin's settings section: the one named like the plugin, else the first. Where the documents' source is of that section's kind, its own values are in it. `initialize(settings)` is the core's.

### Errors

| What happens | What the core does |
|---|---|
| `raise Htmseek::Unavailable` | waits an hour; no try is used up |
| any other error for a batch | asks about each document alone |
| the same error for one document | tries it 3 times, then gives up on it |

A new text of a document asks you about it again. An administrator can also ask you about every document again, on the Sources page. Enrichers are looked at after imports and every hour.
