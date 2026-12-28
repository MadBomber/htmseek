// The column: how the documents spread, and what one can narrow by. The number at a value is
// how many there are after choosing it. Step 4.2 draws it; these are plain lists.
import { capital, count, h, loading } from '../ui.js';
import { called } from './trail.js';

const YEARS = 8; // shown at once, the latest

let element, state, open; // open: the groups of which all values are shown, until the search changes

export function mount(place, given) {
  element = place;
  state = given.state;
  open = new Map();
}

export function update({ query, answer }) {
  if (!answer) {
    // The lines stay, without their counts, and show what is chosen now; at first there is nothing else
    for (const line of element.querySelectorAll('[data-filter]')) line.setAttribute('aria-pressed', String(query.has(line.dataset.filter)));
    if (!element.children.length) element.append(...(query.filters.length ? [group('Chosen', query.filters.map(filter => ({ text: called(filter), filter, on: true })))] : []));
    return;
  }
  open.clear();
  const { years, facets, terms, names } = answer.counts;
  element.replaceChildren(...[
    yearly(query, years),
    ...facets.map(listed), ...terms.map(listed), ...names.map(listed)
  ].filter(Boolean));
}

const button = ({ text, count: number, filter, on }, choose = () => state.narrow(filter)) =>
  h('button.value', { type: 'button', 'data-filter': filter, 'aria-pressed': String(Boolean(on)), onclick: choose }, h('span', text), number != null && h('span.num', count(number)));

function group(label, values, ...more) {
  return h('section', h('h3', capital(label)), h('ul', values.map(value => h('li', button(value)))), more);
}

/** A facet, a vocabulary or a type of name, and a button for all of its values */
function listed({ label, under, of, more, values }) {
  const above = under && ` in ${called(`term..${under}`)}`;
  const made = group(above ? `${label}${above}` : label, values);
  if (more) made.append(h('button.btn.bare.more', { type: 'button', onclick: event => all(made, of, event.currentTarget) }, 'More'));
  return made;
}

async function all(made, of, asked) {
  const list = made.querySelector('ul');
  asked.remove();
  try {
    const { values, more } = await loading(list, state.ask(`/api/values?${new URLSearchParams({ of })}`));
    list.replaceChildren(...values.map(value => h('li', button(value))), ...(more ? [h('li.quiet', `The first ${count(values.length)}`)] : []));
    list.querySelector('button')?.focus({ preventScroll: true });
  } catch (error) { if (error.name !== 'AbortError') console.error(error); }
}

function yearly(query, { now }) {
  if (!now.length) return null;
  const chosen = ([year]) => query.years?.[0] === year && query.years?.[1] === year;
  const choose = pair => () => state.go({ query: chosen(pair) ? query.inYears(null, null) : query.inYears(pair[0], pair[0]) });
  const bound = (label, value) => h('input.field', { type: 'number', min: 1, max: 9999, value: value ?? '', 'aria-label': label, placeholder: label });
  const from = bound('From', query.years?.[0]), to = bound('To', query.years?.[1]);
  const span = h('form.span', { onsubmit: event => {
    event.preventDefault();
    const [first, last] = [from, to].map(field => field.value ? Number(field.value) : null);
    state.go({ query: query.inYears(...(first && last && first > last ? [last, first] : [first, last])) });
  } }, from, to, h('button.btn', { type: 'submit' }, 'Set'));
  return h('section', h('h3', 'Years'), h('ul', now.slice(-YEARS).reverse().map(pair => h('li', button({ text: `${pair[0]}`, count: pair[1], on: chosen(pair) }, choose(pair))))), span);
}
