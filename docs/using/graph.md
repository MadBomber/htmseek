# Graph

The **Graph** tab of a search draws the documents that the search finds, together with what two or more of them have in common: names, tags, authors, folders and the like. Documents that share much lie close together.

![The Graph tab for a search of eight documents: blue balls for the documents, rings, boxes and diamonds for what they share, and lines between them](../images/graph.webp)

## What is drawn

The picture has three dimensions. A blue ball is a document. A diamond, a box or a ring is something that documents share, in the colour of its kind. The switches below the picture say which sign stands for which kind.

The dark ball with a question mark (a light one in a dark theme) is your search itself, joined by faint lines to every document: they are there because they answer it. Point at it to read the words, the filters and how many documents were found. A click on it does nothing. It is there from the start when 12 documents or fewer are drawn; in a larger picture its lines would only add to the clutter, so there you bring it in with the switch **Your search**. A search without words or filters has none.

The picture moves until it has found its shape, and then stands still.

## How much is drawn

Of a large search the first 60 documents are drawn, in the order of the results. The line above the picture says so, and you can change it there:

> Draw **the first 60** of 483 documents, newest first, and **28** of the 42 things they share.

Both numbers are lists. Choose 30, 60, 120, 250 or **all** documents, and 28, 60 or 120 of the things they share; only numbers that make a difference are offered. What most of the drawn documents have comes first. When a search is small enough to be drawn whole, the line is not there.

More is not always better. Up to about 120 documents you can follow single lines. With several hundred you see which documents lie together, but only some of the names find room.

Your browser keeps the choice for every search, signed in or not. A link that you send to somebody does not carry it: they see the search in the size that they chose.

- The setting *graph_limit* says how many documents are drawn for somebody who has not chosen. It is 60.
- The setting *graph_most* says how many anybody may choose. It is 500, and **all** ends there.

Below the picture of a search that is not drawn whole, **To draw all of a search, narrow it** offers filters that lead to fewer documents.

Where a document leads to another, such as a note that links to another note, the picture is built to draw an arrow between the two. Links come from the plugin `htmseek-obsidian`; see its [manual](https://github.com/MadBomber/htmseek-obsidian/blob/main/docs/manual.md).

## Making it easier to read

When too many lines cross, take some of them out:

- **A whole kind.** Below the picture is a switch for each kind of thing that the documents share, with the number of them. Click one, such as **Authors**, and all its points and lines go. Click it again to bring them back. **Leads to**, where there is one, does the same for the arrows between documents.
- **Your search.** The first switch takes the ball with the question mark and its lines out, or puts them in.
- **A single thing.** In the list **Shared by these documents**, click **Hide** beside it. What nearly all documents share tells you little and has the most lines, so begin with that. **Show** brings it back.

What is left is arranged anew and moves together into the space that is free, and all of it is shown, from the side you had turned it to. If your computer is set to reduce motion, you see the new arrangement at once, without the way to it.

The line above the picture says what is hidden, and **Show all** brings everything back.

Hiding changes the picture only. The search finds the same documents, and all that were drawn stay, also one that nothing joins any more. What is hidden is not replaced by the next thing that the documents share.

Each search has its own: another one begins with everything shown. When you come back to a search, what you hid in it is still hidden, until the page is loaded again.

## In the picture

| You do | It does |
|---|---|
| Point at something | its name appears beside the pointer, with what a click does: *Click to narrow by it* |
| Point at the question mark | shows what the search asks and how many documents it found |
| Click a shared thing | narrows the search by it |
| Click a document | opens it in [the drawer](drawer.md) |
| Drag | turns the picture |
| Drag sideways with a finger | turns the picture. Up or down scrolls the page |
| Drag with the right button, or with ++shift++ held | moves the picture |
| Scroll with the wheel, or pinch | zooms |

To scroll the page, point beside the picture. When you are already scrolling the page and the picture comes under the pointer, the page goes on until you stop the wheel for a moment.

Your hand need not be still when you click a point: up to 8 pixels of movement between pressing and letting go count as a click, and the picture does not turn. What moves farther is a drag, and opens nothing. When the drawer opens or closes, the picture is fitted to its new width, unless you have turned, moved or zoomed it. The lists below the picture do the same as a click.

The buttons in the corner of the picture turn and zoom without a mouse: **↺** and **↻** turn it to the left and to the right, **+** and **−** bring it closer and take it farther away, and **Fit** shows all of it again.

The name that appears beside the pointer is a tooltip that follows the pointer. It stays above the pointer or below its foot, as you chose on [Preferences](preferences.md).

## Below the picture

The same is written out below the picture, and all of it works with the keyboard and with a screen reader, which the picture does not.

**Shared by these documents** lists what is shared, kind by kind, each with the number of drawn documents that have it. When all documents of the search are drawn, that is how many a click on it leaves; otherwise there can be more, because a click narrows the whole search. A click narrows the search, and the browser's Back button undoes it.

**The … drawn** lists the documents.

## Taking it with you

**Download this graph**, below the lists, saves the graph as one interactive HTML file, which you can open, print, keep or email. Your browser puts it where it puts all downloads.

1. Narrow the search to what you want to show.
2. Hide what is not needed, then turn, move and zoom the graph until it looks the way others should see it.
3. Click **Download this graph**.

Whoever opens the file needs only a browser: no HTMseek and no internet. It opens with your view and in the colours of your theme. In a narrower window the graph is shown from farther away, so that nothing is cut off.

| They do | It does |
|---|---|
| Drag, or **↺** and **↻** | turns the graph |
| Scroll or pinch, or **+** and **−** | zooms |
| **Home** | brings back the view you sent. Loading the file again does the same |
| **Fit** | shows all of the graph |
| Click a document | shows its text, where it is from, and what it shares |
| Click a shared thing | shows which documents have it |
| **Print** | prints the graph as it is turned at the moment, in light colours on white, with a numbered list of the documents. The browser's own print command does the same |

When the question mark is in your graph, it is in the file too, and says what was searched for.

What you hid is not in the graph of the file, and the file names it, so that nobody takes the graph for the whole. This is no way to keep something secret: it can still be found inside the file.

The file contains the text of the documents that are drawn, so share it only with people who may see that. When they are not all that the search found, the file says so.
