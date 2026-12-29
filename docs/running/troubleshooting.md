# Troubleshooting

## On the Sources page

**"Nothing runs the imports"**
:   The jobs aren't running. Start everything with `bin/dev`, or only the jobs with `bin/jobs`.

**"Nobody does a part of the work"**
:   Your `config/queue.yml` is from an older version. Add the queues that the page names, as in the file that HTMseek brings, and start the jobs again.

**"The models do not answer"**
:   The page names the reason. Start the server in LM Studio (`lms server start`) and check that the model it names is there. HTMseek tries again every five minutes by itself.

**Articles wait, and nothing happens**
:   Is the source paused? Waiting articles of a paused source are left alone. Otherwise the next one starts within a minute. After a crash it may take some minutes until lost steps are found.

**"PubMed could not be read"**
:   Open the source's link in a browser. If it shows nothing, create it anew on PubMed and change the link.

**"must be a PubMed search feed"**
:   Only links that start with `https://pubmed.ncbi.nlm.nih.gov/rss/search/` are taken. The address of a search page is not a feed; use *Create RSS*.

**An article I expect is missing**
:   Perhaps it is still left for the next reading, or the feed lists fewer items than the search has. See [the number of items](../managing/sources.md#add-a-source).

**"The work of the models is held"**
:   An administrator holds it, for all collections. An administrator lets it go on on the page [Jobs](jobs.md).

## On the Jobs page

**"No worker was heard from"**
:   The jobs aren't running. Start them with `bin/jobs`, or everything with `bin/dev`.

**"The job was lost"**
:   The step was started several times and never came to its end. Use *Run again*. If the jobs stop each time, look in the log what happened to them, and leave that document alone.

**A failure comes back after "Run again"**
:   The reason is beside it. A text that is too long for a model, for example, stays too long.

## In the views

**"There is nothing here yet"**
:   No article has been read yet. Add a source and wait a minute or two.

**New articles don't show**
:   They appear after every tenth and at the end. Then reload the page.

**The first visit after a start is slow**
:   What is counted of the collection is being calculated: the numbers beside the filters, the distributions, the layout of the graph. Afterwards it is quick.

**What is close in meaning comes late**
:   A model reads your words first. Reading articles at the same time slows it further.

**The log says that the index of the vectors finds less than there is**
:   Run `VACUUM nodes;` on the memory database (if the warning stays, `REINDEX INDEX CONCURRENTLY idx_nodes_embedding;`); until then the Memory view and "documents like this" are slower. If neither helps, and the collection is small beside another whose memories are alike, it is no fault: the index is one for all collections, and nothing needs to be done.

## In Ask

**"The robots are answering someone else's question"**
:   The crew takes one at a time. Try again in a minute or two.

**No answer in memory**
:   HTMseek has nothing on it. Try other words, or look with [Search](../using/search.md).

## On the command line

**A database name "does not match expected"**
:   HTM wants `<service>_<environment>`, the service being `htmseek` unless `HTMSEEK_SERVICE_NAME` names another. Name it so in `HTMSEEK_DATABASE_URL`.

**"server does not support SSL, but SSL was required"**
:   Add `?sslmode=prefer` to `HTMSEEK_DATABASE_URL`.

**The copy of a database is refused: "being accessed by other users"**
:   Close everything that is connected to the original.

**The pages look outdated after a change to the code**
:   `assets:precompile` was run in development. Remove `public/assets`.

More is in the logs: `log/development.log`, or the terminal in production.
