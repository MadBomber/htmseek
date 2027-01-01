# Sources

A source finds documents and fetches them. It does not store anything and does not decide what is new. The core does that.

## The class

```ruby
class Source < Htmseek::Source
  def self.about = SourceInfo.new(...)      # required
  def self.check(where) = []                # required
  def self.place(where) = super             # optional
  def list = Listing.new(entries:, complete:)  # required
  def fetch(entry) = Document.new(...)      # required, see below
end
```

`initialize(attached)` is the core's: it sets `attached`. Do not ask anybody anything when a source is made. `attached` has `id`, `name`, `where`, `settings` and `last_read_at` (`nil` before the first reading).

A new object is made for each reading. Within one reading the same object answers `list` and `fetch`, but **`fetch` must work on an object that never ran `list`**. Keep nothing between readings: there is no place to keep it.

### `.about`

Return the same `SourceInfo` every time.

| Member | Required | Default | Meaning |
|---|---|---|---|
| `kind` | yes | | name in the tables and settings: lower case letters, digits, `_` |
| `title` | yes | | "PubMed" |
| `description` | yes | | one line |
| `noun` | yes | | what one attaches, in the plural: "saved searches" |
| `where_label` | yes | | label of the field for the place |
| `where_hint` | | `""` | help under that field |
| `key_scope` | | `:collection` | see below |
| `when_changed` | | `"keep a version"` | or `"replace"` |
| `when_deleted` | | `"keep"` | or `"forget"` |
| `limit_setting` | | `nil` | key of the setting that limits new documents per reading |
| `corpus` | | `nil` | what the documents are a part of, such as a library |
| `text` | | `"document"` | what one text is called: "abstract" |
| `every` | | `24` | hours between the readings of a new source, which who attaches it can change. Never less than `shortest` |
| `format` | | `:plain` | how your texts are written. `:markdown` has them drawn, see [Markdown](#markdown) |

`key_scope: :collection` means that one key in two sources of a collection is one document: the same article found by two searches. `:source` means two documents: `notes/a.md` in two folders.

`when_changed` and `when_deleted` are only your defaults. The person who runs HTMseek can set them for the installation and for each source.

`limit_setting` must name an `integer` setting of your kind that has `per_source: true`.

`corpus` and `text` reach the pages and the robots' words: `text` is how a page names what was read, such as "an abstract". They are used when all sources of a collection say the same.

### `.check(where)`

Takes what somebody typed. Returns `Array<String>`, the problems in words; empty when it is fine. It is shown beside the field. No network and no database. An address is typed by an administrator, but your server asks it, so refuse what you should not ask.

### `.place(where)`

Returns what tells two places apart. The default is the address without outer spaces. Override it when one place can be written in several ways, so that nobody attaches it twice.

```ruby
# The same search is one, whatever follows it
def self.place(where) = where.to_s[ADDRESS, 1] || super
```

### `#list`

Returns a `Listing`:

| Member | Meaning |
|---|---|
| `entries` | the documents there are now |
| `complete` | `true` only when **everything** is listed |

With `complete: true`, a known document that is missing is gone. With `false`, nothing is gone for being missing: use this for a feed of the newest items, or when you stopped at a page or depth limit.

Each `Entry`:

| Member | Default | Meaning |
|---|---|---|
| `key` | required | name of the document in this source. A non-empty String that never changes: an id, an address, a path |
| `stamp` | `nil` | a String that differs when the document may differ: a date of change, an ETag, a digest. `nil`: fetch to find out |
| `document` | `nil` | the `Document`, when the listing brings it already. `fetch` is then not called |
| `gone` | `false` | the source says that it no longer exists |

Give keys once each; later duplicates are dropped. List the newest first: with a limit, the new documents are taken in the order you list them.

### `#fetch(entry)`

Returns a `Document` for one entry. It is not asked for an entry that brings its document. A source whose listing brings everything should still have a `fetch` that raises `Gone` for a key that is no longer there.

## The document

```ruby
Document.new(title: "Ferns", text: "Ferns like shade.", address: "https://example.org/ferns",
             date: Date.new(2026, 1, 2), facets: { "site" => "example.org" },
             people: [ Person.new(name: "Ann Lee", places: [ "Oslo" ]) ],
             terms: [ Term.new(vocabulary: "mesh", code: "D000001", name: "Calcimycin") ],
             links: [ Link.new(to: "https://example.org/moss", kind: "mentions") ],
             details: { "pages" => 12 })
```

| Member | Required | What it is |
|---|---|---|
| `title` | yes | not empty |
| `text` | yes | not empty. Plain text, or Markdown when your `SourceInfo` says `format: :markdown`, see [below](#markdown). Do not repeat the title at its start |
| `address` | | where it can be read. A link only when it begins with `http` |
| `date` | | a `Date`, never a `Time` or a String |
| `facets` | | Hash with String keys, each a [facet](facets-views-settings.md#facets) you declared |
| `people` | | who made it. Shown under the title |
| `terms` | | terms of a [vocabulary](#vocabularies) you declared |
| `links` | | to other documents by their keys. Drawn in the Graph tab and listed in the drawer, see [below](#links) |
| `details` | | anything else worth keeping: plain JSON values with String keys |

All values are frozen. To change one, make a new one with `with`. An unknown member raises `ArgumentError`.

The core puts `people`, `terms`, `links` and `facet_notes` into the stored `details`. Do not use those four keys yourself.

### Links

`Link.new(to: key, kind: "embed")` says that this document leads to the one with that key. `kind` is yours to choose, at most 50 characters, or nil. You give links and nothing else: the core draws them.

- **The Graph tab** draws a link as an arrow from the document to the other one, with its kind written on it, when both are in the picture. The list below the picture says the same in words. The drawer of a document lists "Links to" and "Linked from".
- **`to` is a key as your source gives it**, not an address and not a title. Resolve names to keys yourself: only you know your rules. A link to a key that no document has yet is kept, and is drawn once a document with that key is there.
- **Both ends are documents of one collection and of your kind of source**, and with `key_scope: :source` of the same attached source. A link to anything else is never drawn.
- **A document that is read again brings all its links again**: what it does not bring is gone. So put what your links depend on into the stamp, or a note is not looked at again when a name leads elsewhere.
- A link and an embed of the same document are two. The same link twice is one, and a link of a document to itself is left out.
- A picture draws at most 1,000 links and says how many it left out. The drawer lists the first 100 in each direction and says how many there are.
- `kind` is shown as text. No page reads it as HTML.

### Markdown

With `format: :markdown` in your `SourceInfo` the drawer draws your texts: headings, paragraphs, lists, quotations, code, emphasis, and links to `http` and `https`. A passage in the results is shown without the signs. With `:plain`, the default, a text is shown as it is.

- **Nothing stored changes.** The text is kept and remembered as you gave it, signs included; names and quotations keep their places.
- **The format is that of the kind of source**, not of one document. A source with both kinds of text says `:markdown`: plain text reads well either way.
- **No HTML is read.** Tags, scripts and attributes in a text are shown as the letters they are. Do not send HTML and expect it to be drawn: convert it.
- **No picture is fetched**, as each would tell a stranger's server who reads. `![alt](address)` stays as written. Write the alternative text into the text if it matters.
- **A link is followed only to `http://` or `https://`.** Any other, such as `[x](notes/a.md)` or `[[Name]]`, stays as written: turn links between documents into `links`, and into words in the text.
- Tables, footnotes, underlined headings and nested lists are not known and stay as written.

A facet value that cannot be made into the declared type is left out, and the document's page says so. A facet you did not declare is stored but never shown or counted. The contract test refuses both.

### Vocabularies

A vocabulary is a list of terms that somebody else keeps.

```ruby
plugin.vocabularies Vocabulary.new(name: "mesh", title: "MeSH", item: "heading", address: "https://meshb.nlm.nih.gov/record/ui?ui=%s")
```

Two plugins may bring a vocabulary of the same name. When they describe it differently, HTMseek warns and starts. A collection shows its domain's description, or else its first source's.

`name` and `title` are required. `item` is what one term is called. `address` explains a code, with `%s` for it. `prefix` is what its tags begin with.

A term becomes a tag **only if that vocabulary has been imported into HTM's database**. Otherwise it is kept with the document and nothing more. A plugin cannot import one.

#### Tags that nobody imported

For tags that people write themselves, such as those in the head of a note, declare the vocabulary as open:

```ruby
plugin.vocabularies Vocabulary.new(name: "file_tags", title: "Tags", item: "tag", prefix: "files", open: true)
```

Every term of it becomes a tag of the document's memory, below the `prefix`. Give the tag as it is written, as `code` and as `name`: `Term.new(vocabulary: "file_tags", code: "Projekt/Größe", name: "Projekt/Größe")`. The core makes the tag's path from it and shows what was written.

| | |
|---|---|
| Levels | `/` and `:` divide the levels: `Projekt/Größe` is `Größe` below `Projekt` |
| One tag or two | large and small letters are one tag, and so is a letter with and without its accent: `Größe`, `GROSSE` and `grosse` are one. What has letters or signs that a to z and 0 to 9 cannot say gets a mark of its own and stays apart: `c++`, `c#` and `c` are three tags, and so are two words in Cyrillic |
| Length | a level has at most 60 characters, a tag 10 levels and 400 characters below its prefix. What is longer is cut and gets a mark too, so two long tags stay two |
| Taken away | a tag that a later reading of the document does not give any more goes from its memory |
| Nothing to see | a level of spaces only, of any kind, or of signs that cannot be seen, is left out; a tag of nothing else is no tag |
| Documents that are there already | get the tags without being read again, within ten minutes after the jobs start and then once a day, or at once with `bin/rails htmseek:tags`. The same when you change the prefix or take the vocabulary out: the tags follow |
| `prefix` | required: lower case letters, digits and `-`, levels divided by `:`. No two vocabularies may share one, or have one below the other's. A collection whose imported vocabulary already has tags there is refused |

`Htmseek::TagPath.fold("Projekt/Größe")` tells you the path, without the prefix, if you want to show it. Do not send it as the `code`: the written form would be lost.

The prefix is kept for the documents only in collections that have the vocabulary: those of your domain, or with a source of your kind. There the models make tags of their own. They are not given the tags below your prefix as examples, are refused one that they make there, and the tools of the memory that merge and group tags leave yours alone. Choose a prefix that no model would write: a tag that one makes below it counts as the documents' own.

## Asking the network

Do not use `Net::HTTP` or open-uri in a plugin: a test of the application refuses it. Use the shared client. It sees to it that nobody can make your server ask a computer in its own network, waits between two requests to one server, and reads no more than you ask for.

```ruby
require "htmseek/http"

PAGE = Htmseek::Http::Want.new(largest: 5_000_000, types: %w[text/html], robots: true)

client = Htmseek::Http::Client.new(pause: 2)          # one for each reading
reply  = client.get(address, PAGE)
Htmseek::Document.new(title:, text: words(reply.text), address: reply.address)
```

- `Want`: `largest` in bytes, unpacked (required); `types`, or any; `cut: true` for the first part of what is larger; `robots: true` to obey the server's `robots.txt` and the wait it asks for. Use that whenever you follow links.
- `Client.new`: `pause` seconds between two requests to one server, `longest` seconds for a whole answer with its redirects (60), `quiet` seconds to connect and to wait for more (20), `elsewhere: true` if a redirect may lead to another server. `client.post(address, form, want)` sends a form and follows no redirect.
- **Where it asks.** Only `http` and `https`, and only the public internet: private networks, this server's own addresses, and where clouds keep their keys are closed, whatever name or spelling leads there, also by a redirect. The administrator's setting `allow_intranet` opens the private networks and 100.64.0.0/10 for the whole installation; the server's own addresses stay closed. Every port of an open address may be asked, so that a plugin can read a wiki on port 3000 or a NAS on 8080; a plugin that wants less says so itself, as the web plugin does, which takes no address with a port. An address with a name or a password in it is refused.
- **Errors.** Let `Gone`, `Skip` and `Unavailable` pass: they are the core's. `Http::Refused` (with `status`) and `Http::Trouble` fail one document; in `list`, raise `Unavailable` for them. `Http::PROBLEMS` has all of them. Their messages show scheme, server and path of an address, never its query: put a key into the query, not into the path. How long a server wants to be left alone (`Retry-After` of a 429 or 5xx answer) is `wait` of `Unavailable` and `Trouble`. An `Unavailable` that you raise while you rescue one of them has it too.
- **Who is asking** is the setting `user_agent`, sent to every server.
- **Tests.** WebMock stops the request, but not the question for a server's number: `require "htmseek/http/made_up"` gives every name a made-up one, and `Htmseek::Http::Pace.forget` ends the waits between two tests.

## Errors

| Raise | When | What the core does |
|---|---|---|
| `Htmseek::Unavailable` | the place cannot be reached now | stops the whole reading. From `list`, nothing of it is stored. From `fetch`, what was stored until then stays, nothing is taken for gone, and the rest is tried [early](#how-often). With `wait:` (`raise Htmseek::Unavailable.new("closed for an hour", wait: 3600)`) the schedule does not ask before those seconds are over |
| `Htmseek::Gone` | from `fetch`: this document no longer exists | treats it as not listed. It is lost only if the listing is complete |
| `Htmseek::Skip` | from `fetch`: there is nothing to take of this document, such as a scan without text. The message is the reason, for people | does not count it as failed, keeps the reason, and does not ask for it again until its stamp differs. What was read of it before stays |
| `Htmseek::Skip.new(reason, keep: false)` | from `fetch`: a document that was read before has nothing any more, such as a note that was emptied | the same, and what was read of it before counts as deleted there |
| anything else | from `fetch` | fails that one document. The reading goes on, shows the first message, and the next reading tries again |

From `list`, any error fails the reading. Raise `Unavailable` with a sentence that helps: it is shown to people.

Do not raise `Unavailable` for one bad page. It ends the reading there, every time, for as long as that page is bad.

## What the core does with the answer

1. It compares keys and stamps with what it has. A new key is fetched, up to the limit. A known key with another stamp, or `nil`, is fetched and compared. **The limit does not apply to changed documents.**
2. It asks for twenty of them at a time, and stores those before it asks for the next.
3. A new document is stored, and HTM reads it afterwards, one at a time.
4. A fetched document with another text becomes a new version. Texts that differ only in white space are the same. Another title is another text. Another address, date, facet or detail is updated without a new version.
5. A document that is gone is marked so, and forgotten if the setting says `forget` and no other source lists it. It comes back if it is listed again.
6. If a complete listing is empty, or misses more than half of 10 or more documents, nothing is taken for gone. The Sources page asks a person.
7. A document that a person has forgotten is never brought back.

A source is read by one reading at a time.

## How often

An attached source is read as often as who attached it chose, and when somebody presses **Read now**. The form offers every 5, 15 and 30 minutes, every hour, every 3, 6 and 12 hours, every day, every 3 days and every week, but nothing shorter than your `shortest`: with the default of 6 hours, the choices begin at every 6 hours. Nothing is shorter than 5 minutes. A new source starts at your `every`.

A reading that broke off part-way, as `fetch` raised `Unavailable`, is tried again early: after 15 minutes, then after 1 and 4 hours, and never later than the source's next time. Such a try only goes on with what was begun, so it **may come sooner than your `shortest`, but not sooner than after one hour** when your `shortest` is longer than that. When the place said how long it wants to be left alone (`wait`), the schedule keeps to that, whatever else would be sooner. A source that is paused stays paused.

Readings and enrichers share two job threads. A source that takes long holds one of them. With a pause of 1 second and a limit of 200, one reading is more than 3 minutes.

A stored document is cut into pieces when it is longer than the core's `whole_up_to` setting. You do not need to cut it.
