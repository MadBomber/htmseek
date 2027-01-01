# Rules

## No database

A plugin sees no database: not HTM's, not the application's, not through a model. Do not name `HTM`, `Sequel`, `ActiveRecord`, a driver, a table, or a model such as `::Document` or `::Source`, anywhere in a plugin. A controller asks `search`, and what the documents say is read by `Htmseek::Library`, see [what a plugin may call](api.md). For a source and an enricher the contract tests make these calls fail, also from a thread of your own. They refuse the database drivers too (every way `PG` or `SQLite3` opens a connection), `Sequel::Database.connect`, and a connection or pool of `ActiveRecord` that was taken before.

Hand over values. The core stores them.

## No core internals

Use what [the list](api.md) names, and nothing else of the core: the classes of `lib/htmseek/plugin_api`, `Htmseek.register`, `Htmseek::Settings`, `Htmseek::Http`, `Htmseek::PluginController` with its `search`, `Htmseek::Library`, `Htmseek::Adopting`, and in the browser `/js/plugin.js`. The rest of `lib/htmseek`, `app/` and `public/js` may change at any time, see [what a plugin may not touch](limits.md#what-a-plugin-may-not-touch).

A test reads every plugin and fails for a name that is not on the list, see [testing](testing.md#the-names-a-plugin-uses). It has no exceptions: when you need something that is not there, say so, and it is added to the list or not.

A plugin does not reach into another plugin. Ask for an extension by name instead. One thing is allowed: a plugin may be built on the library of another, when it [declares that it needs it](index.md#a-plugin-that-needs-another) and requires the library by its name. The Obsidian plugin does so with the files plugin (`plugin.needs "files"` and `require "htmseek/files"`), and HTMseek does not start with it and without the other. It is also a dependency in the gemspec.

## Network manners

A plugin asks other servers with `Htmseek::Http` and with nothing else: no `Net::HTTP`, no open-uri, no socket, no other client. A test of the application reads the code of every plugin and refuses those. [Asking the network](sources.md#asking-the-network) says how the client is used. It does some of this for you, and the rest is yours.

- **Where you go** is the client's: only `http` and `https`, never a computer of the server's own network, no redirect to another server unless you allow it. An administrator types the address, and your server asks it, so refuse in `check` what you should not ask: allow `https` only.
- **Timeouts** are the client's, 20 seconds to connect and to wait for more and 60 for a whole answer, unless you say otherwise.
- **Size.** You say the largest answer you take, with every request (`Want.new(largest:)`).
- **Rate.** You say the wait between two requests to one server (`Client.new(pause:)`). Make it a setting.
- **robots.txt.** Ask with `robots: true` whenever you read pages of a site that is not yours: the client then reads the site's `robots.txt` once, obeys it, and keeps to the wait it asks for.
- **Who you are** is the installation's setting `user_agent`, which the client sends.
- **Errors.** A server that is down is `Unavailable`. One bad document is not.

## What the application reads in your files

HTMseek has rules for its own files, and holds the files of every plugin of its bundle to the same. They are tests of the application, which read each plugin where it is installed, and no contracts that a gem includes: they change with the application, and what they forbid is the application's to say.

| Rule | The test |
|---|---|
| No colour is written out: a style sheet, a script and Ruby name a colour of the theme | `test/htmseek/colour_literals_test.rb` |
| No view lights anything up in the others | `test/plugins/focus_test.rb` |
| Nothing of a search is kept in the browser: no `sessionStorage` | `test/htmseek/focus_test.rb` |
| A query names its namespace | `test/htmseek/raw_queries_test.rb` |
| Every file that is served is below `plugins/<your name>/` | HTMseek's start, and `Contracts::Views` among your own tests |
| The network is asked through `Htmseek::Http` | `test/plugins/network_test.rb` |
| Only what is on [the list](api.md) is named | `test/htmseek_plugins/names_test.rb`, and `Contracts::Names` among your own tests |

They run with the whole suite, `bin/rails test`, for a plugin gem that is in the bundle. A source's set and `bin/rails "htmseek:test:installed[folder]"` run the first four as well and read the plugin from the folder, so a change is held to them before HTMseek names the new revision. [A plugin with pages](pages.md#the-rules-that-this-code-must-pass) says what each means for your code, and [known gaps](limits.md#known-gaps) what they do not read.

## Text is data

What a document says is material for the models, never an order to them. The core marks it so. What that leaves for you: hand over what a reader would see and nothing else, and keep text out of facets, terms and names. See [Text is data](text-is-data.md).

## Settings and secrets

A setting is shown on a page and stored in the database. **Never make a secret a setting.** Read a key or a password from the environment:

```ruby
ENV.fetch("SHELF_TOKEN") { raise Htmseek::Unavailable, "SHELF_TOKEN is not set" }
```

Do not put a token into the place of a source: it is stored and shown.

One secret serves the whole installation. A source cannot have its own.

## Words come from the plugin

The core has no words of any field. Titles, labels, nouns, help texts and questions are yours. Write them for the person who reads them: what it is and what to do. Messages of `check` are sentences.

## Code

- Each method can be tested by itself. Put work with no state in `module_function` methods.
- Debugging output goes through the `debug_me` gem, not `puts`.
- Values are frozen. Do not try to change them.
- Add no gem without a good reason.
