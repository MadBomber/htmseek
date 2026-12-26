# Feeds

A feed is a PubMed search that the atlas reads on a schedule. You can have several; together they fill one atlas. This page needs an [account](accounts.md).

![The Feeds page](../images/feeds.webp)

## Add a feed

1. On [PubMed](https://pubmed.ncbi.nlm.nih.gov), search for your subject. Refine it until the results are what you want: everything it finds will be read.
2. Under the search box choose **Create RSS**. Set **Number of items displayed** to 100, then press **Create RSS** and copy the link.
3. In the atlas, open **Feeds**, press **Add a feed**, and paste the link.
4. Choose how often to read it and how many new articles to take each time. Press **Add and read it**.

![Adding a feed](../images/feed-new.webp)

!!! tip "The number of items matters"
    PubMed's feed holds only the newest items, up to the number you set. Older articles of the search never reach the atlas. A busy search with few items can also lose articles between two readings. Rather set it too high. PubMed's form stops at 100, but you can raise the number in the link by hand, such as `limit=200`.

### Which limit?

An article takes the models about a minute. With 50 new articles, your computer works for close to an hour. What is above the limit isn't lost: it comes with the next reading, as long as the feed still lists it. Start with a low number to see whether the search finds what you want.

## Overlapping feeds

Feeds may find the same articles. Each article is stored once and belongs to all feeds that found it. The result of a reading tells you: *15 articles: 1 new, 3 already here, 11 left for the next time*.

The same PubMed search can't be added twice.

## Following along

The box on the right shows what is happening now: the article being read, how many wait, and about how long they will take. The page refreshes by itself.

Click a feed's name for its details: every article as a band, coloured by its state, the articles that failed, and the history of readings.

| State | Means |
|---|---|
| in the atlas | done, visible in all views |
| being read | the models are working on it |
| waiting | its turn will come |
| failed | tried and given up; the reason is listed |

New articles show up in the views after every tenth one, and when all are done.

## Pause, change, remove

**Read now**
:   Reads the feed at once and takes the next batch. The schedule counts from then.

**Pause**
:   Stops the feed after the article at work. Its waiting articles are kept. **Go on** continues.

**Change**
:   Name, link, schedule and limit.

**Remove the feed**
:   At the bottom of *Change*. Its articles **stay in the atlas**; only those still waiting, and that no other feed has, are given up.

There is no button to take a single article out.

## When something fails

**An article failed.** It was tried up to three times. Open the feed, read the reason, and press **Try them again**.

**The feed could not be read.** PubMed may be down for a moment. The next reading tries again, or press **Read now**.

**The models do not answer.** LM Studio isn't running or lacks a model. Nothing is lost: the articles wait, and the atlas tries again every five minutes.

**Nothing runs the imports.** The background jobs are not running. See [Troubleshooting](../running/troubleshooting.md).
