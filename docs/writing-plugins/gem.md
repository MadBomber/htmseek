# The gem: repository, CI and release

[Your first plugin gem](first-source.md) ends with a folder that HTMseek loads. This page is about what makes it a gem that others can use: what is in the package, the files beside the code, the tests in CI, and a release.

The commands here are plain ones, of git, RubyGems and HTMseek. The six plugins that come with HTMseek wrap the same commands in a task file for the owner's own task runner; [below](#the-task-file-of-the-plugins-that-come-with-htmseek) says what it does, and you need neither it nor a `Rakefile`.

## Beside the code

- **`README.md`** says what the plugin adds, which state of HTMseek it is built against (HTMseek is no gem, so the gemspec cannot depend on it; the version's [first two numbers](index.md#the-version) say which HTMseek it is for), how it is installed, and how its tests are run.
- **`docs/manual.md`** is for the people who use HTMseek, not for those who write code: what appears in the application with this plugin, what it needs outside the application, what a first reading does and costs, what a refusal means, what happens when it is removed, and what is not built. HTMseek's manual links to it at that path. Those of the six plugins are examples: [websites](https://github.com/MadBomber/htmseek-web/blob/main/docs/manual.md), [authors](https://github.com/MadBomber/htmseek-authors/blob/main/docs/manual.md).
- **`CHANGELOG.md`** names each version with its date, and "not released" until it is.
- **`.rubocop.yml`** names the application's style, see [the walk-through](first-source.md#8-the-style).
- **`.gitignore`** leaves out what is built and what a machine leaves behind. Have it before the first `git add`:

`htmseek-pages/.gitignore`

```
/pkg/
/*.gem
/tmp/
.DS_Store
```

- **No `Rakefile`, and no `Gemfile`** unless the plugin [needs another](#a-plugin-gem-that-needs-another) that is not released.

With these the folder becomes a repository. From HTMseek's folder, where the walk-through ended:

```sh
cd ../htmseek-pages
git init
git add .
git commit -m "feat: the pages of a sitemap as a source"
cd ../htmseek
```

## What the package holds

`spec.files` in the gemspec is all that the plugin is made of, not only Ruby:

| The plugin has | The list needs |
|---|---|
| code and settings | `lib/**/*.rb`, `config/**/*.yml` |
| a domain | its profiles, which `config/**/*.yml` covers |
| controllers and routes | `app/**/*.rb`, `config/**/*.rb` |
| scripts and style sheets | `public/**/*.{js,css}` |
| tests | `test/**/*.rb`, and every fixture that is no `.rb`: `.mjs`, JSON, a PDF, a made-up folder of notes |
| the manual and the rest | `docs/manual.md`, `README.md`, `CHANGELOG.md`, `LICENSE` |

Two things are easy to miss. `test/**/*` leaves out every name that begins with a dot, such as a hidden file of a made-up folder, unless the glob is given `File::FNM_DOTMATCH`. And Bundler checks out the whole repository, so nothing is missed while the gem is fetched from there: only the built package shows what the list leaves out.

The tests go with the gem. HTMseek runs the tests that a plugin gem of its bundle brings, and its own tests of a plugin may use something of them, as those of websites use the made-up website of `test/web_case.rb`.

Build the package, unpack it, and run the plugin's tests from the unpacked folder:

```sh
cd ../htmseek-pages
gem build htmseek-pages.gemspec
gem unpack htmseek-pages-0.4.0.gem --target pkg
cd ../htmseek
bin/rails "htmseek:test:plugin[../htmseek-pages/pkg/htmseek-pages-0.4.0]"
```

The count of runs must be the one of the folder itself.

**A package must not hold what git does not track.** The gemspec takes its files from the disk, so a file that a Mac or an editor left in a packaged folder goes into the gem unseen. This prints every file that would be packaged and is not tracked, and nothing when all is well:

```sh
cd ../htmseek-pages
ruby -e 'puts Gem::Specification.load("htmseek-pages.gemspec").files - `git ls-files -z`.split("\0")'
```

The gemspec keeps its glob, and does not ask git: a checkout by Bundler and an unpacked package are plugins too, and have no git.

## CI

A gem's CI checks HTMseek out beside the gem and runs HTMseek's commands in its folder: the same that you run by hand. This is the workflow of `htmseek-web`, with the names changed and without the set, which a source from elsewhere [does not have](testing.md#a-sources-set) in HTMseek's `develop`:

```yaml
name: CI

on:
  pull_request:
  push:
    branches: [ main ]
  # Once a week, so that a change of HTMseek's develop that breaks this plugin is noticed without a push here
  schedule:
    - cron: "23 5 * * 1"
  workflow_dispatch:
    inputs:
      htmseek_ref:
        description: The branch, tag or commit of MadBomber/htmseek to test in
        default: develop

env:
  RUBY_VERSION: "4.1.0"
  HTMSEEK_REF: ${{ inputs.htmseek_ref || 'develop' }}

jobs:
  test:
    runs-on: ubuntu-latest
    env:
      RAILS_ENV: test
    steps:
      - name: Install packages
        run: sudo apt-get update && sudo apt-get install --no-install-recommends -y libpq-dev libxml2-dev libxslt1-dev

      - name: Check out the plugin
        uses: actions/checkout@v7
        with:
          path: htmseek-pages

      - name: Check out HTMseek
        uses: actions/checkout@v7
        with:
          repository: MadBomber/htmseek
          ref: ${{ env.HTMSEEK_REF }}
          path: htmseek

      - name: Set up Ruby, with the application's gems
        uses: ruby/setup-ruby@v1
        with:
          ruby-version: ${{ env.RUBY_VERSION }}
          bundler-cache: true
          working-directory: htmseek

      - name: Lint in the application's style
        working-directory: htmseek
        run: bin/rubocop --config ../htmseek-pages/.rubocop.yml ../htmseek-pages

      - name: Run the plugin's own tests
        working-directory: htmseek
        run: bin/rails "htmseek:test:plugin[../htmseek-pages]"
```

This file was not run for the made-up gem of this guide, which has no repository. Its two commands are the ones of the walk-through.

- **It runs on a push, once a week, and by hand.** The weekly run is how you notice that HTMseek's `develop` left your plugin behind. By hand, `htmseek_ref` names another branch of HTMseek: that is how a change that needs both sides is proved before either is merged.
- **A database** is needed for more than the plugin's own tests: a domain's contract and a made-up search load the application, which asks for one under CI, and the set and the installed tests write to it. Then the job needs a PostgreSQL service with `pgvector`, `HTMSEEK_DATABASE_URL`, and `bin/rails db:test:prepare htmseek:database htmseek:fixture:load` before the tests. The workflows of [`htmseek-biomedical`](https://github.com/MadBomber/htmseek-biomedical/blob/main/.github/workflows/ci.yml) and [`htmseek-authors`](https://github.com/MadBomber/htmseek-authors/blob/main/.github/workflows/ci.yml) have all of it.
- **A browser.** A runner has no graphics card, and its Chrome draws HTMseek's pages (WebGL) with its own software, so tests in a browser run there. A plugin that has none of its own can leave out those of HTMseek with `HTMSEEK_BROWSER_TESTS=no`; they are counted as skipped then.

## A plugin gem that needs another

It names the other in the gemspec, `spec.add_dependency "htmseek-files", "~> 0.4.0"`, and declares it with `plugin.needs`, see [a plugin that needs another](index.md#a-plugin-that-needs-another). While the other is not released, the gem's own `Gemfile` needs a line for it, `gem "htmseek-files", github: "MadBomber/htmseek-files"`, since a gemspec cannot say where a gem is fetched from. That `Gemfile` has nothing else, and goes when the other is released.

What the application says when a needed plugin is missing is a test of the application and none of the gem: it starts a process without Bundler, which cannot find a gem by its name.

## The plugins that come with HTMseek

This part is about the six gems that HTMseek's own `Gemfile` names. A plugin from elsewhere is not locked by HTMseek and can skip it.

### The version that HTMseek names, and the gem's `main`

HTMseek's `Gemfile.lock` names one released version of each plugin gem. That is what an installation runs and what the application's gate tests. The gem's own CI tests the head of its `main` against the application's `develop`. So each side notices when the other has left it behind, and neither is changed by the other's merge.

The rule: **`develop` of the application is never red**, so its lock always names a version that passes with it. The version moves with a pull request of the application that runs `bundle update htmseek-<name>`. The gem's `main` may be ahead of the lock for as long as nothing in the application needs what is new.

A change that needs both sides:

1. A branch in each. In the application's branch, test with the gem's branch from its folder: `bin/rails "htmseek:test:plugin[../htmseek-web]"` and `bin/rails "htmseek:test:source[web,../htmseek-web]"`, or for a plugin without a set `bin/rails "htmseek:test:installed[../htmseek-authors]"`. In the gem's pull request, start its CI by hand with `htmseek_ref` set to the application's branch: that run is the proof, the one against `develop` may be red.
2. **The gem is merged first.** Its `main` is then red against `develop` when the change needs the new core; that is expected, and it is the only thing that is red.
3. **The gem is released,** with the next third number. HTMseek takes its plugins from rubygems.org, so what is only merged does not reach it.
4. The application's pull request carries its change and the new lock together. Its gate is green at once, since the lock names the released version.
5. After that merge, start the gem's CI on `main` once: it is green again.

When the old version of the gem passes with the new core, the application may be merged first and the lock moved later; when the new gem passes with the old core, there is no red at all. Make changes so, where you can: add to the core before a gem uses it, and take away from it only after no locked version does.

### The task file of the plugins that come with HTMseek

Each of the six has a file `.loki` and no `Rakefile`. It is read by `asgard`, the task runner of the owner's workspace, which is not published; the file is there to be read. Its tasks call the commands of this page in a checkout of HTMseek (`HTMSEEK_APP`, the folder beside the gem unless named):

| Task | What it runs |
|---|---|
| `asgard test` | `bin/rails "htmseek:test:plugin[<the gem's folder>]"` |
| `asgard quality` | every gate: the plugin's own tests; then the set of a source, or for a plugin without one the application's tests of it as it is installed; RuboCop in the application's style; the spelling; and the check that the package holds only what git tracks, and all of it that is in `lib`, `app`, `config`, `public` and `test` |
| `asgard build` | the same, then `gem build` into `pkg/` |
| `asgard install` | puts the built package among the gems of the machine |
| `asgard release` | see below |

## Releasing

The six gems are on rubygems.org since 0.4.0, and HTMseek takes them from there. Nobody releases one of them without the owner's word.

A release, in plain commands, of a gem that is on its `main` with nothing uncommitted:

1. **The order.** A gem that another needs is released first: `htmseek-biomedical` before `htmseek-pubmed`, `htmseek-files` before `htmseek-obsidian`. Once the needed gem is on rubygems.org, the `github:` line for it leaves the other's own `Gemfile`, and with it the `Gemfile`.
2. **Before.** `CHANGELOG.md` names the version with its date and no longer "not released", `lib/htmseek/<name>/version.rb` has the number, and the README says which state of HTMseek the version is built against. The number's first two parts are HTMseek's, see [the version](index.md#the-version): for HTMseek 0.4 a plugin is released as 0.4.0, then 0.4.1, and when HTMseek becomes 0.5 as 0.5.0, also when nothing in it had to change. A gem that needs another plugin gem names it with the same two numbers, `"~> 0.4.0"`. Remember what [a new number](index.md#the-version) does to the sources.
3. **The tests,** against HTMseek's `develop`: the plugin's own, the application's with it, RuboCop.
4. **The package:** build it, see that it holds no file that git does not track, unpack it and run the tests from the unpacked folder, as [above](#what-the-package-holds).
5. **Tag and push:** `git tag v0.4.0`, `git push`, `git push origin v0.4.0`, `gem push htmseek-pages-0.4.0.gem`. Give the gemspec `"rubygems_mfa_required" => "true"` and `"allowed_push_host" => "https://rubygems.org"` in its `metadata`, so that a second factor is asked for and the gem cannot be pushed elsewhere by mistake.
6. **In HTMseek afterwards:** the gem's line in the group `plugins` of the `Gemfile` names a version and no repository, `gem "htmseek-pages", "~> 0.4.0"`, then `bundle install`.

`asgard release` in a gem of the six does 3 to 5: it refuses every branch but `main`, runs every gate and builds, asks, refuses a tree with changes and a tag that is there already, and then tags, pushes and runs `gem push`. The tag is pushed before the gem: when `gem push` fails, push the package by hand, as a second `asgard release` stops at the tag.

**A package that you built and installed yourself** (`gem install`, `asgard install`) is what HTMseek runs on that machine, when its number is the one in `Gemfile.lock`: Bundler finds it there and fetches nothing. So uninstall it when you have looked, `gem uninstall htmseek-pages`, and run `bundle install`.
