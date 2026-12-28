// What the views share.
//
//   selection  the one thing the drawer shows: { kind, id } or null
//   focus      a set of articles that the old views light up: { ids: Set, label } or null. It goes with
//              them (step 4.7); what is searched is in the address, see state.js
//
// on(name, handler) returns the function that stops listening. A view keeps
// those and calls them in unmount; ctx.on (see main.js) does so by itself.

import { go, now } from './state.js';

const target = new EventTarget();
export const state = { selection: null, focus: null };

export function on(name, handler) {
  const listen = event => handler(event.detail);
  target.addEventListener(name, listen);
  return () => target.removeEventListener(name, listen);
}
export const emit = (name, detail) => target.dispatchEvent(new CustomEvent(name, { detail }));

/** kind: article | proposition | entity | tag | topic. id: the database id (a topic's position).
 *  In the search a document that is open is part of the address, and going from one to the next is no step. */
export function select(kind, id) {
  const { view, open } = now(), next = kind === 'article' ? Number(id) : null;
  if (view === 'search' && (kind === 'article' || kind == null) && open !== next) go({ open: next }, { replace: open !== null && next !== null });
  else choose(kind, id);
}

/** Says what is open without a word to the address, for main.js, which reads it there. */
export function choose(kind, id) {
  state.selection = kind == null ? null : { kind, id: Number(id) };
  emit('selection', state.selection);
}

/** Lights up these articles in every view; focus(null) stops it. */
export function focus(ids, label = '') {
  const set = ids && new Set([...ids].map(Number));
  state.focus = set && set.size ? { ids: set, label } : null;
  emit('focus', state.focus);
}

// There is no label for what is lit any more, so Esc puts it out once the drawer is closed. It goes with focus
globalThis.addEventListener?.('keydown', event => { if (event.key === 'Escape' && state.focus && !state.selection) focus(null); });
