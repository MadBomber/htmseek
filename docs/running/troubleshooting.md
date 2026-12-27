# Troubleshooting

## On the Feeds page

**"Nothing runs the imports"**
:   The jobs aren't running. Start everything with `bin/dev`, or only the jobs with `bin/jobs`.

**"The models do not answer"**
:   The page names the reason. Start the server in LM Studio (`lms server start`) and check that the model it names is there. The atlas tries again every five minutes by itself.

**Articles wait, and nothing happens**
:   Is the feed paused? Waiting articles of a paused feed are left alone. Otherwise the next one starts within a minute.

**"PubMed could not be read"**
:   Open the feed's link in a browser. If it shows nothing, create the feed anew on PubMed and change the link.

**"must be a PubMed search feed"**
:   Only links that start with `https://pubmed.ncbi.nlm.nih.gov/rss/search/` are taken. The address of a search page is not a feed; use *Create RSS*.

**An article I expect is missing**
:   Perhaps it is still left for the next reading, or the feed lists fewer items than the search has. See [the number of items](../managing/feeds.md#add-a-feed).

## In the views

**"The atlas is empty"**
:   No article has been read yet. Add a feed and wait a minute or two.

**New articles don't show**
:   They appear after every tenth and at the end. Then reload the page.

**Topics changed**
:   They are worked out anew when articles arrive.

**The first visit after a start is slow**
:   Topics, layout and the map are being calculated. Afterwards it is quick.

**"Both together" is slow**
:   A model reads your question first. Reading articles at the same time slows it further.

**The graph is slow**
:   Switch off *Propositions* and *Similar text*, or pause it.

## In Ask

**"The robots are answering someone else's question"**
:   The crew takes one at a time. Try again in a minute or two.

**No answer in memory**
:   The atlas has nothing on it. Try other words, or look with [Search](../using/search.md).

## On the command line

**A database name "does not match expected"**
:   HTM wants `<service>_<environment>`, the service being `pubmed_atlas` unless `ATLAS_SERVICE_NAME` names another. Name it so in `ATLAS_DATABASE_URL`.

**"server does not support SSL, but SSL was required"**
:   Add `?sslmode=prefer` to `ATLAS_DATABASE_URL`.

**The copy of a database is refused: "being accessed by other users"**
:   Close everything that is connected to the original.

**The pages look outdated after a change to the code**
:   `assets:precompile` was run in development. Remove `public/assets`.

More is in the logs: `log/development.log`, or the terminal in production.
