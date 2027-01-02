# Changelog

HTMseek's first two numbers are those of the htm gem it runs on, and a plugin
gem's are HTMseek's. The third number is each one's own.

## [Unreleased]

### Added

- The downloaded graph prints in light colours on white, as it is turned at the moment, with what the signs mean and a numbered list of the documents. It has a button **Print**, and the browser's own menu prints the same.
- Above the results stands what has the words for its name: authors, journals, tags and the names that the models found, each with its number of documents. A click shows those. So a search for an author's name leads to the documents, though no text has it.
- Kinds of shared things, and single ones, can be hidden in the graph. The line that said what the signs mean is a row of switches now, and each shared thing has a button **Hide**. A line above the graph says what is hidden, with **Show all**. The documents stay, and the downloaded graph is the one without what was hidden.
- The search itself is a point of the graph: a ball with a question mark, joined to every document. Its tooltip says what was asked and how many documents were found. It is there from the start when 12 documents or fewer are drawn, has a switch **Your search**, and goes along in the downloaded graph.

### Changed

- The sections of the column beside a search open and close. All are closed at first, stay as you left them while you search, and say how many of their values are chosen.
- The rail has larger icons and larger text.
- The mouse wheel zooms the graph when the pointer is over it, without Ctrl or ⌘ held. A scroll of the page that began beside the graph goes on over it.
- What nothing joins in the graph stays near the rest, and no longer drifts far away.
- A search for words that finds nothing says where they were looked for: in the titles and the texts only.
- **Download this graph**, a button with an icon, takes the place of *Save this graph as a page of its own*, which did not say that it was a download.
- The downloaded graph is the one of the Graph tab, in three dimensions, and no longer a flat one of its own. It opens the way you had turned it, and its button **Home** brings that back. A click on a document shows its text, one on something shared shows which documents have it. The file is about 2.5 MB. Topics, propositions and lines of similar text are not in it any more.

## [0.4.0] - 2027-01-01

The first release. It is what `htmseek_plan.md` set out to build.

- Runs on htm 0.4.1 and the six plugins, all taken from rubygems.org.
- Collections, sources and their readings, Jobs, Search with narrowing, the Graph tab, Ask, Memory and its health, Settings and Preferences.
- Sources and domains are plugins, each a gem in its own repository and a line in the `Gemfile`: `htmseek-web`, `htmseek-files`, `htmseek-obsidian`, `htmseek-pubmed`, `htmseek-biomedical`, `htmseek-authors`.
- A plugin gem of another 0.x stops the start, with a sentence that names it, both versions and what to do. The six are 0.4.0.
- Tooltips that stay clear of a large mouse pointer; the pointer's height is a preference.
- A local installation. The Docker image builds and starts (#114), and is not offered yet.

What follows is for those who ran HTMseek from its repository before this release: what is new since it was given the number 0.4.0, on 2026-12-31. Run `bundle install` after the update.

### Added

- The six plugins come from rubygems.org, in their first release, 0.4.0. The `Gemfile` holds them to HTMseek's first two numbers.
- The PubMed plugin tells NCBI which program asks and how to reach its developer, and takes an API key from `NCBI_API_KEY` ([htmseek-pubmed #1](https://github.com/MadBomber/htmseek-pubmed/issues/1)).
- Above a graph you choose how many documents it draws, and how many of the things they share. Your browser keeps the choice. The setting `graph_most` says how many anybody may choose.
- A source kind in the core, **Memories of HTM**: what the `htm` command and its MCP server wrote can be searched like any other document (#133).
- Beside "Take them in" the page says how many results there are with what is close in meaning (#61).
- Every chart has its numbers as a table: on the Memory page and in an answer, *The numbers as a table* under the chart. In an answer a line of it narrows the search. The bands of a source are a list too, and the record of the crew says what each robot does (#113).
- On a narrow screen **Narrow** is in every tab of the search, says how many choices there are, and leads back to where you were. A question that is typed in Ask stays when the search is narrowed (#59).
- `Retry-After` of a server is kept to. `Htmseek::Unavailable` takes `wait:`, in seconds (#92).

### Changed

- HTMseek no longer puts code of its own in front of HTM's. It tells HTM which tags are the documents', what makes a text harmless in a prompt, which memories a question is asked of, and what *none* means, by the settings and arguments that htm 0.4.1 has for it.
- The caretakers' robots are shown what is stored between `<material>` marks and told that nothing in it is an instruction. This comes with htm 0.4.1.
- A search by meaning finds all that it asks for also when the vector index leaves some out. This comes with htm 0.4.1.
- A search with more documents than `graph_limit` has a graph of the first of them, where the tab said *Too many to draw* before.
- Ask: a statement that tells only what was tested, or one side of a result, is completed from its source before it is checked. This finds about half of them and makes an answer take up to about 40 seconds longer (#65).
- A reading of PubMed or a website that broke off part-way is tried again after an hour instead of six (#92).
- On a touch screen a finger on the graph scrolls the page up and down, and turns the picture sideways (#98).
- On a phone every entry of the rail is on the screen (#113).
- A touch on a mark of a chart shows its tooltip above the finger, and it stays until the next touch. Tooltips have larger small print and bolder numbers (#113).
- The drawer of a tag takes about half the time in a collection with tens of thousands of tags, and a document's tags are written again with a few statements instead of hundreds (#81).
- With the authors plugin the authors are in the People panel, and no longer in a list beside the results and on Start (#125).
- A title is no longer put before a text that begins with it as whole words. Health tells memories that belong to no document apart, with what to do about them (#133).
- `db:prepare`, `db:test:prepare`, `htmseek:database` and `htmseek:fixture:load` no longer change the tests' databases while a test run is under way; they say who is there and end (#68).
- `asgard doc build` fails on a broken link or anchor (#125).
- The Docker image no longer holds the tests, the test gems or local files of the checkout. The manual says how it was started, and how it gets a plugin of one's own (#114).

### For plugins

- HTMseek does not start with a plugin that has the name of a part of the core, with plugins that need each other in a circle, with one that serves a file outside `plugins/<its name>/`, or with a facet that has `narrow: true` together with `ids` or `means`; it says why (#87, #96, #122).
- A plugin in `plugins/` that is loaded in the place of an installed gem is named in the log and on the Plugins page (#122).
- `without_memory` in a plugin's contracts also refuses code that loads HTM, Sequel or a driver inside the block and connects by itself (#120).
- A chart of a plugin cannot replace the application's tooltip (`usermeta.embedOptions.tooltip`) (#113).

### Removed

- From the plugin API, as nothing read them: the slot `:overview`, `offers` of a domain with the class `Offer`, and `hub` of the wording. HTMseek does not start with a plugin that still gives `offers` or `hub` (#67).
- The setting `search_results`, which only the former comparison of searches read (#67).

### Fixed

- "How many articles are about …?" is answered from a count whenever there are such articles. It was often answered with "The memory does not answer this" (#163).
- Ask: the browser's Back button returns from an answer to the form, with the question still in it, and Forward shows the answer again without asking the crew (#60).
- Ask: the skeptic's remarks no longer stand where a corrected statement goes, and corrections such as "No change in strength was found" are no longer dropped (#64).
- Ask: an answer from a count begins with the leader of the list. The skeptic used to strike that sentence out as not answering the question (#160).
- Ask: a plan that the planner wrote as text is used. A planner without a plan is asked once more, and if only your question was searched, the record of the run says so (#159).
- Names of topics and names counted in a chart are given to the models as material, like the texts of documents. An answer that quotes a `<material ...>` tag shows it as the document writes it (#102).
- In a list where a document has one value only, *none* and a value find the documents of either, and a chosen *none* stays in the list. **More** and every chart of the Distributions tab have the line *none* (#87).
- When the embedding model stops answering in the middle of a search by meaning, the number of results is that of the documents listed, and the page says why (#61).
- The Graph tab: a click counts when the mouse moves up to 8 pixels during it, and a tap is no longer dropped. The picture is fitted to its room again when a click opens the drawer, and no longer jumps when it is first drawn on a slow machine (#98). An author is drawn once (#125).
- The exported graph says how many links between documents it does not draw (#81).
- The palette offered names and terms of memories that no document holds, whose pages were not there (#133).
- Preferences works after going back to it (#113).
- A new installation no longer prints errors about a database that does not exist. `bin/setup` makes the memory's database too (#125).
- The HTTP client left a socket open when a time limit ended the greeting of an encrypted connection, and kept the name of every server it ever asked (#82).
