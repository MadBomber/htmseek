// Tooltips that a large pointer does not cover. There are two kinds, and this file is where a script gets either:
//
//   tipped(h('button.btn.icon', { 'aria-label': 'Close the details' }, '×'), 'Close (Esc)')
//       the tooltip of an element: above it, for the mouse and for the keyboard (tips/anchored.js). Never a
//       title attribute: the browser puts that under the pointer's hot spot, where a large pointer covers it.
//       test/htmseek/no_title_test.rb fails for a new one.
//   follow({ title: 'A point', act: 'Click to read it' }) … unfollow()
//       the tooltip beside the pointer, for what is no element: a point of a canvas, a mark of a chart
//       (tips/following.js). It cannot be reached, so the same has to be said elsewhere too.
//
// The views of the server say the same with their helper tipped (app/helpers/tips_helper.rb). How tall the pointer
// is, the reader says on the page Preferences (tips/pointer.js).
import { describing, give, start } from './tips/anchored.js';
import { words } from './tips/card.js';
import { said } from './tips/said.js';

export { follow, unfollow } from './tips/following.js';
export { hideAnchored, showAnchored } from './tips/anchored.js';

/** Gives an element its tooltip, and makes it a stop of the Tab key when it is none, so that the keyboard can ask too.
 *  @param what   a text; { kind, title, lines, act }; or a function that gives nodes. Nothing: no tooltip
 *  @param more   { wide: for a card of sentences; click: it comes when the element is pressed as well; reach: false
 *                for what says the same somewhere the keyboard does come to, or stands in what it comes to;
 *                standing: for a control whose tooltip says what it will do: the same words stand in the page, hidden,
 *                and describe the control all the time, not only while the tooltip shows (tips/said.js) }
 *  @returns element */
export function tipped(element, what, { wide = false, click = false, reach = true, standing = false } = {}) {
  if (what == null || what === false || what === '') return element;
  element.setAttribute('data-tip', typeof what === 'string' ? what : what.title ?? '');
  const id = standing ? said(words(what)) : null;
  if (id) element.setAttribute('aria-describedby', describing(element.getAttribute?.('aria-describedby'), id, true));
  if (typeof what !== 'string' || wide || click || id) give(element, { what, wide, click, standing: Boolean(id) });
  if (reach && !(element.tabIndex >= 0)) element.setAttribute('tabindex', '0'); // a link, a button and a field are stops already
  return element;
}

start();
