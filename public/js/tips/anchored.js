// The tooltip of a thing that has a place of its own in the page: a button, a chip, a badge, a text that is cut off.
// It stands above the thing, where no pointer covers it (place.js), comes for the keyboard's focus as for the mouse,
// stays while the pointer is moved onto it, so that it can be read and its text selected, goes with Escape, and is
// tied to its thing with aria-describedby. One for the page; what has a tooltip says so with data-tip (tipped() in
// ../tips.js, and the helper of the same name for the views).
import { beside } from './place.js';
import { pointer } from './pointer.js';
import { card } from './card.js';

export const ID = 'tip';
const LINGER = 220; // ms it stays after the pointer has left, so that the pointer can be moved onto it
const given = new WeakMap(); // element => { what, wide, click }: what data-tip cannot say

let box = null, owner = null, clearance = 0, by = null, leaving = 0, watcher = null;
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

// Turbo may have put another body in the place of the one it was in
function frame() {
  if (!box) {
    box = Object.assign(document.createElement('div'), { id: ID, hidden: true });
    box.setAttribute('role', 'tooltip');
    if (layered()) box.setAttribute('popover', 'manual');
    box.setAttribute('data-turbo-permanent', '');
    box.addEventListener('mouseenter', () => clearTimeout(leaving));
    box.addEventListener('mouseleave', leaveSoon);
  }
  if (!box.isConnected) document.body.append(box);
  return box;
}

function tie(element, on) {
  // what only repeats the name of the thing is not read out a second time
  if (on && element.getAttribute('aria-label') === element.dataset.tip) return;
  const value = describing(element.getAttribute('aria-describedby'), ID, on);
  if (value) element.setAttribute('aria-describedby', value); else element.removeAttribute('aria-describedby');
}

function put() {
  if (!owner) return;
  const thing = owner.getBoundingClientRect(), across = document.documentElement.clientWidth, down = innerHeight;
  if (!owner.isConnected || thing.bottom < 0 || thing.top > down || thing.right < 0 || thing.left > across) { hideAnchored(); return; }
  const { left, top, side } = beside(thing, { width: box.offsetWidth, height: box.offsetHeight }, clearance, { across, down });
  box.style.left = `${left}px`;
  box.style.top = `${top}px`;
  box.dataset.side = side;
}

/** Shows the tooltip of element.
 *  @param clear  the height of the pointer to keep clear of; 0 when no mouse brought it
 *  @param how    what brought it: 'mouse', 'keys', 'press', or nothing for a script */
export function showAnchored(element, clear = 0, how = null) {
  clearTimeout(leaving);
  const content = card(saidBy(element));
  if (!content.length) { if (owner) hideAnchored(); return; }
  const made = frame();
  if (owner !== element) { hideAnchored(); owner = element; tie(element, true); }
  by = how;
  clearance = clear;
  made.replaceChildren(...content);
  made.classList.toggle('wide', Boolean(given.get(element)?.wide));
  made.hidden = false;
  if (layered() && !made.matches(':popover-open')) made.showPopover();
  put();
  watcher ??= new MutationObserver(() => { if (owner && !owner.isConnected) hideAnchored(); });
  watcher.observe(document.body, { childList: true, subtree: true });
}

export function hideAnchored() {
  clearTimeout(leaving);
  watcher?.disconnect();
  if (owner) tie(owner, false);
  owner = by = null;
  if (!box) return;
  if (layered() && box.isConnected && box.matches(':popover-open')) box.hidePopover();
  box.hidden = true;
}

/** Hides it in a moment, unless the pointer reaches it or its thing before */
export function leaveSoon() {
  clearTimeout(leaving);
  leaving = setTimeout(hideAnchored, LINGER);
}

// A finger has no hover: what it taps is pressed, and says more only when it was made to (click)
function over(event) {
  if (event.pointerType === 'touch') return;
  if (box?.contains(event.target)) { clearTimeout(leaving); return; }
  const element = tipOf(event.target);
  if (element) showAnchored(element, pointer().size, 'mouse'); else if (owner && by === 'mouse') leaveSoon();
}

function out(event) {
  if (event.pointerType === 'touch' || !owner || by !== 'mouse' || !tipOf(event.target) || tipOf(event.relatedTarget) || box.contains(event.relatedTarget)) return;
  leaveSoon();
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
  showAnchored(element, ...(event.pointerType === 'mouse' ? [pointer().size, 'mouse'] : [0, 'press']));
}

// A finger beside it takes it away: a tapped button gets no focus everywhere, so nothing else would
function down(event) {
  if (owner && !owner.contains(event.target) && !box.contains(event.target) && by !== 'mouse') hideAnchored();
}

// A page that Turbo has drawn again, as the page Jobs is every few seconds, has the thing still, without what was
// written on it; and the tooltip may have gone with the old body
function again() {
  const [element, clear, how] = [owner, clearance, by];
  if (!element) return;
  if (!element.isConnected) { hideAnchored(); return; }
  tie(element, true);
  showAnchored(element, clear, how);
}

let started = false;

/** Listens on the document, once: what is drawn later has its tooltip without anything more. Where there is no page
 *  to listen on, as in a test of one script, nothing is done */
export function start() {
  if (started || typeof globalThis.document?.addEventListener !== 'function') return;
  started = true;
  document.addEventListener('pointerover', over);
  document.addEventListener('pointerout', out);
  document.addEventListener('focusin', focused);
  document.addEventListener('focusout', blurred);
  document.addEventListener('click', pressed);
  document.addEventListener('pointerdown', down, true);
  document.addEventListener('keydown', event => { if (event.key === 'Escape' && owner) hideAnchored(); }, true);
  // whatever scrolls, the tooltip goes with its thing
  document.addEventListener('scroll', put, { capture: true, passive: true });
  globalThis.addEventListener?.('resize', put);
  document.addEventListener('turbo:render', again);
}
