# Sources and readings

A source is a place that fills a collection: one folder, one website, one saved search. HTMseek reads it on a schedule. Each look is a **reading**.

This page needs an [account](accounts.md). Every account can read a source now, pause it and let it go on. Attaching, changing and removing sources is for administrators.

## The kinds of source

The core brings no kind of source. Each kind comes from a plugin, and the manual of that plugin describes its fields, what it reads and what it leaves out:

| Kind | Plugin | Its manual |
|---|---|---|
| Folder | `htmseek-files` | [files](https://github.com/MadBomber/htmseek-files/blob/main/docs/manual.md) |
| Obsidian vault | `htmseek-obsidian` | [obsidian](https://github.com/MadBomber/htmseek-obsidian/blob/main/docs/manual.md) |
| Website | `htmseek-web` | [web](https://github.com/MadBomber/htmseek-web/blob/main/docs/manual.md) |
| PubMed | `htmseek-pubmed` | [pubmed](https://github.com/MadBomber/htmseek-pubmed/blob/main/docs/manual.md) |

What follows is the same for every kind.

!!! warning "What you attach is read by the models, and shown"
    Everything a source brings goes to the models and can be found by everybody who sees the collection. Attach only what they may read. [What a text can do](text-is-data.md) says why texts from strangers belong in a collection of their own.

## The Sources page

**Sources** in the rail shows what fills the collection you are in.

![The Sources page during a first reading: one attached source, the steps with their bars, and a box that says how many documents are being worked on](../images/sources.webp)

**Attached sources** lists each source: its kind, where it reads, how often, the result of the last reading, its number of documents, and what happens when a document changes or is deleted there.

**Steps** shows how far the documents of the collection are with each step: how many wait for it, are done with it, and failed.

**Enrichers** lists what plugins add to documents after the steps, and for how many it is done. In a collection where none runs, it says so.

**The box on the right** says how many documents are being worked on, and counts them: *in HTMseek*, *waiting*, *failed*. When nothing waits it reads **All done**. **See the jobs** leads to the [Jobs page](../running/jobs.md).

**Forgotten** says how many documents were taken out, see [forgetting a document](../using/drawer.md#forgetting-a-document).

**Latest documents** names the last ones that came in.

## Attach a source

1. Open **Sources** and press **Attach a source**.
2. Choose the kind with the buttons at the top.
3. Give the source a **name**, and say where it is. The field for that differs with the kind.
4. Under **Read it**, choose how often. Under **New documents each time, at most**, choose how many new documents one reading takes.
5. Press **Add and read it**.

The first reading starts at once.

![The form for a new source: the kinds of source as buttons, then name, place, schedule and the fields of this kind](../images/source-new.webp)

The fields under **For this source only** are settings that this one source has of its own. An empty field means *as the settings say*, and shows what that is.

### Which limit?

*New documents each time* keeps one reading from bringing more than the models can work through for days. What is above the limit is not lost: it comes with the next readings.

Start with a low number, look at what came, and raise it then. [What takes long](../running/time.md) says how to estimate the time.

## The page of one source

Click the name of a source.

![The page of a source: its twenty documents as a row of bands, the steps, and the readings with their results](../images/source.webp)

- **The bands** are its documents, the newest first, coloured by their state.
- **Steps** is the same table as on the Sources page, for this source alone.
- **Readings** lists the last readings: when, whether it was started *on schedule* or *by hand*, and the result.

| State of a document | Means |
|---|---|
| in HTMseek | all steps are done |
| waiting | a step is still to come. Once it is stored, you find it by its words |
| failed | a step was given up. The page lists the document and the reason |

### What a result says

*20 documents: 4 new, 16 already here* means: the source listed 20 documents, 4 were stored now, 16 were known.

*20 documents: nothing new, 20 already here, 1 of them changed* means: one known document had changed, and was read again.

## Read now, pause, change, remove

**Read now**
:   Reads the source at once. The schedule counts from then.

**Pause**
:   Stops the readings of this source. A document at work is finished first. **Go on** takes the pause away.

**Change**
:   Opens the form again: name, place, schedule, limit and the source's own settings.

**Remove the source**
:   Is at the foot of the *Change* form. The page says there what becomes of the documents before you press the button. For a folder it says that its documents are removed with it, from the memory too.

## When a document changes, or is deleted

Each source has two settings for this. They start as its plugin sets them, and you can choose otherwise under **Change**. A choice applies from the next reading.

| Setting | Choice | What happens |
|---|---|---|
| When changed | keep a version | the new text is read; the old text stays as a version |
| | replace | the new text is read; the old text is thrown away |
| When deleted | keep | the document stays in the collection |
| | forget | the document is taken out of the collection |

The Sources page shows both choices for each source, and the Plugins page shows what each kind starts with.

A document that *you* forgot stays away, whatever its source lists.

**A reading that misses too much.** When very many of a source's documents are missing at once, the source itself may be at fault, such as a disk that is not connected. HTMseek is built to change nothing then and to ask on the Sources page whether they are gone. The walk for this manual did not come to that question.

When you press **They are gone**, a job takes the missing documents for gone in small batches. This can take several minutes. The page of the source shows how many are left. A document that a reading finds again before the job reaches it is left alone. If the count stays the same, see [When something goes wrong](../running/troubleshooting.md#on-the-sources-page).

## When something fails

A source that could not be read is tried again by itself. You need not do anything:

- **It broke off part-way**, as the server went away in the middle. What came until then is stored and nothing is taken for gone. The next try comes after 15 minutes, then after 1 hour and after 4 hours. For a kind that wants more than an hour between two readings, such as PubMed and websites with their 6 hours, the first try comes after 1 hour.
- **It could not be read at all.** The next try comes at its usual time, and each further failure in a row makes the pause longer, up to a day.
- **The server said how long it wants to be left alone.** Then the schedule asks no sooner, whatever else would be sooner. HTMseek takes no more than 30 days for that.

A source that you paused stays paused, and a question whether documents are gone stays open until somebody answers it or everything is found again. **Read now** tries at once in every case.

See [When something goes wrong](../running/troubleshooting.md#on-the-sources-page).
