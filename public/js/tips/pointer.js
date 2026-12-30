// How tall the reader's pointer is, and where a tooltip goes that follows it. It says something about the computer
// in front of the reader and nothing about a collection, so the browser keeps it (localStorage) and the server never
// hears of it. The page Preferences changes it (preferences.js).

export const KEY = 'htmseek-pointer';
export const SMALLEST = 16, LARGEST = 160;
export const PLACES = ['above', 'below'];
/** 32 px is taller than the arrow that macOS, Windows and the Linux desktops draw when nothing was changed */
export const USUAL = Object.freeze({ size: 32, place: 'above' });
export const CHANGED = 'pointerpreference'; // dispatched on the window when it changes

/** What is kept, as it may be used: whatever is missing, not a number or out of range gives way to what is usual.
 *  @param text  what the browser keeps, or nothing
 *  @returns { size, place } */
export function read(text) {
  let kept = {};
  try { kept = JSON.parse(text || '{}') ?? {}; } catch { kept = {}; }
  const size = Number(kept.size);
  return {
    size: Number.isFinite(size) && kept.size != null && kept.size !== '' ? Math.round(Math.max(SMALLEST, Math.min(size, LARGEST))) : USUAL.size,
    place: PLACES.includes(kept.place) ? kept.place : USUAL.place
  };
}

// A browser that keeps nothing (a private window may refuse) has the usual, and what is chosen lasts as long as the page
const store = () => { try { return globalThis.localStorage ?? null; } catch { return null; } };
let now = null;

/** @returns { size, place } as they are now */
export function pointer() {
  if (!now) {
    let text = null;
    try { text = store()?.getItem(KEY); } catch { text = null; }
    now = read(text);
  }
  return now;
}

/** Changes some of it, for this page at once and for every later one of this browser.
 *  @param change  { size } or { place } or both
 *  @returns what holds now */
export function keep(change) {
  now = read(JSON.stringify({ ...pointer(), ...change }));
  try { store()?.setItem(KEY, JSON.stringify(now)); } catch { /* it holds for this page */ }
  globalThis.dispatchEvent?.(new Event(CHANGED));
  return now;
}

// Another window of this browser changed it
globalThis.addEventListener?.('storage', event => {
  if (event.key !== KEY && event.key !== null) return;
  now = null;
  globalThis.dispatchEvent?.(new Event(CHANGED));
});
