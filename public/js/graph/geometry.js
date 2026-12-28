// The view of a plane: { scale, x, y } where x, y is the screen place of the plane's origin.
export const MIN_SCALE = 0.02, MAX_SCALE = 20;
const clamp = (value, low, high) => Math.min(Math.max(value, low), high);

/** Edges of the middle of the values: a few far-off points do not count. */
export function middle(values, left_out = 0.01) {
  const sorted = Float32Array.from(values).sort(), low = Math.floor(sorted.length * left_out);
  return [sorted[low], sorted[sorted.length - 1 - low]];
}

/** The view that fits these points into the free part of the screen: { left, top, right, bottom }. */
export function fitted(points, places, free, { most = 3, left_out = 0.01 } = {}) {
  if (!points.length) return null;
  const [x0, x1] = middle(points.map(i => places[i * 2]), left_out), [y0, y1] = middle(points.map(i => places[i * 2 + 1]), left_out);
  const scale = clamp(0.92 * Math.min((free.right - free.left) / (x1 - x0 + 40), (free.bottom - free.top) / (y1 - y0 + 40)), MIN_SCALE, most);
  return { scale, x: (free.left + free.right) / 2 - scale * (x0 + x1) / 2, y: (free.top + free.bottom) / 2 - scale * (y0 + y1) / 2 };
}

/** The same view, closer by this factor, with the place under the pointer kept. */
export function zoomed(view, px, py, factor) {
  const scale = clamp(view.scale * factor, MIN_SCALE, MAX_SCALE), k = scale / view.scale;
  return { scale, x: px - (px - view.x) * k, y: py - (py - view.y) * k };
}
