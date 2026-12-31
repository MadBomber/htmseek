// Where a tooltip goes so that the pointer does not cover it. The owner of this application uses a very large
// pointer; a page cannot ask the system how large it is, so its height is a setting (pointer.js).
//
// The hot spot of an arrow is its tip, at the top left: the arrow reaches down and to the right from there. So what
// stands above the hot spot is clear of an arrow of any size, and what stands below has to begin under its foot.
//
// The rule, for both kinds of tooltip: there is a box that the tooltip must not touch (the arrow; for a tooltip of a
// thing, the thing and every arrow whose hot spot is on it). Around that box the window has four rooms: above, below,
// right and left of it.
//   1. The tooltip goes into the first room, in the order of preference, that holds it as it is.
//   2. When none does, it is made to fit: it goes into the room that shows the most of it once it is as narrow as
//      that room (its lines break, it gets taller), and is no wider and no taller than the room. What still does not
//      fit is scrolled inside it.
//   3. When the thing with its arrows leaves no room worth the name, only the arrow where it is now is kept clear:
//      the tooltip may then stand on the thing, at the side of the window with the most room.
//   4. Only without a mouse (the keyboard brought it, and nothing can cover it) may it stand over its thing.
// So a tooltip that a mouse brought is never under the pointer, and it is always inside the window.
//
// Everything here is counted in the window, in CSS pixels, and nothing here touches the page.

export const GAP = 10;      // px between a tooltip and what it must not touch, and between it and the window's edge
export const WIDE = 2 / 3;  // an arrow is about two thirds as wide as it is tall
export const LEAST = Object.freeze({ width: 120, height: 40 }); // a room smaller than this is none

const within = (value, least, most) => Math.max(least, Math.min(value, most));
const ORDER = ['above', 'below', 'right', 'left'];

/** The box an arrow takes whose hot spot is at x, y.  @returns { left, top, right, bottom } */
export const arrow = (x, y, height) => ({ left: x, top: y, right: x + Math.ceil(height * WIDE), bottom: y + height });

/** The box of a thing and of every arrow whose hot spot is somewhere on it */
export const reach = (thing, pointer) => ({ left: thing.left, top: thing.top, right: thing.right + Math.ceil(pointer * WIDE), bottom: thing.bottom + pointer });

/** Whether two boxes { left, top, right, bottom } have a point in common */
export const touching = (a, b) => a.left < b.right && b.left < a.right && a.top < b.bottom && b.top < a.bottom;

/** The four rooms of the window around a box, each a gap away from it and from the window's edge.
 *  @returns { above, below, right, left }, each { left, top, right, bottom }; one without room has right < left or bottom < top */
export function rooms(keep, { across, down }) {
  const all = { left: GAP, top: GAP, right: across - GAP, bottom: down - GAP };
  return {
    above: { ...all, bottom: Math.min(all.bottom, keep.top - GAP) },
    below: { ...all, top: Math.max(all.top, keep.bottom + GAP) },
    right: { ...all, left: Math.max(all.left, keep.right + GAP) },
    left: { ...all, right: Math.min(all.right, keep.left - GAP) }
  };
}

/** Where a tooltip of this size stands in a room: against the side of the room that is nearest to what it describes,
 *  and along that side as near to toward as the room lets it.
 *  @param side    'above', 'below', 'right', 'left', or 'over' for a room that is the whole window
 *  @param toward  { x, y }: where it would begin if nothing were in the way
 *  @returns { left, top } */
export function seat(side, room, { width, height }, toward) {
  const along = within(toward.x, room.left, Math.max(room.left, room.right - width));
  const beside = within(toward.y, room.top, Math.max(room.top, room.bottom - height));
  if (side === 'above') return { left: along, top: Math.max(room.top, room.bottom - height) };
  if (side === 'right') return { left: room.left, top: beside };
  if (side === 'left') return { left: Math.max(room.left, room.right - width), top: beside };
  return { left: along, top: room.top }; // below, over
}

// Rules 1 and 2. Nothing when no room is worth the name
function settle(keep, size, window, order, toward) {
  const all = rooms(keep, window), measured = side => ({ width: all[side].right - all[side].left, height: all[side].bottom - all[side].top });
  const whole = order.find(side => measured(side).width >= size.width && measured(side).height >= size.height);
  if (whole) return { ...seat(whole, all[whole], size, toward), side: whole };

  let best = null;
  for (const side of order) {
    const most = measured(side);
    if (most.width < LEAST.width || most.height < LEAST.height) continue;
    const width = Math.min(size.width, most.width), needed = Math.ceil(size.width * size.height / width); // as tall as its lines get when it is that narrow
    const share = Math.min(1, most.height / needed);
    if (!best || share > best.share) best = { side, most, share, fitted: { width, height: Math.min(needed, most.height) } };
  }
  if (!best) return null;
  return { ...seat(best.side, all[best.side], best.fitted, toward), side: best.side, most: best.most, room: all[best.side], toward };
}

/** Where a tooltip goes that belongs to a thing of the page: above it; below it, under the pointer's foot, when there
 *  is no room above; beside it when there is room neither way; and made to fit when it fits nowhere (see the rule
 *  at the top).
 *  @param thing    { left, top, right, bottom } of what it describes, in the window
 *  @param size     { width, height } of the tooltip as it is when nothing holds it in
 *  @param pointer  the height to keep clear of, 0 when the keyboard brought the tooltip
 *  @param window   { across, down }: the width and the height of the window
 *  @param at       { x, y } of the pointer's hot spot when a mouse brought the tooltip; nothing otherwise
 *  @returns { left, top, side }, side being 'above', 'below', 'right', 'left' or 'over'; and, when it had to be made to
 *    fit, { most: { width, height } } that it may measure at most, with { room, toward } for seat() once it has been
 *    measured again. { apart: true } says that only the arrow at `at` is clear, not every arrow on the thing */
export function beside(thing, size, pointer, window, at = null) {
  const toward = { x: thing.left, y: thing.top };
  const spot = settle(reach(thing, pointer), size, window, ORDER, toward);
  if (spot) return spot;
  const apart = at && pointer ? settle(arrow(at.x, at.y, pointer), size, window, ORDER, toward) : null;
  if (apart) return { ...apart, apart: true };
  return over(size, window, toward);
}

// Rule 4, and a window so small that an arrow fills it: all of the window, from its top
function over(size, { across, down }, toward) {
  const room = { left: GAP, top: GAP, right: Math.max(GAP, across - GAP), bottom: Math.max(GAP, down - GAP) };
  const most = { width: room.right - room.left, height: room.bottom - room.top };
  const fitted = { width: Math.min(size.width, most.width), height: Math.min(size.height, most.height) };
  return { ...seat('over', room, fitted, toward), side: 'over', most, room, toward };
}

/** Where a tooltip goes that follows the pointer, because what it describes is no element: above the hot spot or
 *  under the pointer's foot, as the reader chose; the other of the two when the chosen one has no room; beside the
 *  pointer when neither has; and made to fit when it fits nowhere.
 *  @param place    'above' or 'below'
 *  @param pointer  its height
 *  @param at       { x, y } of the hot spot, and { width, height } of the tooltip
 *  @returns as beside() */
export function clear(place, pointer, { x, y, width, height }, window) {
  const order = place === 'below' ? ['below', 'above', 'right', 'left'] : ORDER, toward = { x, y };
  return settle(arrow(x, y, pointer), { width, height }, window, order, toward) ?? over({ width, height }, window, toward);
}

const corners = box => [[box.left, box.top], [box.right, box.top], [box.right, box.bottom], [box.left, box.bottom]];
const turn = (o, a, b) => (a[0] - o[0]) * (b[1] - o[1]) - (a[1] - o[1]) * (b[0] - o[0]);

/** The smallest outline without a dent around some points [x, y], counter-clockwise in the window's coordinates */
export function hull(points) {
  const sorted = [...points].sort((a, b) => a[0] - b[0] || a[1] - b[1]);
  const half = from => from.reduce((kept, point) => {
    while (kept.length >= 2 && turn(kept.at(-2), kept.at(-1), point) <= 0) kept.pop();
    return [...kept, point];
  }, []);
  const lower = half(sorted), upper = half(sorted.toReversed());
  return [...lower.slice(0, -1), ...upper.slice(0, -1)];
}

/** Whether a point is on the way from one box to another: in the corridor that has both boxes at its ends. A
 *  pointer in it may be on its way to the tooltip, however long it takes.
 *  @param point  { x, y } */
export function between({ x, y }, a, b) {
  const outline = hull([...corners(a), ...corners(b)]);
  if (outline.length < 3) return false;
  return outline.every((from, i) => turn(from, outline[(i + 1) % outline.length], [x, y]) >= 0);
}

/** Whether anything of a thing can be seen: it is in the window and in every box that cuts off what is scrolled out
 *  of it.
 *  @param clips  the boxes of the ancestors that cut off */
export function shows(thing, clips, { across, down }) {
  const seen = clips.reduce((kept, clip) => ({ left: Math.max(kept.left, clip.left), top: Math.max(kept.top, clip.top), right: Math.min(kept.right, clip.right), bottom: Math.min(kept.bottom, clip.bottom) }),
    { left: 0, top: 0, right: across, bottom: down });
  return seen.right > seen.left && seen.bottom > seen.top && touching(thing, seen);
}
