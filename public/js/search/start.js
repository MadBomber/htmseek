// Where a search begins: what one could look for. It is there while nothing narrows
import { manifest } from '../api.js';
import { h } from '../ui.js';

// Those that are questions are for the crew
const EXAMPLES = (manifest.wording?.examples ?? []).filter(text => !text.endsWith('?'));

let element, state;

export function mount(place, given) {
  element = place;
  state = given.state;
}

export function update({ query }) {
  const wanted = query.isEmpty && EXAMPLES.length > 0;
  element.replaceChildren(...(wanted ? [h('p.examples', 'Try ', EXAMPLES.map(text => h('button.sug', { type: 'button', onclick: () => state.go({ query: query.search(text) }) }, text)))] : []));
}
