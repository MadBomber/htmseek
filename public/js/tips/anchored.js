// The tooltip of a thing that has a place of its own in the page: a button, a chip, a badge, a text that is cut off.
// It stands above the thing, where no pointer covers it (place.js), comes for the keyboard's focus as for the mouse,
// stays while the pointer is moved onto it, so that it can be read and its text selected, goes with Escape, and is
// tied to its thing with aria-describedby. One for the page; what has a tooltip says so with data-tip (tipped() in
// ../tips.js, and the helper of the same name for the views).
import { beside, between, seat, shows } from './place.js';
import { pointer } from './pointer.js';
import { card } from './card.js';
import { kind, none, only } from './one.js';

export const ID = 'tip';
const LINGER = 220; // ms it stays after the pointer has left it, its thing and the way between them
const REST = 450;   // ms the pointer has to rest on another thing on that way before that thing's tooltip comes
const CUTS = /auto|scroll|hidden|clip/;
const given = new WeakMap(); // element => { what, wide, click, standing }: what data-tip cannot say

let box = null, owner = null, clearance = 0, by = null, leaving = 0, resting = 0, watcher = null;
let at = null;     // { x, y }: where the pointer was last seen
let placed = null; // what place.js said last
const layered = () => typeof box.showPopover === 'function'; // above a dialog too, which nothing else is

/** Says of an element what its tooltip is, when that is more than a text. See tipped() in ../tips.js */
export const give = (element, more) => { given.set(element, more); };

/** The thing with a tooltip that target is, or is in */
export const tipOf = target => target instanceof Element ? target.closest('[data-tip]') : null;

/** What the tooltip of an element says: card() makes elements of it */
export function saidBy(element) {
  const more = given.get(element);
  if (more) return more.what;
  const { tip, tipKind, tipAct } = element.dataset;
  return tipKind || tipAct ? { kind: tipKind, title: tip, act: tipAct } : tip;
}

/** The value of aria-describedby with one id more, or one fewer; null when nothing is left */
export function describing(value, id, add) {
  const ids = (value ?? '').split(/\s+/).filter(one => one && one !== id);
  if (add) ids.push(id);
  return ids.length ? ids.join(' ') : null;
}

// One box for the page. Turbo may have put another body in the place of the one it was in, and a page it kept may
// have brought a copy of the box with it (its snapshot is a copy of the body): none but ours has the id. It is in the
// dialog that its thing is in: all else is inert while a modal one is open, so nobody could move onto it
function frame(element) {
  if (!box) {
    box = Object.assign(document.createElement('div'), { id: ID, hidden: true });
    box.setAttribute('role', 'tooltip');
    if (layered()) box.setAttribute('popover', 'manual');
    box.setAttribute('data-turbo-permanent', '');
  }
  for (const copy of document.querySelectorAll(`[id="${ID}"]`)) if (copy !== box) copy.remove();
  const home = element.closest('dialog') ?? document.body;
  if (box.parentNode !== home) home.append(box);
  return box;
}

// A text that is cut off in the picture is whole for a screen reader
const repeats = element => element.getAttribute('aria-label') === element.dataset.tip || Boolean(element.dataset.tip) && element.textContent.includes(element.dataset.tip);

function tie(element, on) {
  // what only repeats the name of the thing or the words in it, or stands in the page for it anyway (said.js), is not read out twice
  if (on && (repeats(element) || given.get(element)?.standing)) return;
  const value = describing(element.getAttribute('aria-describedby'), ID, on);
  if (value) element.setAttribute('aria-describedby', value); else element.removeAttribute('aria-describedby');
}

const boxOf = element => element.getBoundingClientRect();
const measured = () => ({ width: box.offsetWidth, height: box.offsetHeight });
const frameOf = () => ({ across: document.documentElement.clientWidth, down: innerHeight });

/** Whether an element can be seen: it is drawn (not hidden, nor in anything hidden), and neither the window nor
 *  anything it is scrolled in cuts all of it off */
export function seen(element) {
  if (!element.isConnected) return false;
  if (typeof element.checkVisibility === 'function' && !element.checkVisibility({ visibilityProperty: true, contentVisibilityAuto: true })) return false;
  const clips = [];
  let fixed = getComputedStyle(element).position === 'fixed';
  for (let parent = element.parentElement; parent && parent !== document.documentElement && !fixed; parent = parent.parentElement) {
    const style = getComputedStyle(parent);
    if (CUTS.test(`${style.overflowX} ${style.overflowY}`)) clips.push(boxOf(parent));
    fixed = style.position === 'fixed'; // what is fixed is cut off by nothing above it
  }
  return shows(boxOf(element), clips, frameOf());
}

function put() {
  if (!owner) return;
  if (!seen(owner)) { hideAnchored(); return; }
  box.style.maxWidth = box.style.maxHeight = '';
  let spot = beside(boxOf(owner), measured(), clearance, frameOf(), by === 'mouse' ? at : null);
  if (spot.most) {
    // made to fit: no wider and no taller than its room, and it is measured again, since its lines break anew
    box.style.maxWidth = `${spot.most.width}px`;
    box.style.maxHeight = `${spot.most.height}px`;
    spot = { ...spot, ...seat(spot.side, spot.room, measured(), spot.toward) };
  }
  placed = spot;
  box.style.left = `${spot.left}px`;
  box.style.top = `${spot.top}px`;
  box.dataset.side = spot.side;
}

/** Shows the tooltip of element.
 *  @param clear  the height of the pointer to keep clear of; 0 when no mouse brought it
 *  @param how    what brought it: 'mouse', 'keys', 'press', or nothing for a script */
export function showAnchored(element, clear = 0, how = null) {
  stay();
  const content = card(saidBy(element));
  if (!content.length) { if (owner) hideAnchored(); return; }
  only('anchored');
  if (owner !== element) hideAnchored();
  const made = frame(element);
  if (owner !== element) { owner = element; tie(element, true); }
  by = how;
  clearance = clear;
  made.replaceChildren(...content);
  made.scrollTop = 0;
  made.classList.toggle('wide', Boolean(given.get(element)?.wide));
  // until it has its place it is where the style sheet puts it, which may be under the pointer: nothing is there yet
  made.style.visibility = 'hidden';
  made.hidden = false;
  if (layered() && !made.matches(':popover-open')) made.showPopover();
  put();
  made.style.visibility = '';
  if (!owner) return; // it cannot be seen
  // its thing may leave the page, or be hidden where it is
  watcher ??= new MutationObserver(() => { if (owner && !seen(owner)) hideAnchored(); });
  watcher.observe(document.body, { childList: true, subtree: true, attributes: true, attributeFilter: ['hidden', 'class', 'style', 'open', 'inert'] });
}

export function hideAnchored() {
  stay();
  watcher?.disconnect();
  if (owner) tie(owner, false);
  owner = by = placed = null;
  if (!box) return;
  if (layered() && box.isConnected && box.matches(':popover-open')) box.hidePopover();
  box.hidden = true;
}

// It stays: the pointer is on it, on its thing or on the way between them
function stay() {
  clearTimeout(leaving);
  clearTimeout(resting);
  leaving = resting = 0;
}

/** Hides it in a moment, unless the pointer comes back before. The moment is counted once: a pointer that moves on
 *  elsewhere does not begin it again and again */
export function leaveSoon() {
  leaving ||= setTimeout(hideAnchored, LINGER);
}

// Whether the pointer is on the way from the thing to its tooltip. Below the thing the tooltip begins under the
// pointer's foot, a pointer's height away: nobody crosses that in a moment
const onTheWay = () => Boolean(owner && by === 'mouse' && at && between(at, boxOf(owner), boxOf(box)));

// A finger has no hover: what it taps is pressed, and says more only when it was made to (click)
function over(event) {
  if (event.pointerType === 'touch') return;
  at = { x: event.clientX, y: event.clientY };
  if (box?.contains(event.target)) { stay(); return; }
  const element = tipOf(event.target);
  if (!element) return; // where the pointer goes from here, moved() sees
  if (element === owner && by === 'mouse') { stay(); return; }
  const show = () => showAnchored(element, pointer().size, 'mouse');
  // another thing on the way to the tooltip: its own comes only when the pointer rests on it
  if (element !== owner && onTheWay()) { clearTimeout(resting); resting = setTimeout(show, REST); } else show();
}

function out(event) {
  if (event.pointerType === 'touch' || !owner || by !== 'mouse') return;
  clearTimeout(resting);
  resting = 0;
  if (!event.relatedTarget) leaveSoon(); // it left the window, and nothing more is heard of it
}

function moved(event) {
  if (event.pointerType === 'touch') return;
  at = { x: event.clientX, y: event.clientY };
  if (!owner || by !== 'mouse') return;
  if (placed?.apart) put(); // only the arrow where it was is clear: it has moved
  if (!owner) return;
  if (owner.contains(event.target) || box.contains(event.target) || onTheWay()) { clearTimeout(leaving); leaving = 0; } else leaveSoon();
}

// A click gives the focus too, and then the pointer is there: only the keyboard's focus is without one
function focused(event) {
  const element = tipOf(event.target);
  if (!element || !event.target.matches(':focus-visible')) return;
  showAnchored(element, 0, 'keys');
}

function blurred() { if (owner && by !== 'mouse') hideAnchored(); }

// What says more when it is pressed: a finger has no hover, and pressing it again takes the tooltip away
function pressed(event) {
  const element = tipOf(event.target);
  if (!element || !given.get(element)?.click) return;
  if (owner === element && event.pointerType === 'touch') { hideAnchored(); return; }
  if (event.pointerType === 'mouse') at = { x: event.clientX, y: event.clientY };
  showAnchored(element, ...(event.pointerType === 'mouse' ? [pointer().size, 'mouse'] : [0, 'press']));
}

// A finger beside it takes it away: a tapped button gets no focus everywhere, so nothing else would
function down(event) {
  if (owner && !owner.contains(event.target) && !box.contains(event.target) && by !== 'mouse') hideAnchored();
}

// A page that Turbo has drawn again, as the page Jobs is every few seconds, has the thing still, without what was
// written on it; and the tooltip may have gone with the old body
function again() {
  const [element, clear, how] = left ?? [owner, clearance, by];
  left = null;
  if (!element) return;
  if (!element.isConnected) { hideAnchored(); return; }
  tie(element, true);
  showAnchored(element, clear, how);
}

// Turbo keeps a copy of the page to show it at once when the reader comes back, and takes it before it draws a page
// again: a tooltip is no part of that copy. What was showing is remembered until the page is drawn, for a thing that
// is still there then
let left = null;
function leave() {
  left = owner ? [owner, clearance, by] : null;
  hideAnchored();
  box?.remove();
}

let started = false;

/** Listens on the document, once: what is drawn later has its tooltip without anything more. Where there is no page
 *  to listen on, as in a test of one script, nothing is done */
export function start() {
  if (started || typeof globalThis.document?.addEventListener !== 'function') return;
  started = true;
  kind('anchored', hideAnchored);
  document.addEventListener('pointerover', over);
  document.addEventListener('pointerout', out);
  document.addEventListener('pointermove', moved, { passive: true });
  document.addEventListener('focusin', focused);
  document.addEventListener('focusout', blurred);
  document.addEventListener('click', pressed);
  document.addEventListener('pointerdown', down, true);
  // every tooltip, of either kind; and it is passed on: one press closes the drawer and the tooltip
  document.addEventListener('keydown', event => { if (event.key === 'Escape') none(); }, true);
  // whatever scrolls, the tooltip goes with its thing; what is scrolled inside the tooltip is its own business
  document.addEventListener('scroll', event => { if (!box?.contains(event.target)) put(); }, { capture: true, passive: true });
  globalThis.addEventListener?.('resize', put);
  document.addEventListener('turbo:render', again);
  document.addEventListener('turbo:before-cache', leave);
}
