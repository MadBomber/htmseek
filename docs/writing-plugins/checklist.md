# Checklist

A plugin is done when all of this is true.

## Behaviour

- [ ] The contract tests of every hook it uses pass.
- [ ] Every endpoint that asks `search` passes `accepts_a_query`.
- [ ] `check` refuses what the plugin should not ask, in sentences, without network.
- [ ] A server that is down raises `Unavailable`. One bad document does not.
- [ ] `complete` is `true` only when everything is listed, also not after a page or depth limit.
- [ ] The stamp changes when the document changes, and only then.
- [ ] Keys never change for a document that stays.
- [ ] A second reading of an unchanged place brings nothing.

## Manners

- [ ] Timeouts, a size limit, a wait between requests, a `User-Agent`.
- [ ] `robots.txt` is obeyed, if it reads websites.
- [ ] No secret in a setting or in the place of a source.
- [ ] No database, and nothing of the core that is not on [the list](api.md): `Contracts::Names` passes for its folder and its tests.
- [ ] The network is asked with `Htmseek::Http` only.
- [ ] A plugin it does not work without is declared with `plugin.needs`.

## People

- [ ] Every setting has help. Every label and message is plain.
- [ ] Facets have the right types; the first narrowing text facet is the one to show beside titles.
- [ ] Views use the theme's colours and work in a dark and a light theme.
- [ ] `docs/manual.md` says what the plugin adds, for those who use HTMseek, and the README links to it.

## Proof

- [ ] No test uses the real network.
- [ ] In a checkout of HTMseek, with the folder of the gem: `bin/rails "htmseek:test:plugin[folder]"` and `bin/rubocop --config folder/.rubocop.yml folder` pass.
- [ ] With the gem in that checkout's bundle, `bin/rails test` passes: the core's tests with your plugin, the names it uses, and the [rules for its files](rules.md#what-the-application-reads-in-your-files). For a source, its set passes too: `bin/rails "htmseek:test:source[name,folder]"`.
- [ ] The built package holds every file of the plugin and none that git does not track, and the tests pass from the unpacked package, see [the gem](gem.md#what-the-package-holds).
- [ ] Its CI runs the first of these against HTMseek's `develop`.
- [ ] You attached it to a collection, read it, changed something at the place, and read it again.
- [ ] You wrote down every place where the core would have to change. That list is welcome.
