# Graph

The **Graph** tab of a search draws the documents that the search finds, together with what two or more of them have in common: names, tags, authors, folders and the like. Documents that share much lie close together.

![The Graph tab for a search of eight documents: blue balls for the documents, rings, boxes and diamonds for what they share, and lines between them](../images/graph.webp)

## What is drawn

The picture has three dimensions. A blue ball is a document. A diamond, a box or a ring is something that documents share, in the colour of its kind. The line below the picture says which sign stands for which kind.

The picture moves until it has found its shape, and then stands still.

It is drawn for 60 documents or fewer; the setting *graph_limit* changes that number. For a larger search the tab is built to offer filters that lead to fewer documents. The collection of this manual was too small to show that.

Where a document leads to another, such as a note that links to another note, the picture is built to draw an arrow between the two. Links come from the plugin `htmseek-obsidian`; see its [manual](https://github.com/MadBomber/htmseek-obsidian/blob/main/docs/manual.md).

## In the picture

| You do | It does |
|---|---|
| Point at something | its name appears beside the pointer, with what a click does: *Click to narrow by it* |
| Click a shared thing | narrows the search by it. *Not seen working, see below* |
| Click a document | opens it in [the drawer](drawer.md). *Not seen working, see below* |
| Drag | turns the picture |
| Drag with the right button, or with ++shift++ held | moves the picture |
| Pinch, or scroll with ++ctrl++ or ++cmd++ held | zooms. Scrolling alone moves the page |

**A click on a point was not seen working while this manual was written.** The tooltip of a point says *Click to narrow by it*, and a click made by the program that drove the browser did nothing. It was not tried by hand ([issue #125](https://github.com/MadBomber/htmseek/issues/125)). A click that moves the mouse between pressing and letting go is taken for a drag and ignored ([issue #98](https://github.com/MadBomber/htmseek/issues/98)). The lists below the picture do the same, and were seen working.

The buttons in the corner of the picture turn and zoom without a mouse: **↺** and **↻** turn it to the left and to the right, **+** and **−** bring it closer and take it farther away, and **Fit** shows all of it again.

The name that appears beside the pointer is a tooltip that follows the pointer. It stays above the pointer or below its foot, as you chose on [Preferences](preferences.md).

## Below the picture

The same is written out below the picture, and all of it works with the keyboard and with a screen reader, which the picture does not.

**Shared by these documents** lists what is shared, kind by kind, each with the number of documents that a click on it leaves. A click narrows the search, and the browser's Back button undoes it.

**The … drawn** lists the documents.

## Taking it with you

**Save this graph as a page of its own** downloads the documents of this search, with what was read in them, as one HTML file. It opens in any browser, without HTMseek. It contains your data, so share it only with people who may see that.

## Known

- A name can appear twice, once under *Author* and once under *Authors*: the first is what the source says, the second is what the plugin `htmseek-authors` made of it ([issue #125](https://github.com/MadBomber/htmseek/issues/125)).
- After you narrow with the keyboard, the focus is lost and ++tab++ starts at the top of the page again ([issue #55](https://github.com/MadBomber/htmseek/issues/55)).
