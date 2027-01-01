// How tall the reader's pointer is, and where a tooltip goes that follows it. It says something about the computer
// in front of the reader and nothing about a collection, so the browser keeps it (localStorage) and the server never
// hears of it. The page Preferences changes it (preferences.js).
//
// The system draws the pointer as large as it is whatever the zoom of the page, and a page counts in CSS pixels,
// which get larger with the zoom: a pointer that is 80 px tall at 200% is 160 px tall at 100%. So the height is kept
// in pixels of the screen (device pixels: CSS pixels times devicePixelRatio when it is set) and counted back into
// CSS pixels whenever it is used, with the ratio of that moment: it changes with the zoom, and when the window is
// moved to another screen.

export const KEY = 'htmseek-pointer';
export const SMALLEST = 16, LARGEST = 160; // what the slider offers, in CSS pixels at the zoom of the moment
export const TALLEST = 2 * LARGEST;        // what is used at most: a pointer set at 200% and used at 100% is twice the number
export const PLACES = ['above', 'below'];
/** 32 px is taller than the arrow that macOS, Windows and the Linux desktops draw when nothing was changed. Until a
 *  height is set it is 32 CSS pixels at any zoom: nothing is known of the screen then */
export const USUAL = Object.freeze({ size: 32, place: 'above' });
export const CHANGED = 'pointerpreference'; // dispatched on the window when it changes

const within = (value, least, most) => Math.max(least, Math.min(value, most));
const number = value => value != null && value !== '' && Number.isFinite(Number(value)) ? Number(value) : null;
const rounded = value => Math.round(value * 100) / 100;

/** The ratio of device pixels to CSS pixels as it is now; 1 where nothing says */
export const ratio = () => globalThis.devicePixelRatio > 0 ? globalThis.devicePixelRatio : 1;

/** What is kept, as it may be used: whatever is missing, not a number or no sense gives way to what is usual.
 *  A height that was kept in CSS pixels ({ size }, as the first version did) is taken to have been set at the zoom
 *  of now, and becomes device pixels.
 *  @param text  what the browser keeps, or nothing
 *  @param by    the ratio of device pixels to CSS pixels now
 *  @returns { device, place }; device is null until a height is set */
export function read(text, by = 1) {
  let kept = {};
  try { kept = JSON.parse(text || '{}') ?? {}; } catch { kept = {}; }
  const device = number(kept.device), size = number(kept.size);
  return {
    device: device > 0 ? rounded(device) : size == null ? null : rounded(within(size, SMALLEST, LARGEST) * by),
    place: PLACES.includes(kept.place) ? kept.place : USUAL.place
  };
}

/** The height in CSS pixels, at a ratio, of what is kept in device pixels: never smaller than the slider's smallest
 *  nor taller than twice its largest.
 *  @param device  the height in device pixels, or null for the usual */
export const sized = (device, by = 1) => device == null ? USUAL.size : Math.round(within(device / by, SMALLEST, TALLEST));

// A browser that keeps nothing (a private window may refuse) has the usual, and what is chosen lasts as long as the page
const store = () => { try { return globalThis.localStorage ?? null; } catch { return null; } };
let now = null;

function kept() {
  if (now) return now;
  let text = null;
  try { text = store()?.getItem(KEY); } catch { text = null; }
  now = read(text, ratio());
  // what was kept in CSS pixels, or made no sense, is written as it is read from now on
  if (text != null && text !== JSON.stringify(now)) { try { store()?.setItem(KEY, JSON.stringify(now)); } catch { /* it holds for this page */ } }
  return now;
}

/** @returns { size, place, set }: the height in CSS pixels as the zoom is now, and whether a height was ever set */
export function pointer() {
  const { device, place } = kept();
  return { size: sized(device, ratio()), place, set: device != null };
}

/** Changes some of it, for this page at once and for every later one of this browser.
 *  @param change  { size } in CSS pixels as the zoom is now (null: the usual again), or { place }, or both
 *  @returns what holds now, as pointer() gives it */
export function keep(change) {
  const next = { ...kept() };
  if ('size' in change) next.device = number(change.size) == null ? null : rounded(within(Number(change.size), SMALLEST, LARGEST) * ratio());
  if (PLACES.includes(change.place)) next.place = change.place;
  now = next;
  try { store()?.setItem(KEY, JSON.stringify(now)); } catch { /* it holds for this page */ }
  globalThis.dispatchEvent?.(new Event(CHANGED));
  return pointer();
}

// The zoom was changed, or the window is on another screen now: the same pointer is another number of CSS pixels
function watch() {
  const query = globalThis.matchMedia?.(`(resolution: ${ratio()}dppx)`);
  query?.addEventListener?.('change', () => { globalThis.dispatchEvent?.(new Event(CHANGED)); watch(); }, { once: true });
}
watch();

// Another window of this browser changed it
globalThis.addEventListener?.('storage', event => {
  if (event.key !== KEY && event.key !== null) return;
  now = null;
  globalThis.dispatchEvent?.(new Event(CHANGED));
});
