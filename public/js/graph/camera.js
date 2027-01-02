// Where the camera of the picture is and what it sees, as numbers. A place is { x, y, z }.

/** The camera nearer to what it looks at (factor above 1) or farther from it, on the same line */
export function closer(position, target, factor) {
  return { x: target.x + (position.x - target.x) / factor, y: target.y + (position.y - target.y) / factor, z: target.z + (position.z - target.z) / factor };
}

/** The camera at least `far` from what it looks at, on the same line */
export function held(position, target, far) {
  const now = Math.hypot(position.x - target.x, position.y - target.y, position.z - target.z);
  return now > 0 && now < far ? closer(position, target, now / far) : position;
}

/** The camera after a turn around the upright line through what it looks at. angle: radians, to the right when positive */
export function turned(position, target, angle) {
  const dx = position.x - target.x, dz = position.z - target.z, cos = Math.cos(angle), sin = Math.sin(angle);
  return { x: target.x + dx * cos + dz * sin, y: position.y, z: target.z - dx * sin + dz * cos };
}

/** a × b of two matrices of 4 × 4, each 16 numbers column by column, as three.js keeps them */
export function times(a, b) {
  const made = new Array(16);
  for (let column = 0; column < 4; column++) {
    for (let row = 0; row < 4; row++) {
      let sum = 0;
      for (let k = 0; k < 4; k++) sum += a[k * 4 + row] * b[column * 4 + k];
      made[column * 4 + row] = sum;
    }
  }
  return made;
}

/** What a camera sees: seen = its projection × the inverse of where it stands; focal: how much a length of 1 at distance 1 is of half the height */
export const view = (projection, inverse) => ({ seen: times(projection, inverse), focal: projection[5] });

/** Where a place is in a picture of width × height px: { x, y, scale }, scale being the px of a length of 1 there; null behind the camera */
export function onScreen({ seen, focal }, { x, y, z }, width, height) {
  const w = seen[3] * x + seen[7] * y + seen[11] * z + seen[15];
  if (!(w > 0)) return null;
  const cx = (seen[0] * x + seen[4] * y + seen[8] * z + seen[12]) / w, cy = (seen[1] * x + seen[5] * y + seen[9] * z + seen[13]) / w;
  return { x: (cx + 1) / 2 * width, y: (1 - cy) / 2 * height, scale: focal * height / (2 * w) };
}

const minus = (a, b) => ({ x: a.x - b.x, y: a.y - b.y, z: a.z - b.z });
const dot = (a, b) => a.x * b.x + a.y * b.y + a.z * b.z;
const cross = (a, b) => ({ x: a.y * b.z - a.z * b.y, y: a.z * b.x - a.x * b.z, z: a.x * b.y - a.y * b.x });
const unit = a => { const long = Math.hypot(a.x, a.y, a.z) || 1; return { x: a.x / long, y: a.y / long, z: a.z / long }; };

/** The middle of the box around the balls: [{ x, y, z, radius }] */
export function middle(balls) {
  const of = axis => { const all = balls.map(one => one[axis]); return (Math.min(...all) + Math.max(...all)) / 2; };
  return { x: of('x'), y: of('y'), z: of('z') };
}

/** How the balls lie before a camera that looks along `forward` at `target` from `far` away: { across: [least, most], upwards: [least, most] },
 *  each the tangent of the angle from the middle of the picture to their rims. sides: { forward, right, up }, each of length 1 */
export function spread(balls, target, far, { forward, right, up }) {
  const across = [Infinity, -Infinity], upwards = [Infinity, -Infinity];
  for (const ball of balls) {
    const from = minus(ball, target), deep = Math.max(far + dot(from, forward), 1e-6);
    for (const [ends, side] of [[across, right], [upwards, up]]) {
      ends[0] = Math.min(ends[0], (dot(from, side) - ball.radius) / deep);
      ends[1] = Math.max(ends[1], (dot(from, side) + ball.radius) / deep);
    }
  }
  return { across, upwards };
}

/** How far the camera has to be from `target` to see all of the balls */
export function away(balls, target, { forward, right, up }, lens) {
  return Math.max(...balls.map(ball => {
    const from = minus(ball, target);
    return Math.max((Math.abs(dot(from, up)) + ball.radius) / lens.tall, (Math.abs(dot(from, right)) + ball.radius) / lens.wide) - dot(from, forward);
  }));
}

/** Which way a camera looks, and what is to its right and above it. camera: { position, target }, upright along y */
export function sides({ position, target }) {
  const gaze = minus(target, position), forward = unit(Math.hypot(gaze.x, gaze.y, gaze.z) ? gaze : { x: 0, y: 0, z: -1 });
  const right = unit(cross(forward, { x: 0, y: 1, z: 0 }));
  return { forward, right, up: cross(right, forward) };
}

/** How far to one side the camera has to go until as much of the picture is free on that side as on the other. each: of every
 *  ball { at, radius, deep }: where it is to that side of what the camera looks at, and how far before the camera.
 *  What is near the camera is larger in the picture, so this is not the middle of the box around them */
export function level(each) {
  let low = Math.min(...each.map(one => one.at - one.radius)), high = Math.max(...each.map(one => one.at + one.radius));
  for (let turn = 0; turn < 40; turn++) {
    const by = (low + high) / 2;
    const lean = Math.max(...each.map(one => (one.at + one.radius - by) / one.deep)) + Math.min(...each.map(one => (one.at - one.radius - by) / one.deep));
    if (lean > 0) low = by; else high = by;
  }
  return (low + high) / 2;
}

const TURNS = 4; // of going to the middle and to the right distance: each changes the other a little

/** Where the camera stands to see all of the balls, as near as it can and with them in the middle of the picture, looking the
 *  way it looks now: { position, target }; null without any. lens: { tall, wide }, the tangent of half its angle of view
 *  upwards and sideways, less what is to stay free at the rims */
export function fitted(balls, camera, lens) {
  if (!balls.length) return null;
  const facing = sides(camera), { forward, right, up } = facing;
  let target = middle(balls), far = away(balls, target, facing, lens);
  for (let turn = 0; turn < TURNS; turn++) {
    const before = balls.map(ball => { const from = minus(ball, target); return { from, radius: ball.radius, deep: Math.max(far + dot(from, forward), 1e-6) }; });
    const [aside, above] = [right, up].map(side => level(before.map(one => ({ at: dot(one.from, side), radius: one.radius, deep: one.deep }))));
    target = { x: target.x + right.x * aside + up.x * above, y: target.y + right.y * aside + up.y * above, z: target.z + right.z * aside + up.z * above };
    far = away(balls, target, facing, lens);
  }
  return { position: { x: target.x - forward.x * far, y: target.y - forward.y * far, z: target.z - forward.z * far }, target };
}

/** The lens of a camera for fitted(). half: the tangent of half its angle of view upwards; margin, side: px that stay free above
 *  and below, and at each side, where the names are */
export function lens(half, width, height, margin, side) {
  return { tall: half * Math.max(1 - 2 * margin / height, 0.2), wide: half * (width / height) * Math.max(1 - 2 * side / width, 0.2) };
}

/** Where the camera stands to show in width × height px at least what it showed in another picture: as there, and farther
 *  away in a narrower one, which would cut off its sides. stood: { position, target, width, height } */
export function framed({ position, target, width: was, height: high }, width, height) {
  return { position: closer(position, target, Math.min(1, (width / height) / (was / high))), target };
}
