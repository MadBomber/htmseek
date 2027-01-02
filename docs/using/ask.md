# Ask

Ask a question in plain language. Six robots, the crew, read the documents that match your [search](search.md), write an answer with sources, and check each statement against its source.

![An answer of the crew: the question, the answer with numbered sources and two statements marked "corrected", and beside it the sentences the answer rests on](../images/ask.webp)

## Asking

Ask is a tab of the search. **Ask** in the rail leads to the same tab.

1. Type your question into the field.
2. Press ++enter++, or **Ask the crew**. ++shift+enter++ begins a new line.
3. Read along while the crew works. **Stop** ends it.

The question of the picture took 75 seconds. A question takes as long as the large model needs for some ten calls, so expect one to a few minutes.

## What the crew reads

The line under the field says what the crew reads: *The crew reads the whole collection, 20 documents.*

When something narrows the search, the crew reads only the documents that match. It finds, counts and cites nothing else. You can narrow the search while you write: the question you have typed stays in the field.

## The crew

| Robot | Does |
|---|---|
| Planner | turns the question into searches |
| Librarian | finds texts and chooses what the writer reads |
| Cataloguer | looks up the names; in the General domain people, organizations, places, products and events |
| Analyst | draws a chart when numbers help |
| Writer | answers from what was found, and cites it |
| Skeptic | holds each statement against its source |

The small drawing beside the answer shows the six with the time each took. **How the crew worked** below it opens the whole record: every search, what was found, and what the skeptic said about each statement. If the planner wrote its plan as text, or made none so that only your question was searched, it says that, too.

## Reading an answer

The line under the question says what the answer is: *Written by a language model from 3 articles. 4 of 4 statements checked against their sources and supported (2 after a correction).*

**The numbers are sources.** Point at one, or reach it with ++tab++, to see the sentence it stands for. Click it to open the document. **What the answer rests on**, beside the answer, lists them all.

**How many?** A question for a number of documents, such as "How many articles are about sleep apnea?", is answered from a count that a program made, with its chart. Where no document is about it, the answer is that the memory does not answer this. Use the collection's own word, such as *articles*, or *documents*. The answer says what was counted: where it says "about exercise" and you asked for exercise in adults, it counted the wider subject.

**A chart** has **The numbers as a table** under it. A click on a bar or a point, or on the first word of a line of the table, narrows the search to the documents it counts.

A statement without a remark was checked and found to be supported. Others carry a remark:

| Remark | Means |
|---|---|
| *corrected* | the skeptic found that it said more than its source, or left out what its source says as well. It put the statement right and checked the new sentence |

In the picture the writer had dated two events to 2024 and 2025. The skeptic noted that the sources give no years, and the statement was corrected.

A statement can be right and still mislead: it tells what a study tested and not what came of it, or that legs grew stronger and not that arms did not. Before it checks an answer, the skeptic asks for each of up to eight statements whether its source says more of this kind. If so, you read the completed sentence. **How the crew worked** shows the sentence of the writer as well. This makes an answer take up to about 40 seconds longer.

The crew is built to mark statements as *partly supported* or *not checked* as well, and to strike out those that did not hold up. This manual's questions did not produce these.

!!! warning "Supported is not the same as true"
    The check compares a statement with the text it cites. It does not judge whether that text is right.

## After an answer

**Keep this answer**
:   stores its supported statements, so that the crew can show them beside later questions on the subject. In a public collection visitors can read kept answers.

**Copy as Markdown**
:   copies the answer with its references.

**Keep only the … cited**
:   narrows the search to the documents the answer cites.

**See them in the graph**
:   opens the [Graph](graph.md) tab for those documents.

**Follow-up question**
:   the field below the buttons asks more about the same matter.

**New question** and **Earlier questions**, above the answer, lead to a fresh form and to what was asked before. The address of an answer holds it, so you can copy the link.

The browser's **Back** button returns from an answer to the form, with the question still in it, so you can change it and ask again. **Forward** shows the answer again without asking the crew. Going back does not stop a crew at work: the form then says what it is working on, with **Watch it**.

## Good questions

- Ask one thing.
- Name what you mean: *copper tape*, not *that method*.
- Ask about what the documents say. The crew knows nothing else.

## Limits

The crew takes one question at a time.

Who is not signed in can ask 5 questions an hour; the setting *visitor_questions* changes that. A question can have 500 characters, as *question_length* says.

While an administrator [holds the work of the models](../running/jobs.md#hold-the-work-of-the-models), the crew takes no question.

## Known

- The skeptic completes about half of the statements that leave something out, not all. Read the source before you rely on one.
