# Sources

A source is a place that HTMseek reads on a schedule, such as a PubMed search. Which kinds there are depends on the plugins that are installed. A collection can have several; together they fill it. This page needs an [account](accounts.md). Everybody with one can read a source now, pause it and let it go on; attaching, changing and removing sources, deciding about a reading that missed too much, and asking an enricher again, is for administrators.

![The Sources page](../images/sources.webp)

## Add a source

1. On [PubMed](https://pubmed.ncbi.nlm.nih.gov), search for your subject. Refine it until the results are what you want: everything it finds will be read.
2. Under the search box choose **Create RSS**. Set **Number of items displayed** to 100, then press **Create RSS** and copy the link.
3. In HTMseek, open **Sources**, press **Attach a source**, and paste the link.
4. Choose how often to read it and how many new articles to take each time. Press **Add and read it**.

![Adding a source](../images/source-new.webp)

!!! tip "The number of items matters"
    PubMed's feed holds only the newest items, up to the number you set. Older articles of the search never reach HTMseek. A busy search with few items can also lose articles between two readings. Rather set it too high. PubMed's form stops at 100, but you can raise the number in the link by hand, such as `limit=200`.

### Which limit?

How long the models need depends on your computer and on the length of the texts: a long one is cut into pieces, and each piece is read by itself. The box on the right says how long what waits will take, once 20 pieces of the collection are finished; until then it says that this is not known yet. What is above the limit isn't lost: it comes with the next reading, as long as the feed still lists it. Start with a low number to see whether the search finds what you want.

### Websites

Give the starting address, such as `https://example.org/blog/`. Only that page and those below it are read: those that the site's sitemap names, or, where it has none, those that its links lead to. HTMseek obeys the site's `robots.txt`, waits between two pages, and keeps the text without menus and other things around it.

Some pages are not read, and the reading says why: those that only fill when their scripts run, those with hardly any words, those that only lead to other pages, and those that ask not to be indexed.

!!! warning "What a page hides can still come in"
    Text that a page hides from its readers may be meant to give orders to the models. HTMseek leaves out what is hidden in a simple way. That makes such text rarer, but keeps nobody out who wants to hide some. Attach only sites that you trust. Text in closed tabs and folded sections is lost with it.

### What sources need of the network

**Direct access to the internet.** PubMed and websites are read without a proxy; `https_proxy` is not used. Where only a proxy leads outside, these sources can't be read.

**Your own network is closed.** An address in the network of the server, such as an intranet or a tailnet, is refused unless an administrator turns on `allow_intranet` in the [settings](../running/settings.md). It holds for all collections, not for one source: whatever a source reads there can be seen by everybody who can see its collection, and goes to the models. The server itself, and the places where cloud machines keep their keys, stay closed.

**Every site is told who asks.** The setting `user_agent` goes to every server with every request. Put nothing private in it.

## Overlapping sources

Sources may find the same articles. Each article is stored once and belongs to all sources that found it. The result of a reading tells you: *15 documents: 1 new, 3 already here, 11 left for the next time*.

The same PubMed search can't be added twice to one collection.

## When a document changes, or is deleted

Each source says what happens then. It starts with the settings of its plugin; under **Change** you can choose for one source. A choice applies from the next reading.

| Setting | Choice | What happens |
|---|---|---|
| When a document changes there | keep a version | the new text is read and takes the place of the old one; the old text is kept as a version |
| | replace | the same, but the old text is thrown away once the new one is in the memory |
| When a document is deleted there | keep | it stays, and is marked as gone from this source |
| | forget | it is taken out of the memory, unless another source still lists it. It comes back when a source lists it again |

A document that *you* forgot stays away, whatever the sources list.

PubMed's feed holds only the newest articles, so an article that is not in it any more is not taken for deleted.

**A reading that misses too much.** When all of a source's documents are missing, or more than half of ten and more, the source may be at fault, such as a disk that is not mounted. Nothing is changed then, and the Sources page asks. Press **They are gone** or **They are not**. If you do neither, the next reading looks again.

When you press **They are gone**, a job on the `readings` queue takes the missing documents for gone in small batches. This can take several minutes. The source's page shows how many are left. If a reading finds a document again before the job reaches it, the job leaves it alone.

## Enrichers

The panel shows what plugins add to documents that are in the memory, such as MeSH headings and where authors work, and for how many it is done. An enricher runs only where the collection has the domain, or HTMseek the extension, that it needs; the panel says why it runs. An administrator can press **Ask again** to have it look at every document once more.

## Following along

The box on the right shows what is happening now: how many articles wait, and about how long they will take: the pieces that wait, times what a piece took lately in this collection. The page refreshes by itself. **See the jobs** under it leads to what is done in the background.

Below that, **Forgotten** says how many documents were taken out of the memory, and names the last three with who forgot them: a person, or a source that had them no more. **See and restore them** leads to all of them.

Under **Steps** is how far the articles are with each step: how many wait for it, are done with it, and failed. An article is stored first, which takes moments; from then on you find it by its words. Then the models work on it: the embedding lets you search by meaning, tags, propositions and entities bring it into the other views, and relationships tie it to what is like it. What plugins add, such as MeSH headings, comes last.

Click a source's name for its details: every article as a band, coloured by its state, the articles that failed, and the history of readings. Of a source with more than 500 articles the newest 500 are drawn; the numbers beside them count all.

| State | Means |
|---|---|
| in HTMseek | done, visible in all views |
| waiting | a step is still to come; once it is stored, you find it by its words |
| failed | a step was given up; the reason is listed |

New articles show up in the views when they are stored, and with all there is to know of them after their last step.

## Pause, change, remove

**Read now**
:   Reads the source at once and takes the next batch. The schedule counts from then.

**Pause**
:   Stops the source. Articles that are not stored yet are kept, and those that are stored get their steps. **Go on** continues.

**Change**
:   Name, link, schedule, limit, and what happens when a document changes or is deleted.

**Remove the source**
:   At the bottom of *Change*. Its articles **stay in the collection**; only those still waiting, and that no other source has, are given up. Where the names of the documents mean something in that source only, as those of files in a folder do, the documents go with it; the page says so before you press the button.

There is no button to take a single article out.

## When something fails

**A source went away while it was read.** A reading asks for documents and stores them twenty at a time, so what it had stored stays, and nothing is taken for deleted. The rest is tried again after 15 minutes, then after 1 and 4 hours, never later than the source's own time, and never sooner than the plugin lets a source be read (6 hours for PubMed and websites, so these wait that long).

**Documents the source cannot date.** Where a source cannot say whether a known document has changed, one reading fetches at most 500 of them to compare, those first that were looked at longest ago. The setting *relook_limit* changes that, for a kind of source or for one source.

**In doubt.** When a source cannot say whether something is there, as a folder that may not be read, the source's page and the list of sources say so beside the last reading, with the time since when. What is in doubt is never taken for deleted. Among the documents *not taken* those in doubt come first, and the page says how many there are of each kind.

**Who sees the place.** Only administrators see the full place of a source, such as the path of a folder. Everybody else sees what the plugin calls it and the last part of it, and the own name of a file or page.

**An article failed.** One of its steps did not work, though it was tried several times. Open the source, read which step and why, and press **Try them again**.

**The source could not be read.** PubMed may be down for a moment. The next reading tries again, or press **Read now**.

**Some documents could not be read.** The reading says how many, and what was wrong with the first. The others came in, and the next reading tries these again.

**The models do not answer.** LM Studio isn't running or lacks a model. Nothing is lost: the articles wait, and HTMseek tries again every five minutes. What was given up in a long failure is tried again on the next three days. After that press **Try them again**.

**Nothing runs the imports.** The background jobs are not running. See [Troubleshooting](../running/troubleshooting.md).
