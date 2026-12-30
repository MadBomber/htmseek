// Where a tooltip goes so that the pointer does not cover it. The owner of this application uses a very large
// pointer; a page cannot ask the system how large it is, so its height is a setting (pointer.js).
//
// The hot spot of an arrow is its tip, at the top left: the arrow reaches down and to the right from there. So what
// stands above the hot spot is clear of an arrow of any size, and what stands below has to begin under its foot.
// Everything here is counted in the window, in CSS pixels, and nothing here touches the page.

export const GAP = 10;      // px between a tooltip and what it must not touch, and between it and the window's edge
export const WIDE = 2 / 3;  // an arrow is about two thirds as wide as it is tall

const within = (value, least, most) => Math.max(least, Math.min(value, most));

/** The room an arrow takes whose hot spot is at x, y.
 *  @returns { left, top, right, bottom } */
export const arrow = (x, y, height) => ({ left: x, top: y, right: x + height * WIDE, bottom: y + height });

/** Whether two rectangles { left, top, right, bottom } have a point in common */
export const touching = (a, b) => a.left < b.right && b.left < a.right && a.top < b.bottom && b.top < a.bottom;

/** Where a tooltip goes that belongs to a thing of the page: above it; below it, under the pointer's foot, when there
 *  is no room above; beside it when there is room neither way; and over it only when the window has no room at all.
 *  @param thing    { left, top, right, bottom } of what it describes, in the window
 *  @param pointer  the height to keep clear of, 0 when the keyboard brought the tooltip
 *  @param window   { across, down }: the width and the height of the window
 *  @returns { left, top, side }; side is 'above', 'below', 'right', 'left' or 'over' */
export function beside(thing, { width, height }, pointer, { across, down }) {
  const left = within(thing.left, GAP, across - width - GAP);
  const above = thing.top - GAP - height, below = thing.bottom + pointer + GAP;
  if (above >= GAP) return { left, top: above, side: 'above' };
  if (below + height <= down - GAP) return { left, top: below, side: 'below' };
  const top = within(thing.top, GAP, down - height - GAP);
  const after = thing.right + pointer * WIDE + GAP, before = thing.left - GAP - width; // the pointer is somewhere on the thing
  if (after + width <= across - GAP) return { left: after, top, side: 'right' };
  if (before >= GAP) return { left: before, top, side: 'left' };
  return { left, top: GAP, side: 'over' };
}

/** Where a tooltip goes that follows the pointer, because what it describes is no element: above the hot spot or
 *  under the pointer's foot, as the reader chose; the other of the two when the chosen one has no room; beside the
 *  pointer when neither has.
 *  @param place    'above' or 'below'
 *  @param pointer  its height
 *  @param at       { x, y } of the hot spot, and { width, height } of the tooltip
 *  @returns { left, top, side }; side is 'above', 'below', 'right', 'left' or 'over' */
export function clear(place, pointer, { x, y, width, height }, { across, down }) {
  const left = within(x, GAP, across - width - GAP);
  const above = y - GAP - height, below = y + pointer + GAP;
  const tops = { above, below }, fits = { above: above >= GAP, below: below + height <= down - GAP };
  const side = (place === 'below' ? ['below', 'above'] : ['above', 'below']).find(one => fits[one]);
  if (side) return { left, top: tops[side], side };
  const top = within(y, GAP, down - height - GAP);
  const after = x + pointer * WIDE + GAP, before = x - GAP - width;
  if (after + width <= across - GAP) return { left: after, top, side: 'right' };
  if (before >= GAP) return { left: before, top, side: 'left' };
  return { left, top: GAP, side: 'over' };
}
