// What there is to draw: the documents and what they share, from GET api/drawing, as
// points and lines. A point is known by its position: the documents come first.
import { token } from '../tokens.js';

// shape: 0 circle, 1 square, 2 diamond, 3 ring. size, grow: radius of a point and how
// much its lines add. charge: how hard it pushes others away. home: pull to the middle.
export const LOOKS = {
  document: { shape: 0, size: 7, grow: 0.6, charge: 300, home: 0.03 },
  name: { shape: 2, size: 5, grow: 1, charge: 140, home: 0.03 },
  term: { shape: 1, size: 4.5, grow: 1, charge: 140, home: 0.03 },
  facet: { shape: 3, size: 6, grow: 0.9, charge: 180, home: 0.03 }
};
// The lines, by the kind of what is shared. pull: strength of the spring; rest: its length
export const LAYERS = {
  name: { token: 'entity', alpha: 0.5, pull: 0.35, rest: 70 },
  term: { token: 'tag', alpha: 0.45, pull: 0.3, rest: 80 },
  facet: { token: 'proposition', alpha: 0.35, pull: 0.2, rest: 100 }
};
export const LAYER_NAMES = Object.keys(LAYERS);

/** @param drawing what api/drawing sent: documents: [{ id, title, date }], shared: [{ kind, token, text, filter, documents: [id] }]
 *  A link to a document that is not there is left out, and one that is given twice counts once. */
export function buildModel({ documents, shared }) {
  const N = documents.length + shared.length, first = documents.length;
  const at = new Map(documents.map((one, i) => [one.id, i]));
  const model = {
    N, documents: first,
    kindOf: [...documents.map(() => 'document'), ...shared.map(one => one.kind)],
    tokens: [...documents.map(() => 'document'), ...shared.map(one => one.token)],
    labels: [...documents.map(one => one.title), ...shared.map(one => one.text)],
    ids: documents.map(one => one.id), filters: [...documents.map(() => null), ...shared.map(one => one.filter)],
    links: new Uint32Array(N), near: Array.from({ length: N }, () => [])
  };
  const ends = Object.fromEntries(LAYER_NAMES.map(name => [name, []]));
  shared.forEach((one, k) => {
    for (const id of new Set(one.documents)) {
      const from = at.get(id), to = first + k;
      if (from === undefined) continue;
      ends[one.kind].push(from, to);
      model.near[from].push(to);
      model.near[to].push(from);
    }
  });
  model.layers = Object.fromEntries(LAYER_NAMES.map(name => [name, { ends: Uint32Array.from(ends[name]), degree: degrees(ends[name], N) }]));
  model.near.forEach((near, i) => { model.links[i] = near.length; });
  model.radius = Float32Array.from(model.kindOf, (kind, i) => LOOKS[kind].size + LOOKS[kind].grow * Math.sqrt(model.links[i]));
  return model;
}

function degrees(ends, N) {
  const degree = new Uint32Array(N);
  for (const end of ends) degree[end]++;
  return degree;
}

/** What the layout needs of a model. wide: how much wider than high the place for it is */
export function forLayout(model, wide = 1) {
  const look = key => Float32Array.from(model.kindOf, kind => LOOKS[kind][key]);
  return {
    N: model.N, charge: look('charge'), home: look('home'), first: model.documents, wide,
    layers: LAYER_NAMES.map(name => ({ ...model.layers[name], pull: LAYERS[name].pull, rest: LAYERS[name].rest, count: model.layers[name].ends.length / 2 }))
  };
}

/** How bright each point is: all of them, or one and what it is joined to */
export function brightness({ N, near }, hovered = -1) {
  const levels = new Float32Array(N).fill(hovered < 0 ? 1 : 0.2);
  if (hovered >= 0) for (const i of [hovered, ...near[hovered]]) levels[i] = 1;
  return levels;
}

/** The point under the pointer, or -1. view: { scale, x, y }; places: x, y of each point */
export function pointAt({ N, radius }, places, view, magnify, px, py, reach = 6) {
  let best = -1, nearest = Infinity;
  for (let i = 0; i < N; i++) {
    const d = Math.hypot(places[i * 2] * view.scale + view.x - px, places[i * 2 + 1] * view.scale + view.y - py);
    if (d <= radius[i] * magnify + reach && d < nearest) { best = i; nearest = d; }
  }
  return best;
}

export const rgb = hex => [1, 3, 5].map(at => parseInt(hex.slice(at, at + 2), 16) / 255);
/** The colour of each point in the theme of the page: r, g, b */
export const tints = ({ tokens }, read = token) => Float32Array.from(tokens.flatMap(name => rgb(read(name))));
