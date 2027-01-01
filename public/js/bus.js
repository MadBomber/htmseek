// What the views share.
//
//   selection  the one thing the drawer shows: { kind, id } or null
// What is searched is in the address, see state.js.
//
// on(name, handler) returns the function that stops listening. A view keeps
// those and calls them in unmount; ctx.on (see main.js) does so by itself.

import { go, now } from './state.js';

const target = new EventTarget();
export const state = { selection: null };

export function on(name, handler) {
  const listen = event => handler(event.detail);
  target.addEventListener(name, listen);
  return () => target.removeEventListener(name, listen);
}
export const emit = (name, detail) => target.dispatchEvent(new CustomEvent(name, { detail }));

/** kind: article | proposition | entity | tag. id: the database id.
 *  In the search a document that is open is part of the address, and going from one to the next is no step. Anything else
 *  is not: the address then names no document, as the drawer shows none, and Back leads to the one that was open. */
export function select(kind, id) {
  const { view, open } = now(), next = kind === 'article' ? Number(id) : null;
  if (view === 'search' && (kind === 'article' || kind == null) && open !== next) go({ open: next }, { replace: open !== null && next !== null });
  else {
    choose(kind, id);
    if (view === 'search' && open !== null) go({ open: null });
  }
}

/** Says what is open without a word to the address, for main.js, which reads it there. */
export function choose(kind, id) {
  state.selection = kind == null ? null : { kind, id: Number(id) };
  emit('selection', state.selection);
}
