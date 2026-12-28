// ⌘K: find a document, a name or a term by what it is called, and open it. The server looks; the
// Search view asks for what the texts say.
import { get } from '../api.js';
import { select } from '../bus.js';
import { h, mark, KINDS } from '../ui.js';
import { panelAddress, panels } from '../search/panels.js';

const SOON = 150; // milliseconds without a key

/** The ways to search for what was typed, which are always there */
export const searches = (typed, ways = panels()) => typed ? [{ href: `#/search/results?${new URLSearchParams({ q: typed })}`, name: `Search for “${typed}”` }, ...ways.map(view => ({ href: panelAddress(view.id, typed), name: `${view.title}: “${typed}”` }))] : [];

/** Asks for what was typed last, a moment after the last key. An answer that was overtaken is dropped.
 *  @param show(found, error)   @param ask(text, signal)  gives a list */
export function finder(show, ask, soon = SOON) {
  let timer, running;
  const stop = () => { clearTimeout(timer); running?.abort(); };
  return {
    stop,
    typed(text) {
      stop();
      if (!text) { show([]); return; }
      const mine = running = new AbortController();
      timer = setTimeout(() => ask(text, mine.signal).then(found => { if (!mine.signal.aborted) show(found); }, error => { if (!mine.signal.aborted) show([], error); }), soon);
    }
  };
}

const find = (q, signal) => get(`/api/find?${new URLSearchParams({ q })}`, { signal }).then(({ found }) => found);

let dialog;
export function openPalette() {
  if (dialog) return;
  const input = h('input', { type: 'text', placeholder: 'A document, a name or a term', 'aria-label': 'Find', role: 'combobox', 'aria-expanded': 'true', 'aria-controls': 'palette-list', autocomplete: 'off', spellcheck: false, maxLength: 100 });
  const list = h('ul', { id: 'palette-list', role: 'listbox', 'aria-label': 'Found' }), said = h('p.empty', { role: 'status', hidden: true });
  let things = [], found = [], at = 0;
  const open = item => {
    dialog.close();
    if (item.href) location.hash = item.href; else select(item.kind, item.id);
  };
  const paint = () => {
    list.replaceChildren(...found.map((item, i) => h('li', { id: `palette-${i}`, role: 'option', 'aria-selected': String(i === at), onclick: () => open(item), onmousemove: () => { if (at !== i) { at = i; paint(); } } },
      mark(item.kind ?? 'robot'), h('span', item.name), h('small', item.kind ? item.note || KINDS[item.kind].one : 'Search'))));
    input.setAttribute('aria-activedescendant', found.length ? `palette-${at}` : '');
    list.children[at]?.scrollIntoView({ block: 'nearest' });
  };
  // What was found stays until the next is here, but the searches are always for what is typed
  const fill = () => { found = [...things, ...searches(input.value.trim())]; at = Math.min(at, Math.max(0, found.length - 1)); paint(); };
  const asking = finder((next, error) => { things = next; at = 0; said.textContent = error?.message ?? ''; said.hidden = !error; fill(); }, find);

  dialog = h('dialog.palette', { onclose: () => { asking.stop(); dialog.remove(); dialog = null; }, onclick: event => { if (event.target === dialog) dialog.close(); } }, input, said, list);
  document.body.append(dialog);
  dialog.showModal();
  input.addEventListener('input', () => { fill(); asking.typed(input.value.trim()); });
  input.addEventListener('keydown', event => {
    if (event.key === 'ArrowDown') { at = Math.min(at + 1, found.length - 1); paint(); event.preventDefault(); }
    if (event.key === 'ArrowUp') { at = Math.max(at - 1, 0); paint(); event.preventDefault(); }
    if (event.key === 'Enter' && found[at]) { event.preventDefault(); open(found[at]); }
  });
}
