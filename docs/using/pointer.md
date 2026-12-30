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

The browser keeps the setting on this computer, for every collection. Nothing of it is sent to the server: it describes the computer in front of you, and another browser or another computer has its own. A browser that is told to forget its site data forgets it too, and a private window may keep it only until it is closed.

## The two kinds of tooltip

| | Where it appears | Where it is used |
|---|---|---|
| Of a thing of the page | Above the thing. Below it, under the foot of the pointer, when there is no room above; beside it when there is room neither way | Buttons, names, times, bars, text that was cut off, the citations of an answer |
| Following the pointer | Above the tip of the pointer, or below its foot, as you choose | The picture of the [Graph](graph.md) tab and the marks of a [chart](charts.md): a point of a picture is nothing a tooltip could stand beside |

Above is free of a pointer of any size, because an arrow reaches down and to the right of its tip. That is why the height matters only where a tooltip has to go below.

A tooltip of a thing

- comes when the ++tab++ key reaches the thing, as when the pointer does;
- stays while you move the pointer onto it, so its text can be read slowly, selected and copied;
- goes away with ++esc++, when the pointer has left it and its thing, and when the focus moves on;
- is read out by a screen reader as the description of its thing.

A tooltip that follows the pointer cannot be reached with the pointer or with the keyboard. What it says is always on the page as well: for the picture in the lists below it, for a chart in its **Table**.

## Where a following tooltip goes

On **Preferences**, under **Where a tooltip goes that follows the pointer**:

| Choice | The tooltip is |
|---|---|
| **Above the pointer** | above the tip of the arrow. This is the usual |
| **Below the pointer's foot** | under the pointer, as far down as the pointer is tall |

Near the top of the window there is no room above, and near the bottom none below: the tooltip then takes the other place. It is never cut off by the edge of the window.

## If a tooltip is covered

- The pointer is taller than the slider says. Match them again on **Preferences**.
- Another browser, or the same browser after its site data was cleared, starts at 32 again.
- A tooltip that the browser itself draws, a small pale box just under the pointer's tip, is none of HTMseek's own. A plugin may still bring one; please report where you saw it.
