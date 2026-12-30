# Graph

The **Graph** tab of a search draws the documents that the search finds, and what two or more of them have: names, terms, sources, authors and the like. Documents that have much in common lie close together.

The picture has three dimensions: a ball for each document, and a diamond, a box or a ring for what is shared, each in the colour of its kind, as the line below the picture says. It can be turned, so that what lies behind something comes to the front. When it has found its shape it stands still, and nothing is drawn until you are at it again.

Where one document leads to another, as a note that links to another note, an arrow goes from the one to the other. It is thicker than the lines to shared things and has the colour of the text, and what kind of link it is stands on it. Two documents that share nothing are joined by it. At most 1,000 links are drawn.

It is drawn for 60 documents or fewer (the setting `graph_limit`). Above that the tab says how many there are and offers filters. Each shows the number of documents it leaves. Usually that is few enough; in a very large collection none of them may be, and the tab then says so: take one and narrow again. A click takes one, and the browser's Back button undoes it.

## In the picture

| Gesture | Does |
|---|---|
| Point at something | it and what it is joined to stand out, the rest steps back. Its name and what a click does appear beside the pointer, [clear of it](pointer.md) |
| Click a name, a term or another shared thing | narrows the search by it |
| Click a document | opens it in the drawer |
| Drag | turns the picture around its middle |
| Drag with the right button, or with ++shift++ held | moves the picture |
| Pinch, or ++ctrl++ or ++cmd++ and scroll | zooms. Scrolling alone moves the page, as everywhere |
| On a touch screen | one finger turns, two fingers move and zoom |

The buttons in the corner of the picture do the same for the keyboard: **↺** and **↻** turn it to the left and to the right, **+** and **−** bring it closer and take it farther away, and **Fit** shows all of it again.

If the system is set to reduce motion, the picture appears in its final shape and the camera goes to a new place at once, without flying there.

The picture needs WebGL, which every current browser has. Where it is missing, the tab says so and shows the lists below alone.

The number beside a shared thing is what a click on it leaves. With words to search for, a name therefore counts in a long document only where one passage has both.

At most 28 shared things are drawn, the most shared first. What all the documents have is left out, as it says nothing about them, unless there are fewer than four.

Below the picture the same is written out: what each sign stands for, what is shared, which document leads to which, and the documents. All of it works with the keyboard and with a screen reader, which the picture itself does not.

## Taking it with you

**Save this graph as a page of its own** downloads the documents of this search, with their sentences, names and tags and the links between them, as one HTML file. It is offered whenever the tab draws a picture, so for 60 documents or fewer. It opens in any browser, without HTMseek. It contains the data, so share it only with people who may see that.
