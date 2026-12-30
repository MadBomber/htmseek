# Rules

## No database

A source and an enricher see no database: not HTM's, not the application's, not through a model. Do not call `HTM`, `Sequel`, `ActiveRecord`, or a model such as `::Document` or `::Source`. The contract tests make these calls fail, also from a thread of your own. They refuse the database drivers too (every way `PG` or `SQLite3` opens a connection), `Sequel::Database.connect`, and a connection or pool of `ActiveRecord` that was taken before.

Hand over values. The core stores them.

## No core internals

Use what these pages name: the classes of `lib/htmseek/plugin_api`, `Htmseek.register`, `Htmseek::Settings`, `Htmseek::PluginController`. The rest of `lib/htmseek` and `app/` may change at any time.

A controller of a plugin that needs the collection's documents has to use the core's internals today, see [limits](limits.md).

A plugin does not reach into another plugin. Ask for an extension by name instead. One thing is allowed: a plugin may be built on the library of another, when it [declares that it needs it](index.md#a-plugin-that-needs-another) and requires the library by its name. The Obsidian plugin does so with the files plugin (`plugin.needs "files"` and `require "htmseek/files"`), and HTMseek does not start with it and without the other. With step 7.1, when a plugin becomes a gem, that is also a dependency of the gem.

## Network manners

The core does none of this for you.

- **Timeouts.** Set one for connecting and one for reading. A reading has no time limit of its own.
- **Size.** Stop when an answer is larger than you expect.
- **Rate.** Wait between requests. Make the wait a setting.
- **robots.txt.** Before you read pages of a site that is not yours, read its `robots.txt` once per reading and obey it, also its wait.
- **Who you are.** Send a `User-Agent` that names your plugin.
- **Where you go.** An administrator types the address, and your server asks it. Allow `https` only. Do not follow a redirect or a link to another server. Do not ask addresses inside your own network unless that is what the plugin is for.
- **Errors.** A server that is down is `Unavailable`. One bad document is not.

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
