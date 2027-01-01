# Distributions

The **Distributions** tab of a search shows how the documents that match spread. Its charts are about the same documents as the list of results, and say the same numbers as the column beside them.

![The Distributions tab: the documents by year as bars, and a grid of the names they have, by year](../images/distributions.webp)

## The charts

| Chart | Shows |
|---|---|
| These documents over time | how many there are of each year. In colour: the documents of the search. Behind them: the whole collection |
| What they name, and when | a grid. Each row is a name, each column a year, and a square says in how many documents of that year the name is |
| One for each facet | the most frequent values, such as the folders |
| One for the tags of a source | the most frequent tags |
| Charts of plugins | what the plugin says it shows. *Who keeps coming back?* is a chart of `htmseek-authors` |

A sentence under each title says the main thing in words: *2024 has the most, 7.*

## A mark narrows the search

- Click a **bar** to narrow the search by its value.
- Click a **year**, or drag over several.
- Click a **square** of the grid to narrow by its name and its years.

A click on a chosen value lets it go. The browser's Back button undoes a step.

## Table and Save

**Table** shows the numbers of a chart as a table instead of the picture. Press it again for the picture. Use it when you cannot point at a mark, or when you want the numbers.

**Save** opens a small list: **Save as SVG**, **Save as PNG**, and **Show the Vega spec**, which is the chart's description for people who work with such charts.

## Pointing at a mark

A mark says its value when you point at it. This tooltip follows the pointer, and stays above it or below its foot, as you chose on [Preferences](preferences.md).

## Reading them with care

- **Counts are about your collection.** More documents in 2024 than in 2026 means that your sources have more of 2024. It says nothing about the world.
- **A name is counted where the models found it.** They miss some.

## Known

A chart whose numbers are all the same can label its axis `0.000000` where it should say `0` ([issue #110](https://github.com/MadBomber/htmseek/issues/110)).
