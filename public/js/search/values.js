// The values one can narrow by, each with a bar: the facets, the terms and the names, in the
// column of a search and on the start page. The number at a value is how many documents there are
// after choosing it.
import { capital, count, h, loading, ENTITY_TYPES } from '../ui.js';
import { parts } from '../query.js';
import { called } from './trail.js';

/** The colour of a kind of filter, which is that of the thing it is about */
export function colourOf(of, types = ENTITY_TYPES) {
  const { kind, key } = parts(of);
  return kind === 'name' ? types[key] ?? 'var(--entity)' : kind === 'term' ? 'var(--tag)' : 'var(--document)';
}

/** One value. choose(filter) is told when it is taken.
 *  @param most  the documents that a full bar stands for */
export function row({ text, count: number, filter, on }, { choose, most = 1, of = filter }) {
  return h('button.value', { type: 'button', 'data-filter': filter, 'aria-pressed': String(Boolean(on)), onclick: () => choose(filter), style: { '--of': colourOf(of), '--share': `${number ? Math.max(1.5, number / most * 100) : 0}%` } },
    h('span', text), number != null && h('span.num', count(number)));
}

const highest = values => Math.max(1, ...values.map(value => value.count ?? 0));

/** A facet, a vocabulary or a type of name with its first values, and a way to all of them.
 *  @param how { choose(filter), ask(path) }
 *  @param section({ key, title, chosen }, content)  makes the element around it */
export function group({ label, under, of, more, values }, how, section = plain) {
  const title = under ? `${label} in ${called(`term..${under}`)}` : label;
  const list = h('ul', rows(values, of, how));
  return section({ key: of, title: capital(title), chosen: values.filter(value => value.on).length }, [list,
    more && h('button.btn.bare.more', { type: 'button', 'aria-label': `More of ${title}`, onclick: event => all(list, of, title, how, event.currentTarget) }, 'More')]);
}

const plain = ({ key, title }, content) => h('section', { 'data-of': key }, h('h3', title), content);

const rows = (values, of, how, most = highest(values)) => values.map(value => h('li', row(value, { choose: how.choose, most, of })));

/** Puts all values in the place of the first ones, with a field to look for one */
async function all(list, of, title, how, button) {
  const field = h('input.field.find', { type: 'search', placeholder: 'Find one', 'aria-label': `Find one of ${title}`, autocomplete: 'off' });
  let asked = 0;
  const show = async like => {
    const mine = ++asked;
    const { values, more } = await how.ask(`/api/values?${new URLSearchParams({ of, ...(like ? { like } : {}) })}`);
    if (mine !== asked) return;
    list.replaceChildren(...rows(values, of, how), ...(values.length ? [] : [h('li.quiet', 'None is called that')]), ...(more ? [h('li.quiet', `The first ${count(values.length)}`)] : []));
  };
  const quietly = error => { if (error.name !== 'AbortError') console.error(error); };
  let soon;
  field.addEventListener('input', () => { clearTimeout(soon); soon = setTimeout(() => show(field.value.trim()).catch(quietly), 200); });
  try {
    button.disabled = true;
    await loading(list, show(''));
    button.replaceWith();
    list.before(field);
    field.focus({ preventScroll: true });
  } catch (error) { quietly(error); }
}
