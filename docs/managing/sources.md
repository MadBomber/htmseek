# Sources

A source is a PubMed search that HTMseek reads on a schedule. A collection can have several; together they fill it. This page needs an [account](accounts.md).

![The Sources page](../images/feeds.webp)

## Add a source

1. On [PubMed](https://pubmed.ncbi.nlm.nih.gov), search for your subject. Refine it until the results are what you want: everything it finds will be read.
2. Under the search box choose **Create RSS**. Set **Number of items displayed** to 100, then press **Create RSS** and copy the link.
3. In HTMseek, open **Sources**, press **Add a source**, and paste the link.
4. Choose how often to read it and how many new articles to take each time. Press **Add and read it**.

![Adding a source](../images/feed-new.webp)

!!! tip "The number of items matters"
    PubMed's feed holds only the newest items, up to the number you set. Older articles of the search never reach HTMseek. A busy search with few items can also lose articles between two readings. Rather set it too high. PubMed's form stops at 100, but you can raise the number in the link by hand, such as `limit=200`.

### Which limit?

An article takes the models about a minute. With 50 new articles, your computer works for close to an hour. What is above the limit isn't lost: it comes with the next reading, as long as the feed still lists it. Start with a low number to see whether the search finds what you want.

## Overlapping sources

Sources may find the same articles. Each article is stored once and belongs to all sources that found it. The result of a reading tells you: *15 documents: 1 new, 3 already here, 11 left for the next time*.

The same PubMed search can't be added twice to one collection.

## Following along

The box on the right shows what is happening now: the article being read, how many wait, and about how long they will take. The page refreshes by itself.

Click a source's name for its details: every article as a band, coloured by its state, the articles that failed, and the history of readings.

| State | Means |
|---|---|
| in HTMseek | done, visible in all views |
| being read | the models are working on it |
| waiting | its turn will come |
| failed | tried and given up; the reason is listed |

New articles show up in the views after every tenth one, and when all are done.

## Pause, change, remove

**Read now**
:   Reads the source at once and takes the next batch. The schedule counts from then.

**Pause**
:   Stops the source after the article at work. Its waiting articles are kept. **Go on** continues.

**Change**
:   Name, link, schedule and limit.

**Remove the source**
:   At the bottom of *Change*. Its articles **stay in the collection**; only those still waiting, and that no other source has, are given up. Where the names of the documents mean something in that source only, as those of files in a folder do, the documents go with it; the page says so before you press the button.

There is no button to take a single article out.

## When something fails

**An article failed.** It was tried up to three times. Open the source, read the reason, and press **Try them again**.

**The source could not be read.** PubMed may be down for a moment. The next reading tries again, or press **Read now**.

**Some documents could not be read.** The reading says how many, and what was wrong with the first. The others came in, and the next reading tries these again.

**The models do not answer.** LM Studio isn't running or lacks a model. Nothing is lost: the articles wait, and HTMseek tries again every five minutes.

**Nothing runs the imports.** The background jobs are not running. See [Troubleshooting](../running/troubleshooting.md).
