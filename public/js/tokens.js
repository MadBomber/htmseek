// The colours of the page's theme, for what cannot say var(--name) itself: a
// canvas, WebGL, a chart. Style sheets and the page's elements write var(--name)
// and need nothing from here.
//
//   token('c1')          "#338ced"
//   faded('ink', 0.4)    "#e9eef666"
//
// The names are those of Htmseek::Theme::TOKENS and c1 to c8. After the theme
// changed, theme.js dispatches "themechange" on window: whoever painted with a
// token paints again then.
export const THEME_CHANGE = 'themechange';

const kept = new Map();

/** The value of --name on the root element; "" without a page or such a name. */
export function token(name) {
  if (kept.has(name)) return kept.get(name);
  const root = globalThis.document?.documentElement;
  const value = root ? getComputedStyle(root).getPropertyValue(`--${name}`).trim() : '';
  if (value) kept.set(name, value);
  return value;
}

/** A token that lets through what is behind it: alpha 0 to 1. */
export const faded = (name, alpha) => translucent(token(name), alpha);

/** "#rrggbb" with an alpha, 0 to 1. */
export const translucent = (hex, alpha) => `${hex}${Math.round(alpha * 255).toString(16).padStart(2, '0')}`;

export const forget = () => kept.clear();

// Registered when this module loads, so before anybody who imports it listens
globalThis.addEventListener?.(THEME_CHANGE, forget);
