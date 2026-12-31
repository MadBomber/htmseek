# Domains and themes

## Domains

A domain says how a collection's documents are read: which kinds of name HTM extracts, what the words on the pages are, how relations are recognised. Each collection picks one. The core has one, *General*.

The smallest one is the made-up plugin `garden` of the application's tests, in `test/fixtures/plugins/garden`. The gem [`htmseek-biomedical`](https://github.com/MadBomber/htmseek-biomedical) is a full one.

```ruby
plugin.domain Htmseek::Garden::DOMAIN
```

| Member | Required | What it is |
|---|---|---|
| `name`, `title` | yes | |
| `profiles` | yes | names of HTM profiles: HTM's own, yours, or another plugin's |
| `profile_dir` | | folder with your profile files (`*.yml`) |
| `kinds` | | `EntityKind.new(type:, label:, plural:, place:, asked:)`. `type` is as in the profile. `place` is 1 to 8, the colour in the palette; `nil` is drawn neutral |
| `relations` | | `Relations`: cues that read a relation from the words between two names |
| `wording` | | `Wording`, the words of the pages and the robots, see below |
| `questions` | | `QuestionForm`s that the relations can answer |
| `offers` | | `Offer`s, **not used any more**: the questions of a page that is gone. The examples to start from are `examples` of the wording and `questions` |
| `briefing` | | `Briefing`: what only the robots are told |
| `vocabularies` | | as for [sources](sources.md#vocabularies) |
| `authorities` | | names of the profile's authorities with their titles |

The words of a field come from its domain. The word for one text comes from the [sources](sources.md#about).

| `Wording` member | Default | What it is |
|---|---|---|
| `reader` | `"reader"` | who asks: "medical researcher" |
| `documents` | `"documents"` | what is read, in the plural |
| `mentions` | `"names"` | what is named in them, in the plural. The robots are told this |
| `looked_up` | `nil` | the same as the page says it of the *Cataloguer* robot's job; `nil`: `mentions` |
| `examples` | `[]` | searches and questions to try |
| `subject` | `nil` | what a question may be about; `nil`: anything |
| `hub` | `nil` | a name that nearly every text has. Nothing in the core shows it at present |
| `dated` | `nil` | an example of a day that a text names beside its own, used by the Memory view |

The members of the small classes are explained in `lib/htmseek/plugin_api/`: `domain.rb`, `relations.rb` and `wording.rb`.

A profile file is HTM's own format, described in HTM's documentation. Its file name is the profile's name, so no two plugins can bring a file of the same name. A file with the name of one of HTM's own profiles takes its place. A minimal one:

```yaml
name: garden
description: Plants, what eats them and what they grow in

entity_types:
  - name: plant
    description: A plant by its common or scientific name, e.g. hosta
  - name: pest
    description: An animal or disease that harms plants, e.g. slug

predicates:
  - name: eats
    subject: [pest]
    object: [plant]
    description: The pest feeds on the plant
```

Every `type` of a kind, question and offer, and every predicate of your relations, must be in the profile. A domain never names a colour.

## Themes

A theme is a set of colours. Each person picks one.

```ruby
plugin.theme Theme.new(name: "moss", title: "Moss", scheme: :dark,
                       tokens: { "field" => "#0b120c", "panel" => "#121c14", ... },
                       palette: %w[#7cc36a #e2924a #4fb8a6 #d8b13c #dd7fb0 #6fa8e0 #b09ae8 #e57b72])
```

`scheme` is `:dark` or `:light`. `palette` is eight different colours, `c1` to `c8`, for kinds of names. `tokens` needs every one of these, each as `#rrggbb`:

```
field panel raised hover line line-strong ink ink-2 ink-3 document entity tag proposition robot
good warn bad link ramp-1 ramp-2 ramp-3 ramp-4 ramp-5 ramp-6 ramp-7
```

The contrast of `ink` on `field` must be at least 4.5 to 1, and of each palette colour on `panel` at least 3 to 1. The copy to start from is `MOSS` of the made-up plugin `garden`, in the application's `test/fixtures/plugins/garden`.

`/themes.css` is made from all themes, and the theme switch lists them. In your own CSS use `var(--ink)`, `var(--c1)` and so on.

## Extensions and tables

`plugin.extension "authors", title: "Authors"` declares an ability that an enricher can ask for with `needs_extension`.

`plugin.tables(prefix: "shelf", migrations: folder)` registers your own tables with HTM's database. Their names begin with the prefix and `_`. The migrations are `HTM::Migration` classes and only run forward. No plugin that comes with HTMseek has tables, so treat this as [untried](limits.md).
