// The tooltip that follows the pointer, for what is no element of the page and so has no place a tooltip could be
// tied to: a point of the Graph tab's canvas, a mark of a chart. It is the library float-tooltip, which the graph
// brings anyway, fetched when the first of them is shown. The library puts it 21 px under the hot spot, which is
// inside a large pointer; here it goes above the hot spot or under the pointer's foot, as the reader chose
// (pointer.js), and to the other side only when there is no room (place.js).
//
// Nobody can move the pointer onto it, and the keyboard never brings it: whoever shows one has to say the same in
// another way as well.
import { clear, GAP } from './place.js';
import { pointer } from './pointer.js';
import { card } from './card.js';

const UNSEEN = { width: 240, height: 96 }; // what one is taken to measure before it has been shown
let made = null;       // the promise of { tooltip, box }
let at = null;         // where the pointer was last seen
let wanted = false;    // what the last call asked for: the library may come after it

/** The library, once for the page. Its name is in the page's import map (config/importmap.rb) */
export const library = () => import('float-tooltip');

/** The two parts of the translate that the library is given: a px length across, and down either a px length or,
 *  for above, the tooltip's own height and the gap, which holds whatever it measures.
 *  @param spot  { left, top, side } of place.js   @param at  { x, y } of the hot spot */
export const offsets = (spot, { x, y }) => [`${spot.left - x}px`, spot.side === 'above' ? `calc(-100% - ${GAP}px)` : `${spot.top - y}px`];

function build({ default: Tooltip }) {
  const stage = document.body;
  // before the library's own listener, which places it by what it is told here
  stage.addEventListener('mousemove', event => place(event), true);
  const tooltip = new Tooltip(stage), box = [...stage.querySelectorAll(':scope > .float-tooltip-kap')].at(-1);
  box.setAttribute('aria-hidden', 'true'); // what it says is said elsewhere for who does not see it
  const shown = { tooltip, box };
  // what it says has changed, and so has its size: it is placed again where the pointer is
  new MutationObserver(() => again(shown)).observe(box, { childList: true, subtree: true, characterData: true });
  return shown;

  function place({ clientX: x, clientY: y }) {
    const { size, place: side } = pointer(), measured = box.offsetWidth ? { width: box.offsetWidth, height: box.offsetHeight } : UNSEEN;
    const [across, down] = offsets(clear(side, size, { x, y, ...measured }, { across: document.documentElement.clientWidth, down: innerHeight }), { x, y });
    tooltip.offsetX(across).offsetY(down);
  }
}

// The library shows and places it when the mouse moves. It is told so where the pointer is, when what it says has changed
function again({ tooltip }) {
  if (at && tooltip.content()) document.body.dispatchEvent(new MouseEvent('mousemove', { clientX: at.x, clientY: at.y }));
}

/** Shows what at the pointer, until unfollow().
 *  @param what  a text, or { kind, title, lines, act }: see card.js
 *  @param make  gives the library, for a test */
export async function follow(what, make = library) {
  wanted = what;
  const shown = await (made ??= make().then(build));
  if (wanted !== what) return;
  const holder = document.createElement('div');
  holder.append(...card(what));
  shown.tooltip.content(holder.innerHTML || false); // the library cleans it once more
  again(shown);
}

/** Takes it away */
export function unfollow() {
  wanted = false;
  made?.then(({ tooltip }) => tooltip.content(false));
}

// where the pointer is, from the first: the library is told of it when it comes
globalThis.document?.addEventListener?.('mousemove', event => { at = { x: event.clientX, y: event.clientY }; }, { capture: true, passive: true });
