// What there is to draw: the documents, what they share and what one of them leads to, from
// GET api/drawing, as points and lines. A point is known by its position: the documents come first.

// shape: 0 ball, 1 box, 2 diamond, 3 ring (picture.js makes them). size, grow: radius of a point and how
// much its lines add. charge: how hard it pushes others away.
export const LOOKS = {
  document: { shape: 0, size: 7, grow: 0.6, charge: 300 },
  name: { shape: 2, size: 5, grow: 1, charge: 140 },
  term: { shape: 1, size: 4.5, grow: 1, charge: 140 },
  facet: { shape: 3, size: 6, grow: 0.9, charge: 180 },
  asked: { shape: 0, size: 10, grow: 0.5, charge: 60 } // the search itself: a ball with a question mark on it (labels.js)
};
export const DIM = 0.2; // how much is left of what steps back
// The lines, by the kind of what is shared; link: from one document to another. pull: strength of the
// spring; rest: its length; wide: how much thicker than the others. A link is of the ink of the theme,
// which is seen on its field whatever the theme, and has an arrow (scene.js) and its kind written on it (labels.js)
export const LAYERS = {
  name: { token: 'entity', alpha: 0.5, pull: 0.35, rest: 70 },
  term: { token: 'tag', alpha: 0.45, pull: 0.3, rest: 80 },
  facet: { token: 'proposition', alpha: 0.35, pull: 0.2, rest: 100 },
  link: { token: 'ink', alpha: 0.6, pull: 0.25, rest: 110, wide: 1.6 },
  asked: { token: 'ink', alpha: 0.2, pull: 0.1, rest: 45 } // faint, slack and short: the search is among its documents, and what they share arranges them
};
export const LAYER_NAMES = Object.keys(LAYERS);

/** Links by the documents they join: [{ from, to, kinds }], from and to being positions. One that is given twice
 *  counts once, with every kind it was given; one to a document that is not there, or to itself, is left out. */
export function arrows(links, at) {
  const made = new Map();
  for (const { from, to, kind } of links) {
    const ends = [at.get(from), at.get(to)];
    if (ends.includes(undefined) || ends[0] === ends[1]) continue;
    const one = made.get(ends.join(' ')) ?? { from: ends[0], to: ends[1], kinds: [] };
    if (kind && !one.kinds.includes(kind)) one.kinds.push(kind);
    made.set(ends.join(' '), one);
  }
  return [...made.values()];
}

/** @param drawing what api/drawing sent: documents: [{ id, title, date }], shared: [{ kind, token, text, filter, documents: [id] }],
 *  links: [{ from, to, kind }] by the ids of documents. asked: of pointOf() in asked.js, or nothing: the last point, joined to each document.
 *  A line to a document that is not there is left out, and one that is given twice counts once. */
export function buildModel({ documents, shared, links = [], asked = null }) {
  const N = documents.length + shared.length + (asked ? 1 : 0), first = documents.length;
  const at = new Map(documents.map((one, i) => [one.id, i]));
  const model = {
    N, documents: first, asked: asked ? N - 1 : -1, tip: asked?.tip ?? null,
    kindOf: [...documents.map(() => 'document'), ...shared.map(one => one.kind), ...asked ? ['asked'] : []],
    tokens: [...documents.map(() => 'document'), ...shared.map(one => one.token), ...asked ? ['ink'] : []],
    labels: [...documents.map(one => one.title), ...shared.map(one => one.text), ...asked ? [asked.label] : []],
    ids: documents.map(one => one.id), filters: [...documents.map(() => null), ...shared.map(one => one.filter), ...asked ? [null] : []],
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
  if (asked) for (let i = 0; i < first; i++) {
    ends.asked.push(i, model.asked);
    model.near[i].push(model.asked);
    model.near[model.asked].push(i);
  }
  model.arrows = arrows(links, at);
  for (const { from, to } of model.arrows) {
    ends.link.push(from, to);
    if (!model.near[from].includes(to)) model.near[from].push(to); // there and back are two arrows between one pair
    if (!model.near[to].includes(from)) model.near[to].push(from);
  }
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

/** What a point is known by in any picture of the search, whatever its position in this one */
export const keysOf = ({ ids, filters, asked }) => filters.map((filter, i) => i === asked ? 'asked' : filter ?? `document ${ids[i]}`);

/** How bright each point is: all of them, or one and what it is joined to */
export function brightness({ N, near }, hovered = -1) {
  const levels = new Float32Array(N).fill(hovered < 0 ? 1 : DIM);
  if (hovered >= 0) for (const i of [hovered, ...near[hovered]]) levels[i] = 1;
  return levels;
}

