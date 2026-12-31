# A large pointer

HTMseek says more about many things when you point at them: what a small button does, the exact time behind "3 minutes ago", a name that was cut off, the number of a bar. Such a tooltip is of no use when the pointer covers it, and a pointer that is enlarged to be seen covers a lot. A browser's own tooltip appears a few pixels below the tip of the arrow, which is inside a large pointer. So HTMseek shows its own, and puts them where the pointer is not.

A page cannot ask the system how large the pointer is. You say it once, on the page **Preferences**.

![A tooltip of a button stands above the button. On a picture it stands above the pointer, or below its foot.](../images/tooltips.svg)

## Say how tall your pointer is

**Preferences** is at the bottom of the rail, for everybody, signed in or not.

1. Move the slider **The height of your pointer**. An outline of a pointer of that height is drawn at your own pointer while you are on the page.
2. Stop when the outline is as tall as the pointer. With the keyboard: ++tab++ to the slider, then the arrow keys.
3. Under **Try it**, point at the button and move over the field below it, and see that both tooltips are free of the pointer.

The slider goes from 16 to 160 pixels. Until you move it, it stands at 32, which is taller than the arrow that macOS, Windows and the Linux desktops draw when nothing was changed. **Back to the usual** sets it to that again.

### What the number means, and the zoom of the page

The number is the height **in pixels of the page at the zoom it has now**. The system draws your pointer as large as it is whatever the zoom of the page, while the pixels of a page get larger when you zoom in. A pointer that is 80 pixels tall at 200% is 160 pixels tall at 100%.

So HTMseek keeps the height in pixels of the screen, which the zoom does not change, and counts it anew whenever a tooltip is placed. You match the outline once, at any zoom:

- zoom in, and the number on **Preferences** gets smaller; zoom out, and it gets larger. The outline stays as tall as your pointer;
- the tooltips keep clear of the same pointer at every zoom, and on a second screen with another density;
- at a small zoom the number can be larger than the slider's 160. It is used as it is, up to 320.

A height that an earlier version of HTMseek kept is taken to have been set at the zoom the page has when it is first read again. If you set it at another zoom then, match the outline once more.

The browser keeps the setting on this computer, for every collection. Nothing of it is sent to the server: it describes the computer in front of you, and another browser or another computer has its own. A browser that is told to forget its site data forgets it too, and a private window may keep it only until it is closed.

## The two kinds of tooltip

| | Where it appears | Where it is used |
|---|---|---|
| Of a thing of the page | Above the thing. Below it, under the foot of the pointer, when there is no room above; beside it, where no pointer on the thing reaches, when there is room neither way | Buttons, names, times, bars, text that was cut off, the citations of an answer |
| Following the pointer | Above the tip of the pointer, or below its foot, as you choose | The picture of the [Graph](graph.md) tab and the marks of a [chart](charts.md): a point of a picture is nothing a tooltip could stand beside |

Above is free of a pointer of any size, because an arrow reaches down and to the right of its tip. That is why the height matters only where a tooltip has to go below.

A tooltip of a thing

- comes when the ++tab++ key reaches the thing, as when the pointer does;
- stays while you move the pointer onto it, so its text can be read slowly, selected and copied. A tooltip below its thing begins a pointer's height further down: it waits for as long as the pointer is on the way between the two, and another thing on that way shows its own tooltip only when the pointer rests on it;
- goes away with ++esc++, a moment after the pointer has left it, its thing and the way between them, and when the focus moves on;
- goes away when its thing is scrolled out of sight or hidden;
- is read out by a screen reader as the description of its thing.

A tooltip that follows the pointer cannot be reached with the pointer or with the keyboard, and ++esc++ takes it away too. What it says is on the page as well: for the picture in the lists below it, for a chart of the Distributions tab in its **Table**.

Only one tooltip shows at a time: when one of a kind comes, the other goes.

### In a small or much enlarged window

At 200% a window has half as many pixels each way, and a large pointer takes a good part of it. A tooltip that does not fit anywhere clear of the pointer **is made to fit**: it gets narrower, its lines break, and it goes into the room that shows the most of it, above, below, right or left of where the pointer reaches. A tooltip of a thing can be scrolled when it still does not fit; one that follows the pointer is cut off, since nothing can reach it. A tooltip that the mouse brought is never under the pointer, and no tooltip is cut off by the edge of the window.

### Times

"3 minutes ago" has the exact time as its tooltip, for the mouse. The Tab key does not stop at it: there is one in every row of a table. For a screen reader the exact time is in the text itself, after the words.

### What a button will do

Where a tooltip says what a button will do ("Remove this page, and the memory made of it"), a screen reader has the same words as the description of the button whenever it comes to it, not only while the tooltip shows.

## Where a following tooltip goes

On **Preferences**, under **Where a tooltip goes that follows the pointer**:

| Choice | The tooltip is |
|---|---|
| **Above the pointer** | above the tip of the arrow. This is the usual |
| **Below the pointer's foot** | under the pointer, as far down as the pointer is tall |

Near the top of the window there is no room above, and near the bottom none below: the tooltip then takes the other place, and beside the pointer when neither has room.

## If a tooltip is covered

- The pointer is taller than the slider says. Match them again on **Preferences**. The zoom of the page does not matter for that.
- The system's pointer was made larger or smaller since. A page cannot notice that.
- Another browser, or the same browser after its site data was cleared, starts at 32 again.
- A tooltip that the browser itself draws, a small pale box just under the pointer's tip, is none of HTMseek's own. A plugin may still bring one; please report where you saw it.
