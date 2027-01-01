// The tooltip that follows the pointer, for what is no element of the page and so has no place a tooltip could be
// tied to: a point of the Graph tab's canvas, a mark of a chart. It is the library float-tooltip, which the graph
// brings anyway, fetched when the first of them is shown. The library puts it 21 px under the hot spot, which is
// inside a large pointer; here it goes above the hot spot or under the pointer's foot, as the reader chose
// (pointer.js), to the other side only when there is no room, and is made to fit where it fits nowhere (place.js).
//
// Nobody can move the pointer onto it, and the keyboard never brings it: whoever shows one has to say the same in
// another way as well. So it cannot be scrolled either: what does not fit into the room it has is cut off.
import { clear, seat, GAP } from './place.js';
import { pointer } from './pointer.js';
import { card } from './card.js';
import { kind, only } from './one.js';

const UNSEEN = { width: 240, height: 96 }; // what one is taken to measure before it has been shown
let made = null;       // the promise of { tooltip, box }
let now = null;        // { tooltip, box } once the library is here
let at = null;         // where the pointer was last seen
let finger = false;     // whether that was a finger and no mouse
let wanted = false;    // what the last call asked for: the library may come after it

/** The library, once for the page. Its name is in the page's import map (config/importmap.rb) */
export const library = () => import('float-tooltip');

/** The two parts of the translate that the library is given: a px length across, and down either a px length or,
 *  for above, the tooltip's own height and the gap, which holds whatever it measures. One that was made to fit has
 *  been measured, and is told in px.
 *  @param spot  { left, top, side, most } of place.js   @param at  { x, y } of the hot spot */
export const offsets = (spot, { x, y }) => [`${spot.left - x}px`, spot.side === 'above' && !spot.most ? `calc(-100% - ${GAP}px)` : `${spot.top - y}px`];

function build({ default: Tooltip }) {
  const stage = document.body, tooltip = new Tooltip(stage), box = [...stage.querySelectorAll(':scope > .float-tooltip-kap')].at(-1);
  box.setAttribute('aria-hidden', 'true'); // what it says is said elsewhere for who does not see it
  now = { tooltip, box };
  // what it says has changed, and so has its size: it is placed again where the pointer is
  new MutationObserver(() => again(now)).observe(box, { childList: true, subtree: true, characterData: true });
  return now;
}

const measured = box => box.offsetWidth ? { width: box.offsetWidth, height: box.offsetHeight } : UNSEEN;

// Before the library's own listener, which places the tooltip by what it is told here
function put({ clientX: x, clientY: y }) {
  if (!now?.box.isConnected) return;
  const { tooltip, box } = now, { size, place } = pointer(), side = finger ? 'above' : place; // a hand comes from below
  box.style.maxWidth = box.style.maxHeight = '';
  let spot = clear(side, size, { x, y, ...measured(box) }, { across: document.documentElement.clientWidth, down: innerHeight });
  if (spot.most) {
    box.style.maxWidth = `${spot.most.width}px`;
    box.style.maxHeight = `${spot.most.height}px`;
    spot = { ...spot, ...seat(spot.side, spot.room, measured(box), spot.toward) };
  }
  const [across, down] = offsets(spot, { x, y });
  tooltip.offsetX(across).offsetY(down);
}

// The library shows and places it when the mouse moves. It is told so where the pointer is, when what it says has changed
function again({ tooltip }) {
  if (at && tooltip.content()) document.body.dispatchEvent(new MouseEvent('mousemove', { clientX: at.x, clientY: at.y }));
}

/** Where a finger is, which no mousemove says in time. Each touch takes away what the last one brought; what it brings
 *  itself comes after, since this listens first */
export function touched(event) {
  const was = finger;
  finger = event.pointerType === 'touch';
  if (!finger) { if (was) unfollow(); return; } // the mouse is back
  if (event.type === 'pointerdown') unfollow();
  at = { x: event.clientX, y: event.clientY };
  put(event);
}

/** Whether it was a finger that pointed last, and no mouse */
export const fingered = () => finger;

// Turbo puts another body in the place of the one the library's element was in: then it is made anew
function ready(make) {
  if (now && !now.box.isConnected) made = now = null;
  return (made ??= make().then(build));
}

/** Shows what at the pointer, until unfollow().
 *  @param what  a text, or { kind, title, lines, act }: see card.js
 *  @param make  gives the library, for a test */
export async function follow(what, make = library) {
  wanted = what;
  only('following');
  const shown = await ready(make);
  if (wanted !== what) return;
  const holder = document.createElement('div');
  holder.append(...card(what));
  shown.tooltip.content(holder.innerHTML || false); // the library cleans it once more
  again(shown);
}

/** Takes it away */
export function unfollow() {
  wanted = false;
  now?.tooltip.content(false);
}

// Turbo keeps a copy of the page to show it at once when the reader comes back: a tooltip is no part of it
function leave() {
  unfollow();
  now?.box.remove();
  made = now = null;
}

kind('following', unfollow);
if (typeof globalThis.document?.addEventListener === 'function') {
  // where the pointer is, from the first: the library is told of it when it comes
  document.addEventListener('mousemove', event => { at = { x: event.clientX, y: event.clientY }; put(event); }, true);
  for (const name of ['pointerdown', 'pointermove']) document.addEventListener(name, touched, { capture: true, passive: true });
  document.addEventListener('pointercancel', event => { if (event.pointerType === 'touch') unfollow(); }); // it scrolls the page
  document.addEventListener('turbo:before-cache', leave);
}
