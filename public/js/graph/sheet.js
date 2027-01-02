// The picture on a sheet of paper: drawn once more, as it is seen now, in other colours and finer than a screen. A dark
// field is a waste of ink, and no style sheet reaches the colours of a canvas.
import { framed, onScreen, view } from './camera.js';
import { byRank, inMiddle, MARK, open, written } from './labels.js';
import { LAYERS } from './model.js';
import { palette } from './scene.js';
import { shorten } from '../elements.js';

export const SHEET = { width: 1000, height: 500, fine: 3 }; // px of the page, and dots in each
const LETTERS = { name: 32, kind: 24 }, LINES = 0.75; // letters of a name; how much of a line covers the paper
const ROOM = 9; // px from the middle of a ball to its rim that a number needs

/** The body of each thing of the scene in the colours of the paper, and a function that puts the old ones back */
export function recoloured(scene, colours, three) {
  const made = new Map(), before = [];
  const body = (key, color, opacity) => {
    if (!made.has(key)) made.set(key, new three.MeshLambertMaterial({ color, opacity, transparent: opacity < 1 }));
    return made.get(key);
  };
  scene.traverse(one => {
    if (!one.material || one.material.length) return;
    const now = one.material, point = one.__graphObjType === 'node' && one.material.token, layer = one.__graphObjType === 'link' && one.__data?.layer;
    if (point) one.material = body(point, colours.points[point], 1);
    else if (layer) one.material = body(`line ${layer}`, colours.lines[layer], Math.min(1, LAYERS[layer].alpha / LINES));
    else if (one.__linkThreeObjType === 'arrow') one.material = body('arrow', colours.ink, 1);
    if (one.material !== now) before.push([one, now]);
  });
  return () => {
    for (const [one, material] of before) one.material = material;
    for (const material of made.values()) material.dispose();
  };
}

/** @param picture  a Picture that is drawn   @param canvas  what is drawn on
 *  @param read     gives the colour of a name: of the paper's theme, where "panel" is the paper */
export function drawSheet(picture, canvas, read, { width, height, fine } = SHEET) {
  const { graph, model, nodes, three, colours: now } = picture, { position, target } = picture.standing();
  const colours = { ...palette(model, read), field: read('panel') }, camera = graph.camera().clone(), renderer = graph.renderer(), ratio = renderer.getPixelRatio();
  const to = framed({ position, target, ...picture.size }, width, height).position;
  camera.position.set(to.x, to.y, to.z);
  camera.aspect = width / height;
  camera.updateProjectionMatrix();
  camera.updateMatrixWorld();
  Object.assign(canvas, { width: width * fine, height: height * fine });
  const on = canvas.getContext('2d'), back = recoloured(graph.scene(), colours, three);
  try {
    renderer.setPixelRatio(fine);
    renderer.setSize(width, height, false);
    renderer.setClearColor(colours.field, 1);
    renderer.render(graph.scene(), camera);
    on.drawImage(renderer.domElement, 0, 0, canvas.width, canvas.height); // in the same turn, before the browser takes the frame away
  } finally {
    back();
    renderer.setPixelRatio(ratio);
    renderer.setSize(picture.size.width, picture.size.height);
    renderer.setClearColor(now.field, 1);
    picture.wake();
  }
  on.setTransform(fine, 0, 0, fine, 0, 0);
  write(on, { model, nodes, colours, seen: view(camera.projectionMatrix.elements, camera.matrixWorldInverse.elements), size: { width, height } });
}

/** The order in which the points get a name: nobody can point at paper, so the documents come first */
export const onPaper = model => byRank(model).sort((a, b) => (b < model.documents) - (a < model.documents));

// The names, and the kinds of the links, as labels.js puts them
function write(on, { model, nodes, colours, seen, size }) {
  const boxes = [], points = nodes.map((node, i) => { const at = onScreen(seen, node, size.width, size.height); return at && { x: at.x, y: at.y, reach: model.radius[i] * at.scale, scale: at.scale }; });
  const put = (text, x, y) => { on.strokeText(text, x, y); on.fillText(text, x, y); };
  Object.assign(on, { textBaseline: 'middle', lineJoin: 'round', lineWidth: 3, strokeStyle: colours.field, fillStyle: colours.ink, font: '12px system-ui, sans-serif' });
  const names = model.labels.map(label => shorten(label, LETTERS.name));
  for (const { i, left, y } of written(onPaper(model), points, names.map(name => on.measureText(name).width), size, boxes)) put(names[i], left, y);
  Object.assign(on, { textAlign: 'center', font: 'italic 11px system-ui, sans-serif' });
  const kinds = model.arrows.map(one => shorten(one.kinds.join(', '), LETTERS.kind));
  for (const { k, x, y } of inMiddle(model.arrows, points, kinds.map(kind => on.measureText(kind).width), size, boxes)) put(kinds[k], x, y);
  // the number that a document has in the list below, on its ball: also where its name found no room
  Object.assign(on, { fillStyle: colours.field, font: 'bold 13px system-ui, sans-serif' });
  points.slice(0, model.documents).forEach((point, i) => { if (point && point.reach >= ROOM) on.fillText(String(i + 1), point.x, point.y); });
  if (!open(points, model.asked)) return;
  const { x, y, reach } = points[model.asked];
  on.font = `bold ${Math.round(reach * MARK)}px system-ui, sans-serif`;
  on.fillText('?', x, y);
}
