// What 3d-force-graph is given of a model (model.js): its nodes and links, and the colours of
// the theme for them. Nothing here needs the library or a page.
import { DIM, LAYERS, LAYER_NAMES, LOOKS } from './model.js';
import { token, translucent } from '../tokens.js';

/** A node for each point, known by its position in the model. radius: in the units of the layout;
 *  val: what the library takes the size from, the volume of a ball of that radius */
export function nodesOf(model) {
  return Array.from({ length: model.N }, (_, id) => {
    const kind = model.kindOf[id], radius = model.radius[id];
    return { id, kind, token: model.tokens[id], shape: LOOKS[kind].shape, radius, val: radius ** 3, charge: -LOOKS[kind].charge * CHARGE };
  });
}

/** A link for each line, layer by layer. A link from one document to another has an arrow; the others have none.
 *  distance, strength: of its spring; width: of the line */
export function linksOf(model) {
  return LAYER_NAMES.flatMap(layer => {
    const { ends } = model.layers[layer], { rest, pull, wide = 1 } = LAYERS[layer];
    return Array.from({ length: ends.length / 2 }, (_, k) => (
      { source: ends[k * 2], target: ends[k * 2 + 1], layer, distance: rest, strength: pull, width: WIDTH * wide, arrow: layer === 'link' ? ARROW : 0 }));
  });
}
const WIDTH = 1, ARROW = 7;
const CHARGE = 0.25; // of what LOOKS says: that was for a layout on a plane, and in space there is more room to get away

/** A force of the layout: every point is drawn a little to the middle. Points push each other away, and without this
 *  those that no line joins would go as far apart as the push reaches */
export function inward(pull = INWARD) {
  let nodes = [];
  const force = alpha => { for (const node of nodes) for (const [speed, place] of AXES) node[speed] -= node[place] * pull * alpha; };
  return Object.assign(force, { initialize: given => { nodes = given; } });
}
const INWARD = 0.04, AXES = [['vx', 'x'], ['vy', 'y'], ['vz', 'z']];

/** The end of a link as a position: the layout puts the node where the number was */
export const end = of => of.id ?? of;

/** The colours of the theme as it is: field, ink, one for each token of a point and for each layer of lines. read: token() */
export function palette(model, read = token) {
  return {
    field: read('field'), ink: read('ink'),
    points: Object.fromEntries([...new Set(model.tokens)].map(name => [name, read(name)])),
    lines: Object.fromEntries(LAYER_NAMES.map(name => [name, read(LAYERS[name].token)]))
  };
}

/** How bright a line is: as the darker of its ends. levels: of brightness() */
export const lineLevel = (link, levels) => Math.min(levels[end(link.source)], levels[end(link.target)]);

/** The colour of a line with what it lets through: "#rrggbbaa" */
export const lineColour = (colours, link, levels) => translucent(colours.lines[link.layer], LAYERS[link.layer].alpha * lineLevel(link, levels));

/** The head of an arrow has the ink of the theme, and steps back with its line. The library draws a head three times as
 *  dense as it is told, so one that steps back is told a third */
export const arrowColour = (colours, link, levels) => { const level = lineLevel(link, levels); return translucent(colours.ink, level < 1 ? DIM / 3 : 1); };
