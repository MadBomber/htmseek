// The views that plugins add to a place of the page: the manifest has them, by
// slot. A script exports mount(element, context), and unmount(element) if it
// leaves something behind. What it is given:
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

/** Has a view draw itself in the element. A view that breaks says so in its own place.
 *  @returns the function that takes it away */
export async function add(view, element, item) {
  try {
    const module = await import(view.script);
    await module.mount(element, context(item));
    return () => module.unmount?.(element);
  } catch (error) {
    if (error.name === 'AbortError') return () => {};
    console.error(error);
    element.replaceChildren(h('div.empty', { role: 'alert' }, h('p', `${view.title} did not open: ${error.message}`)));
    return () => {};
  }
}
