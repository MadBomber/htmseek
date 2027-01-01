// The views that plugins add to a place of the page: the manifest has them, by
// slot. A script exports mount(element, context), and unmount(element) if it
// leaves something behind. Each mount has an element of its own. unmount may
// come before mount is ready, and then once more after it. A script may export
// update(element, context), which is called when the search is another one;
// without it the view is taken away and mounted again. What they are given:
//
//   collection   of the page: slug, name, domain, public, path
//   api(path)    GET JSON of the collection: api('/api/x/shelf/items')
//   item         what it is about, which each slot says for itself
//   open(kind, id)      opens a thing in the drawer
//   query        what is searched now, see js/query.js; empty outside of the search
//   answer       of api/results, or null while it is on its way, and after it failed
//   failed       why the search failed, in words; null while it did not. Nothing more comes then, until the next update
//   ask(path)    GET of an endpoint that takes the query: ask('/api/x/authors/people')
//   narrow(filter)            adds a filter, or takes it away: one step
//   filter(kind, key, value)  makes one: filter('facet', 'authors', 'Ann Lee')
//   theme()      the colour scheme now: "dark" or "light"
import { get, manifest } from '../api.js';
import { select } from '../bus.js';
import { ask, filter, narrow, now } from '../state.js';
import { h } from '../ui.js';

export const viewsOf = slot => manifest.views?.[slot] ?? [];

/** @param given { query, answer } of the search page */
export const context = (item, { query = now().query, answer = null, failed = null } = {}) => ({
  collection: manifest.collection, api: get, item, open: select, query, answer, failed, ask, narrow, filter,
  theme: () => document.documentElement.dataset.theme
});

/** Has a view draw itself in the element, in the place of what is there. A view that breaks says so there.
 *  @returns { ready: settles when it is drawn, leave: takes it away, at any time, and nothing that came after it,
 *             update(item, given): the search is another one } */
export function add(view, element, item, given) {
  let shown = put(view, element, item, given);
  return {
    get ready() { return shown.ready; },
    leave: () => shown.leave(),
    update(next, now) {
      if (shown.update(next, now)) return;
      shown.leave();
      shown = put(view, element, next, now);
    }
  };
}

function put(view, element, item, given) {
  const own = h('div');
  let module = null, gone = false, told = [item, given];
  element.replaceChildren(own);
  const leave = () => {
    gone = true;
    own.remove();
    module?.unmount?.(own);
  };
  const broke = error => {
    if (gone || error.name === 'AbortError') return;
    console.error(error);
    own.replaceChildren(h('div.empty', { role: 'alert' }, h('p', `${view.title} did not open: ${error.message}`)));
  };
  const draw = async () => {
    try {
      const script = await import(view.script);
      if (gone) return;
      module = script;
      const first = told;
      await module.mount(own, context(...first));
      if (gone) module.unmount?.(own); // what it began after it was left
      else if (told !== first) await module.update?.(own, context(...told)); // what came meanwhile
    } catch (error) { broke(error); }
  };
  const ready = draw();
  // @returns whether the script can be told
  const update = (...next) => {
    told = next;
    if (module && !module.update) return false;
    if (module) ready.then(() => gone || told !== next ? null : module.update(own, context(...next))).catch(broke);
    return true;
  };
  return { ready, leave, update };
}
