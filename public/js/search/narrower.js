// The way to the column on a narrow screen, where there is no room for it beside the documents: one button of the
// page, so it stands at the same place in every tab. The column then takes the place of the tab, and gives it back.
// Whether the screen is narrow only css/search.css knows: on a wide one the button is not there, and nothing of this is seen.
import { h } from '../ui.js';

/** What the button says: how many filters and years narrow the search. The words are in the field above it */
export const label = query => {
  const chosen = query.filters.length + (query.years ? 1 : 0);
  return chosen ? `Narrow (${chosen})` : 'Narrow';
};

/** @param page    the element that says with the class "narrowing" that the column is open
 *  @param side    the column with what plugins add to it
 *  @param scrolled()  what the page is scrolled in
 *  @returns { button, update(query), close() } */
export function narrower({ page, side, scrolled }) {
  const button = h('button.btn.narrower', { type: 'button', onclick: () => open ? close() : show() });
  let open = false, from = 0, says = label({ filters: [], years: null });
  side.tabIndex = -1;
  // In a field Escape is the field's own
  page.addEventListener('keydown', event => { if (event.key === 'Escape' && open && event.target.tagName !== 'INPUT') { event.stopPropagation(); close(); } });
  const draw = () => {
    page.classList.toggle('narrowing', open);
    button.textContent = open ? 'Close' : says;
    button.setAttribute('aria-expanded', String(open));
  };
  draw();

  function show() {
    from = scrolled().scrollTop;
    open = true;
    draw();
    side.focus({ preventScroll: true }); // the next key is for its first line
  }

  /** The reader is where he was, and the keyboard at the button, unless he has taken it elsewhere */
  function close() {
    if (!open) return;
    const within = side.contains(document.activeElement);
    open = false;
    draw();
    if (within) button.focus({ preventScroll: true });
    scrolled().scrollTop = from;
  }

  return { button, close, update(query) { says = label(query); draw(); } };
}
