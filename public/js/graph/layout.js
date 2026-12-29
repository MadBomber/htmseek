// The force layout: springs along the lines and points that push each other away.
// Runs in worker.js; no page in here.
//
// The pushing uses a Barnes-Hut quadtree: a far cell counts as one point.
const EMPTY = -1, INNER = -2, FULL = -3, MAX_DEPTH = 22;
const GOLDEN = 2.39996;
export const COLD = 0.004; // at this heat nothing moves that one could see

export class Layout {
  /**
   * charge, home: one of each point. first: how many of the points, from the start, are placed
   * on their own; the others beside one of those that they are joined to.
   * layers: [{ ends, degree, pull, rest, count }]. wide: how much wider than high it should become
   */
  constructor({ N, charge, home, first, layers, wide = 1 }) {
    Object.assign(this, { N, charge, home, layers, wide });
    for (const name of ['x', 'y', 'vx', 'vy']) this[name] = new Float32Array(N);
    this.heat = 1;
    this.stack = new Int32Array(4 * (MAX_DEPTH + 2));
    this.sizes = new Float64Array(4 * (MAX_DEPTH + 2));
    this.grow(Math.max(1024, N * 6));
    this.place(first);
  }
  
  // ── Start: the first ones on a spiral, everything else near one that it belongs to
  place(first) {
    const { x, y, N, wide } = this, set = new Uint8Array(N), stretch = Math.sqrt(wide);
    for (let i = 0; i < first; i++) {
      const out = 75 * Math.sqrt(i + 0.5);
      x[i] = out * Math.cos(i * GOLDEN) * stretch; y[i] = out * Math.sin(i * GOLDEN) / stretch; set[i] = 1;
    }
    for (const { ends } of this.layers) {
      for (let e = 0; e < ends.length; e += 2) {
        const [from, to] = [ends[e], ends[e + 1]];
        if (set[to]) continue;
        x[to] = x[from] + 25 * Math.cos(to * GOLDEN); y[to] = y[from] + 25 * Math.sin(to * GOLDEN); set[to] = 1;
      }
    }
    for (let i = 0; i < N; i++) if (!set[i]) { x[i] = 10 * Math.cos(i); y[i] = 10 * Math.sin(i); }
  }
  
  // ── The quadtree ──
  grow(cap) {
    const old = this.child && [this.child, this.body, this.mass, this.mx, this.my];
    this.cap = cap;
    this.child = new Int32Array(cap * 4); this.body = new Int32Array(cap);
    this.mass = new Float32Array(cap); this.mx = new Float32Array(cap); this.my = new Float32Array(cap);
    if (old) [this.child, this.body, this.mass, this.mx, this.my].forEach((array, k) => array.set(old[k]));
  }

  newCell() {
    if (this.cells === this.cap) this.grow(this.cap * 2);
    const c = this.cells++;
    this.child.fill(0, c * 4, c * 4 + 4); // 0 is the root, so it means "none"
    this.body[c] = EMPTY;
    this.mass[c] = this.mx[c] = this.my[c] = 0;
    return c;
  }

  plant() {
    const { x, y, N } = this;
    let x0 = Infinity, y0 = Infinity, x1 = -Infinity, y1 = -Infinity;
    for (let i = 0; i < N; i++) {
      x0 = Math.min(x0, x[i]); x1 = Math.max(x1, x[i]); y0 = Math.min(y0, y[i]); y1 = Math.max(y1, y[i]);
    }
    this.rootSize = Math.max(x1 - x0, y1 - y0, 1) * 1.001;
    this.cells = 0;
    this.newCell();
    for (let i = 0; i < N; i++) this.insert(i, x0, y0, this.rootSize);
  }

  childFor(c, i, cx, cy) {
    const slot = c * 4 + (this.x[i] >= cx ? 1 : 0) + (this.y[i] >= cy ? 2 : 0);
    if (!this.child[slot]) { const made = this.newCell(); this.child[slot] = made; } // newCell may replace this.child
    return this.child[slot];
  }

  weigh(c, i) {
    const m = this.charge[i];
    this.mass[c] += m; this.mx[c] += m * this.x[i]; this.my[c] += m * this.y[i];
  }

  insert(i, left, top, size) {
    let c = 0;
    for (let depth = 0; ; depth++) {
      const other = this.body[c];
      this.weigh(c, i);
      if (other === EMPTY) { this.body[c] = i; return; }
      if (other === FULL || depth === MAX_DEPTH) { this.body[c] = FULL; return; }
      size /= 2;
      const cx = left + size, cy = top + size;
      if (other !== INNER) { // a leaf with one point: move that point down
        this.body[c] = INNER;
        const down = this.childFor(c, other, cx, cy);
        this.weigh(down, other);
        this.body[down] = other;
      }
      c = this.childFor(c, i, cx, cy);
      if (this.x[i] >= cx) left = cx;
      if (this.y[i] >= cy) top = cy;
    }
  }

  // ── Forces ──
  repelAll(alpha) {
    const { N, x, y, vx, vy, child, body, mass, mx, my, stack, sizes, rootSize } = this;
    for (let i = 0; i < N; i++) {
      const xi = x[i], yi = y[i];
      let fx = 0, fy = 0, top = 1;
      stack[0] = 0; sizes[0] = rootSize;
      while (top) {
        const c = stack[--top], b = body[c];
        if (b === i) continue;
        const size = sizes[top], m = mass[c], dx = mx[c] / m - xi, dy = my[c] / m - yi;
        const d2 = Math.max(dx * dx + dy * dy, 30);
        if (b === INNER && size * size > 0.8 * d2) {
          for (let k = c * 4, end = k + 4; k < end; k++) {
            const next = child[k];
            if (next) { stack[top] = next; sizes[top++] = size / 2; }
          }
          continue;
        }
        const f = m / d2;
        fx += dx * f; fy += dy * f;
      }
      vx[i] -= fx * alpha; vy[i] -= fy * alpha;
    }
  }

  spring({ ends, degree, rest, count, pull: strength }, alpha) {
    const { x, y, vx, vy } = this;
    for (let e = 0, last = count * 2; e < last; e += 2) {
      const s = ends[e], t = ends[e + 1];
      const dx = x[t] - x[s], dy = y[t] - y[s], d = Math.sqrt(dx * dx + dy * dy) || 1;
      const f = alpha * strength * (d - rest) / d / Math.sqrt(Math.min(degree[s], degree[t]));
      const share = degree[s] / (degree[s] + degree[t]); // the better connected end moves less
      vx[t] -= dx * f * share; vy[t] -= dy * f * share;
      vx[s] += dx * f * (1 - share); vy[s] += dy * f * (1 - share);
    }
  }

  get cold() { return this.heat <= COLD; }

  tick() {
    const { N, x, y, vx, vy, home, wide } = this;
    this.heat *= 0.988;
    const heat = this.heat, across = heat / Math.sqrt(wide), down = heat * Math.sqrt(wide);
    for (const layer of this.layers) this.spring(layer, heat);
    this.plant();
    this.repelAll(heat);
    for (let i = 0; i < N; i++) {
      vx[i] = (vx[i] - x[i] * home[i] * across) * 0.6;
      vy[i] = (vy[i] - y[i] * home[i] * down) * 0.6;
      const speed = Math.hypot(vx[i], vy[i]);
      if (speed > 60) { vx[i] *= 60 / speed; vy[i] *= 60 / speed; }
      x[i] += vx[i]; y[i] += vy[i];
    }
  }
}
