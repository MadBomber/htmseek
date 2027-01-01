# Plugins: how a user gets them, and turns them on and off

A record of the discussion between Dewayne and Claude, begun 2026-12-31. **Settled the same day:** see Decided. The rest is how we got there. Earlier work on the same question: [issue #118](https://github.com/MadBomber/htmseek/issues/118).

- **Decided** means Dewayne said so.
- **Proposed** means Claude suggested it and nobody has agreed yet.


## The question

A plugin is a Ruby gem, `htmseek-<name>`. How does a user find one, get it, and turn it on or off while using HTMseek?


## Words

Much of the confusion so far comes from using one word for several steps. Proposed:

| Word | Meaning | What it costs to change |
|---|---|---|
| **Available** | published on rubygems.org, not on this machine | nothing, it is a search |
| **Installed** | the gem is on this machine | a download, and its code is trusted from then on |
| **Loaded** | its Ruby code is in the running process | a restart, in both directions |
| **Enabled** | HTMseek uses it | depends on question 1 |


## Decided

| Date | Decision |
|---|---|
| 2026-12-31 | **All six official plugins stay in the `Gemfile` and are always on.** Installed means on; removing the gem means off |
| 2026-12-31 | **There are no switches for plugins,** in the settings or elsewhere. Flipper is not used |
| 2026-12-31 | **No dynamic plugin processing.** HTMseek is a local-only application at this time: the user changes the `Gemfile` and runs Bundler to add or remove a plugin. Issue #118 is closed with this |

Replaced by these, all of 2026-12-31:

- Settings has a switch for each installed plugin (issue #118).
- The switches are a settings section of their own, `plugins`; one starts as on when its plugin is in the `Gemfile`. Built that day, never used by any code, and removed again without a commit.

`HTMSEEK_PLUGINS` stays as it is: it can leave a plugin out, such as one that stops the start.


## Facts

Read in the code or tried, unless marked otherwise.

**Today**
- All six official plugins are in the tracked `Gemfile`, from GitHub. None is published on rubygems.org.
- `HTMSEEK_PLUGINS` decides which are loaded. `config/application.rb` loads them before Rails is initialized.
- Saved settings are in PostgreSQL.
- `bin/dev` runs two processes, the web server and the jobs. Both load the plugins. When one ends, `bin/dev` stops the other.
- A plugin is made for one HTMseek: the first two numbers of the versions must match, or HTMseek does not start.
- `pubmed` needs `biomedical`; `obsidian` needs `files`.

**Ruby and Bundler**
- Ruby cannot unload a gem.
- Bundler hides every gem that is not in the bundle. The experiment in #118 found them by reading the gemspec files directly, in about 3 ms.
- `bundler/inline` does not fit: it resets Bundler and sets up only the gems in its own block, without HTMseek's `Gemfile.lock`.

**What is fixed when HTMseek starts**
- The routes of a plugin's engine, its files for the browser, its tables, and the folder of domain profiles.

**What is asked anew each time**
- Nearly everything else asks `Htmseek.registry`: the kinds of source, domains, themes, facets, views, enrichers, settings sections. The registry is a list of plugins and everything is worked out from that list.
- HTMseek already copes with a plugin that is missing: its sources stay attached and are not read, its documents are kept, and a collection whose domain is missing is read as General.


## Ways to do it

### Getting a plugin's gem

| | How | For | Against |
|---|---|---|---|
| A | The user adds a line to the `Gemfile` | works today; versions are locked | edits a tracked file; not for a person who does not know Ruby |
| B | HTMseek writes an untracked `Gemfile.plugins` with a lock of its own and runs `bundle install` | versions are resolved together and locked | a plugin can move the versions of HTMseek's own gems; one that does not fit must be caught and undone; not tried |
| C | `gem install`, by the user or by HTMseek; HTMseek finds the gem outside the bundle | closest to what #118 wants; cannot change HTMseek's own gems; one bad plugin is reported and the rest start | loads gems behind Bundler's back; the plugin's extra gems are not locked; not tried with the real plugins |

A `Gemfile` that scans for installed plugins was tried for #118 and was worse: it rewrites the lock silently and one plugin that does not fit stops the start. B differs, as it is written once when the user chooses, but shares some of the risks.

### Turning it on and off

| | How | For | Against |
|---|---|---|---|
| 1 | **Disabled is not loaded.** The choice is in a small file that is read at the start | a disabled plugin runs no code at all | every change restarts both processes |
| 2 | **Disabled is loaded and not used.** The registry leaves it out, and its routes answer "not found" | takes effect at once in both processes; the choice can stay in PostgreSQL with the other settings | its code is still in memory; the start-up items above need care; not tried |

With 2, only installing and removing a gem needs a restart.


### Flipper, as what holds the switches of way 2

[Flipper](https://github.com/flippercloud/flipper) 1.5.1 (December 2026, MIT) answers one question while the application runs: is this feature on? Read in its documentation and source, not tried in HTMseek.

| What plugins need | Flipper | HTMseek's own settings, today |
|---|---|---|
| Find, install or load a gem | no | no |
| A switch that counts at once, in both processes | yes, from a shared store | yes, each value is read when it is asked for |
| Kept in HTM's PostgreSQL through Sequel | yes, `flipper-sequel`, with two more tables | yes, `htmseek_settings` |
| Who changed it, and when | not who; the Sequel tables have times | yes, both |
| A default of on | no: what it does not know is off | yes |
| That one plugin needs another | no | no |
| On for one collection, person or group only | **yes**: anything with a `flipper_id` | no; only an attached source can have its own values |
| Reads each flag once in a request | yes, with its middleware | no; would have to be added |
| A page for it | `flipper-ui`, a page of its own look | the Settings page |
| Can be read before Rails starts | yes, with its file store (PStore) | no |

- Flipper does not replace A, B or C, and it does not make the registry skip a plugin. That work is the same with either.
- For a plain on or off, it repeats what the settings do.
- It is worth its place if a plugin should be on for some collections or people and not for others.


## Open questions

None. The decisions answer them, for as long as HTMseek is a local-only application. The questions as they stood:

1. When a user turns a plugin off, must its code be gone from the process, or is it enough that HTMseek does nothing with it?
2. Who are the users: people who are at ease with `gem install` in a terminal, or people who should be able to do all of it from the page?
3. May HTMseek name the six official plugins itself? #118 says nothing in HTMseek's source should; `config/plugins.yml` now does. If not, the switches are made from whatever is installed.
4. Should the six come with HTMseek, or does a new installation start with none?
5. May plugins by other people be offered? Anybody can publish a gem named `htmseek-something`, and installing it runs its code.
6. Does a plugin that was just installed start as on or off? #118 says off. The rule for the switches says on when it is in the `Gemfile`.
7. What happens when a user turns off a plugin that another one needs, or that a collection uses: refuse, warn, or turn both off?
8. What becomes of `HTMSEEK_PLUGINS`? The tests use it. It could win over the switches, as an emergency exit.
9. Is a plugin on or off for the whole installation, or should it also be possible for one collection or one person? For the whole installation the settings are enough; otherwise Flipper is the better choice.


## Proposed

From before the decisions; not to be built.

- Split the two steps: **installing is rare and needs a restart; enabling is frequent and should not.** That is way 2.
- Build way 2 first. It works with the `Gemfile` as it is today, and it does not depend on the choice between A, B and C.
- Before building it, a short experiment: turn each of the six off and on in a running HTMseek, and see what still shows.
- Keep the switches in HTMseek's settings unless question 9 is answered with "also for one collection or person". Ask for a plugin's state in one place, so that Flipper can be put behind it later.
- Then choose between B and C with an experiment on the real plugins.


## Discussion

### 2026-12-31

- Dewayne asked whether the rubygems.org search could list the `htmseek-*` gems for the user to choose from, and whether `bundler/inline` could add the chosen ones to the running HTMseek. The search can. `bundler/inline` cannot, for the reasons under Facts.
- Claude proposed a generated `Gemfile.plugins`, an automatic restart, and a small file read at the start. Claude had not read issue #118 then, which had tried a related way and preferred gems outside the bundle.
- Dewayne asked for a switch for each official plugin in the settings, first in `core`, then in a section of their own. Built; nothing reads them yet.
- Dewayne said there is still no good plan, and asked for this discussion.
- Claude noticed that enabling need not mean loading (way 2), as nearly everything asks the registry each time.
- Dewayne asked to look at Flipper. It fits way 2 and supports the idea of a switch that needs no restart, but it only holds the switches: see "Flipper" above. It raised question 9.
- Dewayne asked why a user must be able to turn plugins on and off dynamically at all. Claude's answer: nothing found so far makes it necessary. A source does nothing until it is attached to a collection, a domain until a collection picks it, a theme until a person picks it. Of the six, only Authors, an extension, acts in every collection. The needs that remain are rare: leaving out a plugin that stops the start (`HTMSEEK_PLUGINS=plugins:-web` does it), and hiding Authors. Proposed: **installed means on, and removing the gem means off**, without switches, `config/plugins.yml` or Flipper. This would change the decision for switches in #118, so it is Dewayne's to make.
- Dewayne asked how the core would load anything into its database with no plugin gems in the `Gemfile`. It could not. The core has no source: it starts, a collection can be made, and "Add a source" says "No source plugins are installed." Documents are stored only by reading a source, or by a plugin's task that adopts an older database. The one way without a gem is a plugin that is a folder in `plugins/`, which is empty as HTMseek comes. So **HTMseek needs at least one source plugin to be of use**, which bears on question 4. Proposed: `htmseek-files` always comes with HTMseek, as it needs no network and no account, and the others are chosen.
- Dewayne asked whether `htm-cli` can add information. Into HTM's database, yes: a text, a file or a folder, in any namespace. Into HTMseek, no: HTMseek finds documents through its own tables (`htmseek_documents`, `htmseek_versions`, `htmseek_pieces`), which `htm-cli` does not write, so what it stores does not appear as a document, even in a collection's namespace. What `htm-cli` does do for HTMseek is load MeSH. So a source plugin is still needed. Read in the code, not tried.
- **Dewayne decided: all six stay, always on, and the switches go.** The manual's four places that promised a switch say so now.
- Dewayne closed #118: no dynamic plugin processing will be done.
- Claude pointed out that closing #118 left one thing without a place: the tests that need HTMseek with a plugin installed are in HTMseek (`test/plugins/installed/<name>`), beside the plugins' own tests, which are in their repositories. Claude would have left them there. **Dewayne decided: they belong in the plugin's repository**, skipped when the gem is tested on its own and run when HTMseek is tested with its plugins. Tried with `htmseek-web`: they are in its `test/installed/`, each file begins with a guard (`Htmseek::Contracts::Installed`), and HTMseek's suite finds them in every plugin that is loaded. Then done for all six, and the copies in HTMseek removed.
