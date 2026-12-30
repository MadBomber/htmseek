// The card beside a citation or a mark, shown while the pointer or the keyboard is on it: the sentences of a
// source, or what is wrong with a statement. It is the page's one anchored tooltip (../tips.js), wide: above the
// citation, so that a large pointer does not cover it, and it stays while the pointer is moved onto it to scroll it.
import { h } from '../ui.js';
import { hideAnchored, tipped } from '../tips.js';

export function popover() {
  return {
    /** Shows content() for el; content gives an array of nodes. With click also when it is clicked or tapped. */
    attach: (el, content, { click = false } = {}) => tipped(el, () => h('div.source-card', content()), { wide: true, click }),
    hide: hideAnchored
  };
}
