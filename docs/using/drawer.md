# A document and the drawer

Click a title in the results or a line of a list, and the thing opens in the **drawer**, a panel on the right. A ball in the picture of the graph is built to open it too; that click was not seen working while this manual was written ([issue #125](https://github.com/MadBomber/htmseek/issues/125)). The page behind it stays as it is.

![A document open in the drawer beside the results: its title, date and author, three buttons, its text with the names underlined, and its propositions](../images/drawer.webp)

The word at the top says what is open: *Article*, *Entity*, *Proposition* or *Tag*.

## Moving in the drawer

- The two **arrows** at the top go back and forward through what you opened.
- The **×** closes the drawer. So does ++esc++.
- Everything that is underlined or looks like a button opens in the drawer in its turn.

The address holds the document that is open, so a reload or a copied link opens it again.

## A document

The drawer of a document shows, from the top:

| Part | What it is |
|---|---|
| Title, and a line with what its source says of it | such as its folder and its date |
| Author | where a source names one. A click narrows the search by that author; this comes from the plugin `htmseek-authors` |
| Text | the text as the source has it. The names that the models found are underlined |
| Propositions | the statements that a model took from the text. **Show all** lists the rest |
| Entities | the names in it, by kind |
| The tags of its source | with the number of documents that have each |
| Other tags | the tags that a model made up |
| Similar articles | documents that are alike, with how close their texts are from 0 to 1, and the names that both have |
| In HTM | how the memory keeps it: when it was stored, its length, the model of its embedding |
| Versions | each version of its text, with the date it was read and its length |

A source can add parts of its own, such as the links of a note.

The three buttons under the title:

**More like this one**
:   narrows the search to the documents that resemble this one.

**Only it and similar ones**
:   opens a new search with just this document and those like it.

**Show in graph**
:   opens the [Graph](graph.md) tab for this document.

## A name

Click an underlined name, or a name in a list. The drawer shows the entity:

- its kind, such as *organization*;
- **Articles over the years**;
- **What it is named with**: the names that stand in the same sentence;
- **Related entities**: the names that the same texts have;
- **Propositions that name it**;
- **Articles**: the documents that name it.

Its buttons: **Narrow to it** keeps only the documents with this name, in the search you are in. **Show in graph** opens the graph of those documents. **Ask about it** opens [Ask](ask.md) with a question about it.

## A proposition

Click a statement. The drawer shows the sentence, **Where it is from**, its place among the statements of that document with **Previous** and **Next**, the names in it, and **Similar propositions** from other documents.

**Show in graph** opens the graph of its document. The drawer then still shows the statement, not the document ([issue #57](https://github.com/MadBomber/htmseek/issues/57)).

## A tag

Click a tag. The drawer shows its place in the tree of tags, what is below and beside it, and its documents over the years.

## Forgetting a document

Who is signed in finds **Forget this document** at the foot of a document's drawer.

1. Press it. HTMseek asks: *Forget this document?*
2. Press **Forget it**. The document leaves every search, count and graph at once, for everybody. Its source does not bring it back.
3. A message says that it is forgotten, with **Undo**. Press that to take it back at once.

Later, **Forgotten documents** beside the button leads to the list of all that was forgotten, where each can be restored.

The setting *offer_forget* takes the button away for everybody.

Forgetting is the only way to take a single document out. To take out all documents of a source, remove the source.
