# Keys

HTMseek can be used without a mouse. This page lists the keys, says how to get around with them, and says where that fails.

## Everywhere

| Key | Does |
|---|---|
| ++tab++, ++shift+tab++ | to the next thing, and back |
| ++enter++ | presses the link or button that has the focus |
| ++esc++ | closes what is open: the window to find a thing, the drawer, a tooltip |

The first stop of ++tab++ on every page is a link that jumps over the rail to the content. It reads **Skip to the view** on Start, Search, Ask and Memory, and **Skip to the page** on the other pages.

## In a collection: Start, Search, Ask, Memory

| Key | Does |
|---|---|
| ++cmd+k++, or ++ctrl+k++ | opens the window to find a document, a name or a term |
| ++slash++ | the same, when you are not typing into a field |

These three keys do nothing on Collections, Sources, Settings, Plugins, Jobs and Preferences.

## The window to find a thing

| Key | Does |
|---|---|
| Letters | lists names, documents and terms that fit |
| ++arrow-down++, ++arrow-up++ | choose a line |
| ++enter++ | opens the line |
| ++esc++ | closes the window |

## Search

| Key | Does |
|---|---|
| ++enter++ in the field | searches |
| ++enter++ on a line of the column | narrows by it |
| ++enter++ on a step above the results | takes the step away |

## Ask

| Key | Does |
|---|---|
| ++enter++ | asks |
| ++shift+enter++ | begins a new line |

## Memory

| Key | Does |
|---|---|
| ++arrow-down++ or ++arrow-right++ on the list of the caretakers | chooses the next caretaker |
| ++arrow-up++ or ++arrow-left++ | chooses the one before |

## Preferences

| Key | Does |
|---|---|
| ++arrow-right++, ++arrow-left++ on the slider | make the height of the pointer larger and smaller |

## What the mouse does in a picture, without the mouse

**Charts.** Each chart of the Distributions tab has a **Table**: press it to read the numbers as a table. The chart in the Health part of the Memory page and a chart inside an answer have none, and their marks cannot be reached with the keyboard: their numbers are only in the tooltips ([issue #113](https://github.com/MadBomber/htmseek/issues/113)).

**The graph.** The buttons in the corner of the picture turn it, zoom it and fit it. The lists below the picture hold everything that is drawn, and each line narrows the search or opens a document.

**Tooltips.** ++tab++ to a thing shows its tooltip, and ++esc++ takes it away. The tooltip of a point in a picture cannot be reached with the keyboard. For the graph, what it says is in the lists below the picture; for a chart of the Distributions tab, in its Table.

## Where the keyboard fails

After you narrow a search with the keyboard, the focus is lost. The next ++tab++ starts at the top of the page, and you have to go to the column again ([issue #55](https://github.com/MadBomber/htmseek/issues/55)). **Skip to the view** shortens the way.
