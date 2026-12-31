# What takes long

Most of what HTMseek does is quick. Three things are slow, and all three for the same reason: a large language model runs on your own computer, and it does one thing at a time.

## The first reading of a source

**This is the slow one. A first reading of a large source can take days.**

Listing what a source has, and storing the documents, takes seconds. Then the model works on every document three times: for its tags, for its propositions and for its entities.

These are the times measured for this manual, on a Mac Studio with an M2 Max, with the model `qwen4-35b-a3b-mlx` and nothing else asking it:

| Step | Median for one short note |
|---|---|
| Stored | 0.15 s |
| Embedding | 0.04 s |
| Tags | 9 s |
| Propositions | 11 s |
| Entities | 3 s |
| Relationships | 0.01 s |

Twenty notes of about a hundred words each took 574 seconds from the start to an empty queue. That is about half a minute for one short note.

A long document takes longer by its length. It is cut into pieces, and the model works on each piece. A note of 9,800 characters became 11 pieces.

### How long will mine take?

Read it from your own installation, which knows your computer and your documents:

1. Attach the source with a low limit for **New documents each time, at most**, such as 20.
2. Let the reading finish.
3. Open [Jobs](jobs.md) and read **Time a step takes**. Add the times of *Tags*, *Propositions* and *Entities*. That is the time for one document of this sort.
4. Multiply by the number of documents.

With the numbers above, a thousand short notes need about eight hours, and ten thousand need more than three days. Documents of several pages need a multiple of that.

While a reading runs, the Sources page and the Jobs page say how long the rest will take: *All of it will take about 4 minutes.* They work it out from how long the last steps really took.

### What you can do meanwhile

- **Search.** A document is found by its words as soon as it is stored, which is within seconds. Its tags, statements and names come as the steps finish.
- **Ask.** The same model answers, so a question and a reading slow each other.
- **Close the browser.** The reading goes on as long as `bin/dev` runs.
- **Stop HTMseek.** HTMseek is built so that what is done is kept and the rest goes on after the next start. For this manual it was stopped and started only when nothing was waiting.

### What makes it faster

- A higher `htm_threads`, if your computer and LM Studio can answer several requests at once. See [Settings](settings.md#more-documents-at-a-time). This was not tried for this manual.
- A smaller or faster model. It will find less, or get more wrong. The model is named in `config/models.yml`.
- Nothing else that uses the model or the memory of the computer at the same time.

## A question to the crew

One question took 75 seconds here. The crew calls the large model about ten times, one call after the other.

While documents are being read, a question takes longer, since both use the same model.

## A caretaker's proposal

**Ask the robot** on the Memory page took 8 seconds. It is one call of the large model.

## What is quick

| What | Time here |
|---|---|
| A search by words | at once |
| What is close in meaning | a moment after the results. It asks the small embedding model |
| The charts, the graph | a few seconds for 20 documents |
| A reading that finds nothing new | seconds |

## The first use after a start

The large model takes 32 GB of the memory of the computer once LM Studio has loaded it. If it has to be loaded first, the first step, question or proposal waits for that. While this manual was written the model was loaded already, so that wait was not measured.
