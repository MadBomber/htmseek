// Where a search begins: what one could look for. It is there while nothing narrows
import { manifest } from '../api.js';
import { h } from '../ui.js';

// Those that are questions are for the crew
const EXAMPLES = (manifest.wording?.examples ?? []).filter(text => !text.endsWith('?'));

let element, state;

/** What one could try, each a search; nothing when the plugins gave none */
export const examples = search => EXAMPLES.length > 0 && h('p.examples', 'Try ', EXAMPLES.map(text => h('button.sug', { type: 'button', onclick: () => search(text) }, text)));

export function mount(place, given) {
  element = place;
  state = given.state;
}

export function update({ query }) {
  element.replaceChildren(...[query.isEmpty && examples(text => state.go({ query: query.search(text) }))].filter(Boolean));
}
