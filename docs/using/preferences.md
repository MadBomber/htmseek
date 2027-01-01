# Preferences

**Preferences** in the rail holds two things: how tall your pointer is, and where a tooltip goes. Everybody has this page, signed in or not.

Your browser keeps both, and neither is sent to the server. Another browser, or another computer, has its own.

How much a graph draws is kept by the browser too. You choose it above the picture: see [Graph](graph.md#how-much-is-drawn).

The theme is chosen in the rail, not on this page, and it is kept differently: see [The theme](#the-theme).

![The Preferences page: a slider for the height of the pointer, set to 96 pixels, and a stand-in pointer of that height drawn on the page; below it the choice of where a following tooltip goes](../images/preferences.webp)

## Why the page exists

A tooltip is the small text that appears when you point at a thing. It must not come up under the pointer, where you cannot read it.

A web page cannot ask the system how large your pointer is. HTMseek assumes a pointer 32 pixels tall. If you made yours larger, in the system settings of your Mac or with a tool for low vision, a tooltip can hide behind it. So you tell HTMseek the height once, and every tooltip keeps clear of a pointer that tall.

## Set the height of your pointer

1. Open **Preferences**.
2. See that **Draw a stand-in pointer of that height on this page** is ticked. An outline of a pointer is then drawn where your pointer is.
3. Move the slider **The height of your pointer** until the outline is as tall as your pointer. Use the mouse, or the arrow keys once the slider has the focus.
4. Try it in the box **Try it**, lower on the page.

The slider goes from 16 to 160 pixels. The setting applies at once, on every page, and is kept.

**Back to the usual** returns to 32 pixels and to a tooltip above the pointer.

### The number and the zoom

The number is the height in pixels of the page at its present zoom. When you zoom the page, your pointer stays as large as it is. HTMseek keeps the height in pixels of the screen and counts it anew for every zoom. So after zooming in, the page shows a smaller number, and the tooltips still keep clear of the same pointer. You need not set it again.

## Where a tooltip appears

There are two sorts of tooltip.

**A tooltip that belongs to a thing**, such as a button, a count or a date, stands **above that thing**. It is the same place whether you point at the thing or reach it with ++tab++. A pointer that points at the thing is below the tooltip and does not cover it. Where there is no room above, the tooltip goes below the thing, and then below the foot of a pointer as tall as you said.

![A button with its tooltip above it, clear of the pointer](../images/tooltip-thing.webp)

**A tooltip that follows the pointer** is found in two places only: the picture of the [Graph](graph.md) tab and the marks of a [chart](charts.md). A point of a picture is nothing that a tooltip could stand beside, so it goes where the pointer is. You choose where:

- **Above the pointer**, which is the usual;
- **Below the pointer's foot**, which is as far below the tip as your pointer is tall.

![A tooltip that follows the pointer, above its tip](../images/tooltip-following.webp)

![The same tooltip set to appear below the foot of a pointer 96 pixels tall](../images/tooltip-below.webp)

## Reading a tooltip without the mouse

- ++tab++ to a thing shows its tooltip.
- ++esc++ takes the tooltip away.
- A screen reader reads the text of a tooltip from the thing itself.
- Every chart has its numbers as a table: a chart of the Distributions tab with the button **Table**, any other chart with **The numbers as a table** under it.

On a touch screen, touch a mark of a chart: its tooltip stands above your finger and stays until you touch elsewhere. Where a touch on the mark does something, as in an answer, it does that; use the table to read the numbers.

## The theme

The small list in the rail, above *Collections*, sets the colours: **Light**, **Dark**, or **System**, which follows the setting of your Mac. The choice is kept in a cookie of this browser, named `theme`. Unlike the height of the pointer, it is sent to the server with every page, so that a page arrives in your theme.

![The search page in the light theme](../images/search-light.webp)

Who has not chosen gets the theme that the setting *default_theme* names. It is *dark* unless an administrator changed it.

The pictures of this manual show the dark theme.

## If a tooltip is still covered

- Set the height again with the stand-in pointer. It is easy to set it too low.
- For the graph and the charts, try **Below the pointer's foot**.
- If one still comes up under the pointer, that is a fault. Report it with the page and the thing you pointed at.
