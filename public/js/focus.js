// The keyboard stays where it was when a part of the page is drawn anew. What had the focus is gone then, and the
// browser would begin at the top of the page again.
const CONTROLS = 'a[href], button, input, select, summary';

/** Whether nothing has the focus */
export const unfocused = () => !document.activeElement || document.activeElement === document.body;

const keyOf = control => control.dataset.filter ?? control.getAttribute('aria-label') ?? control.textContent.trim();
/** Whether it is in a section that is closed, where nothing can have the focus. The line that opens the section can */
const folded = control => control.tagName !== 'SUMMARY' && Boolean(control.closest?.('details:not([open])'));
const controlsOf = part => [...part.querySelectorAll(CONTROLS)].filter(control => !control.disabled && !folded(control));

/** Runs draw(). When that took the control with the focus away, the same one of its part gets it again; if there is none
 *  any more, the one that is in its place, or else otherwise.
 *  @param parts      the elements that draw() fills, each for itself
 *  @param otherwise  an element, or nothing
 *  @returns what draw() returns */
export function keepingFocus(parts, draw, otherwise = null) {
  const active = document.activeElement, part = active && parts.find(one => one.contains?.(active));
  if (!part) return draw();
  const key = keyOf(active), at = controlsOf(part).indexOf(active), made = draw();
  if (!unfocused()) return made;
  const now = controlsOf(part);
  const next = now.find(control => control.tagName === active.tagName && keyOf(control) === key) ?? now[Math.min(Math.max(at, 0), now.length - 1)] ?? otherwise;
  next?.focus({ preventScroll: true });
  return made;
}
