// The views that plugins add to a place of the page: the manifest has them, by
// slot. A script exports mount(element, context), and unmount(element) if it
// leaves something behind. Each mount has an element of its own. unmount may
// come before mount is ready, and then once more after it. What mount is given:
//
//   collection   of the page: slug, name, domain, public, path
//   api(path)    GET JSON of the collection: api('/api/x/shelf/items')
//   item         what it is about, which each slot says for itself
//   open(kind, id)      opens a thing in the drawer
//   light(ids, label)   lights up articles in every view
//   theme()      the colour scheme now: "dark" or "light"
import { get, manifest } from '../api.js';
import { focus, select } from '../bus.js';
import { h } from '../ui.js';

export const viewsOf = slot => manifest.views?.[slot] ?? [];

export const context = item => ({
  collection: manifest.collection, api: get, item, open: select, light: focus,
  theme: () => document.documentElement.dataset.theme
});

/** Has a view draw itself in the element, in the place of what is there. A view that breaks says so there.
 *  @returns { ready: settles when it is drawn, leave: takes it away, at any time, and nothing that came after it } */
export function add(view, element, item) {
  const own = h('div');
  let module = null, gone = false;
  element.replaceChildren(own);
  const leave = () => {
    gone = true;
    own.remove();
    module?.unmount?.(own);
  };
  const draw = async () => {
    try {
      const script = await import(view.script);
      if (gone) return;
      module = script;
      await module.mount(own, context(item));
      if (gone) module.unmount?.(own); // what it began after it was left
    } catch (error) {
      if (gone || error.name === 'AbortError') return;
      console.error(error);
      own.replaceChildren(h('div.empty', { role: 'alert' }, h('p', `${view.title} did not open: ${error.message}`)));
    }
  };
  return { ready: draw(), leave };
}
