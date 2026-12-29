// WebGL 2: the lines and the points.
//
// Lines and glows are summed in a half-float picture first, so that a thousand
// faint ones keep their colour instead of being rounded away. On a dark field
// light adds up, as under a microscope. On a light one nothing can be added:
// there the colours of what lies on a place are averaged, and the more lies
// there, the more of the field they cover. The same sum gives both.
//
// A card without float pictures has 8 bits, where a sum stops at 1: the alpha
// before the colours, and their mean would drift to white. On a light field such
// a card lays each thing over the ones before, which stays within bounds.
import { LAYERS, LAYER_NAMES, LOOKS, rgb, tints } from './model.js';
import { token } from '../tokens.js';

const ACROSS = 1024; // points in a row of the texture

/** What the picture is painted with in the theme of the page. light: the field
 *  is a light one, so colour is laid on it and not added. */
export function look(read = token) {
  const field = rgb(read('field'));
  const light = 0.2126 * field[0] + 0.7152 * field[1] + 0.0722 * field[2] > 0.5;
  return { field, light };
}

/** Whether the picture of lines and glows is laid thing over thing instead of
 *  summed. deep: it can hold sums above 1. */
export const laysOver = (deep, light) => light && !deep;

// view: clip space of a place, = place * xy + zw. In the texture: x, y,
// and brightness of each point.
const PLACES = `
uniform vec4 view; uniform vec2 screen; uniform highp sampler2D places;
vec4 place(uint i) { return texelFetch(places, ivec2(i % ${ACROSS}u, i / ${ACROSS}u), 0); }`;

// A line is a rectangle with soft edges, as WebGL draws its own one pixel wide
const LINE = [`${PLACES}
in uvec2 ends; in vec3 tint; uniform float width, alpha;
flat out vec4 color; out float off; flat out float half_width;
void main() {
  vec4 s = place(ends.x), t = place(ends.y);
  float light = min(s.z, t.z);
  gl_Position = vec4(9, 9, 9, 1);
  if (light < .02) return;
  // dim ends make a line all but vanish
  float strength = light * light;
  vec2 from = s.xy * view.xy + view.zw, to = t.xy * view.xy + view.zw, along = (to - from) * screen * .5;
  if (max(from.x, to.x) < -1.1 || min(from.x, to.x) > 1.1 || max(from.y, to.y) < -1.1 || min(from.y, to.y) > 1.1) return;
  float size = length(along);
  vec2 side = size > 0. ? vec2(-along.y, along.x) / size : vec2(0);
  half_width = width * .5;
  float reach = half_width + .75;
  off = (gl_VertexID & 1) == 0 ? -reach : reach;
  color = vec4(tint, alpha * strength);
  gl_Position = vec4((gl_VertexID < 2 ? from : to) + side * off * 2. / screen, 0, 1);
}`, `
flat in vec4 color; in float off; flat in float half_width; out vec4 light;
void main() {
  float d = abs(off), a = clamp(half_width + .5 - d, 0., min(half_width * 2., 1.));
  light = vec4(color.rgb, 1) * color.a * a;
}`];

const HALO = [`${PLACES}
in vec2 look; in vec3 tint; uniform float zoom, rest;
flat out vec4 color;
void main() {
  vec4 p = place(uint(gl_VertexID));
  // the documents shine a little
  float power = p.z >= 1. && look.y < .5 ? rest : 0.;
  float r = max(look.x * zoom, 1.5);
  gl_PointSize = power > 0. ? min(r * 5., 400.) : 0.;
  gl_Position = power > 0. ? vec4(p.xy * view.xy + view.zw, 0, 1) : vec4(9, 9, 9, 1);
  color = vec4(tint, 1) * power;
}`, `
flat in vec4 color; out vec4 light;
void main() {
  float d = length(gl_PointCoord - .5) * 2.;
  if (d > 1.) discard;
  float fall = 1. - d * d;
  light = color * fall * fall * fall;
}`];

// Exposure: bright places keep their hue, and only the very brightest turn white
const EXPOSE = [`
out vec2 at;
void main() { at = vec2((gl_VertexID << 1) & 2, gl_VertexID & 2); gl_Position = vec4(at * 2. - 1., 0, 1); }`, `
in vec2 at; uniform sampler2D light; uniform vec3 field; uniform float pale, over; out vec4 paint;
void main() {
  vec4 sum = texture(light, at);
  float most = max(max(sum.r, sum.g), max(sum.b, 1e-5));
  float grain = fract(sin(dot(gl_FragCoord.xy, vec2(12.9898, 78.233))) * 43758.5453) - .5;
  // pale: the mean colour of what is there, over as much of the field as it covers
  // laid over one another the alpha is the cover already; summed it is not yet
  float cover = mix(1. - exp(-sum.a * 1.6), sum.a, over);
  vec3 laid = mix(field, sum.rgb / max(sum.a, 1e-5), cover * .92);
  vec3 hue = mix(sum.rgb / most, vec3(1), smoothstep(1.5, 9., most) * .4);
  vec3 added = field + hue * (1. - exp(-most)) * .92;
  paint = vec4(mix(added, laid, pale) + grain / 255., 1);
}`];

const POINT = [`${PLACES}
in vec2 look; in vec3 tint; uniform float zoom, least;
flat out vec4 color; flat out float px; flat out int shape;
void main() {
  vec4 p = place(uint(gl_VertexID));
  px = max(look.x * 2. * zoom, least) + 2.;
  bool off = p.z < .02;
  gl_PointSize = off ? 0. : px;
  gl_Position = off ? vec4(9, 9, 9, 1) : vec4(p.xy * view.xy + view.zw, 0, 1);
  color = vec4(tint, min(p.z, 1.));
  shape = int(look.y);
}`, `
flat in vec4 color; flat in float px; flat in int shape; uniform vec3 field; out vec4 paint;
void main() {
  vec2 p = abs(gl_PointCoord - .5) * px;
  float r = px * .5 - 1., d;
  if (shape == 1) d = max(p.x, p.y) - r * .86;
  else if (shape == 2) d = (p.x + p.y - r) * .7071;
  else if (shape == 3) d = abs(length(p) - r * .75) - r * .22;
  else d = length(p) - r;
  float a = clamp(.5 - d, 0., 1.) * color.a;
  if (a < .01) discard;
  float edge = r > 5. && shape != 3 ? smoothstep(-1.8, -.6, d) : 0.; // a dark rim keeps neighbours apart
  paint = vec4(mix(color.rgb, field, edge * .9) * a, a);
}`];

export class Renderer {
  /** @throws when the browser has no WebGL 2 */
  constructor(canvas, model) {
    this.canvas = canvas;
    this.model = model;
    const gl = this.gl = canvas.getContext('webgl2', { antialias: false, alpha: false, powerPreference: 'high-performance' });
    if (!gl) throw new Error('The graph needs a browser with WebGL 2.');
    this.deep = !!gl.getExtension('EXT_color_buffer_float') || !!gl.getExtension('EXT_color_buffer_half_float');
    this.programs = { line: this.program(LINE), halo: this.program(HALO), expose: this.program(EXPOSE), point: this.program(POINT) };
    this.places = new Float32Array(ACROSS * Math.ceil(model.N / ACROSS) * 4);
    this.placesTexture = this.texture(gl.NEAREST);
    this.light = this.texture(gl.LINEAR);
    this.frame = gl.createFramebuffer();
    this.blank = gl.createVertexArray();
    this.points = this.pointArray();
    this.lines = Object.fromEntries(LAYER_NAMES.map(name => [name, this.lineArray(model.layers[name].ends)]));
    gl.enable(gl.BLEND);
    this.size = [0, 0];
  }

  // ── Setting up ──
  program([vertex, fragment]) {
    const { gl } = this, made = gl.createProgram();
    for (const [type, source] of [[gl.VERTEX_SHADER, vertex], [gl.FRAGMENT_SHADER, fragment]]) {
      const shader = gl.createShader(type);
      gl.shaderSource(shader, `#version 300 es\nprecision highp float; precision highp int;\n${source}`);
      gl.compileShader(shader);
      if (!gl.getShaderParameter(shader, gl.COMPILE_STATUS) && !gl.isContextLost()) throw new Error(gl.getShaderInfoLog(shader));
      gl.attachShader(made, shader);
    }
    ['ends', 'look', 'tint'].forEach((name, place) => gl.bindAttribLocation(made, place, name));
    gl.linkProgram(made);
    if (!gl.getProgramParameter(made, gl.LINK_STATUS) && !gl.isContextLost()) throw new Error(gl.getProgramInfoLog(made));
    const places = {};
    for (let i = gl.getProgramParameter(made, gl.ACTIVE_UNIFORMS); i--;) { const { name } = gl.getActiveUniform(made, i); places[name] = gl.getUniformLocation(made, name); }
    return { made, places };
  }

  texture(filter) {
    const { gl } = this, made = gl.createTexture();
    gl.bindTexture(gl.TEXTURE_2D, made);
    for (const name of [gl.TEXTURE_MIN_FILTER, gl.TEXTURE_MAG_FILTER]) gl.texParameteri(gl.TEXTURE_2D, name, filter);
    for (const name of [gl.TEXTURE_WRAP_S, gl.TEXTURE_WRAP_T]) gl.texParameteri(gl.TEXTURE_2D, name, gl.CLAMP_TO_EDGE);
    return made;
  }

  buffer(values, usage = this.gl.STATIC_DRAW) {
    const { gl } = this, made = gl.createBuffer();
    gl.bindBuffer(gl.ARRAY_BUFFER, made);
    gl.bufferData(gl.ARRAY_BUFFER, values, usage);
    return made;
  }

  pointArray() {
    const { gl, model } = this, made = gl.createVertexArray();
    gl.bindVertexArray(made);
    this.buffer(Float32Array.from({ length: model.N * 2 }, (_, i) => i % 2 ? LOOKS[model.kindOf[i >> 1]].shape : model.radius[i >> 1]));
    gl.enableVertexAttribArray(1);
    gl.vertexAttribPointer(1, 2, gl.FLOAT, false, 0, 0);
    this.tintBuffer = this.buffer(tints(model), gl.DYNAMIC_DRAW);
    gl.enableVertexAttribArray(2);
    gl.vertexAttribPointer(2, 3, gl.FLOAT, false, 0, 0);
    gl.bindVertexArray(null);
    return made;
  }

  lineArray(ends) {
    const { gl } = this, made = gl.createVertexArray();
    gl.bindVertexArray(made);
    const buffer = this.buffer(ends);
    gl.enableVertexAttribArray(0);
    gl.vertexAttribIPointer(0, 2, gl.UNSIGNED_INT, 0, 0);
    gl.vertexAttribDivisor(0, 1);
    gl.bindVertexArray(null);
    return { made, buffer };
  }

  // ── What changes ──
  resize(width, height, dpr) {
    this.canvas.width = Math.max(1, Math.round(width * dpr));
    this.canvas.height = Math.max(1, Math.round(height * dpr));
    this.dpr = dpr;
    this.screen = [width, height];
  }

  /** After the theme changed: what was coloured is coloured again. */
  recolour() {
    this.gl.bindBuffer(this.gl.ARRAY_BUFFER, this.tintBuffer);
    this.gl.bufferSubData(this.gl.ARRAY_BUFFER, 0, tints(this.model));
  }
  
  // ── Drawing ──
  use(name, uniforms) {
    const { gl } = this, { made, places } = this.programs[name];
    gl.useProgram(made);
    for (const [key, value] of Object.entries(uniforms)) {
      if (Array.isArray(value)) gl[`uniform${value.length}fv`](places[key], value); else gl.uniform1f(places[key], value);
    }
    return places;
  }

  /** at: x, y of each point; levels: its brightness; view: { scale, x, y }; magnify: size of the points; thickness: of a line, in pixels */
  draw({ at, levels, view: { scale, x, y }, magnify, thickness }) {
    const { gl, dpr, places, model: { N } } = this, [W, H] = this.screen;
    for (let i = 0; i < N; i++) { places[i * 4] = at[i * 2]; places[i * 4 + 1] = at[i * 2 + 1]; places[i * 4 + 2] = levels[i]; }
    gl.activeTexture(gl.TEXTURE0);
    gl.bindTexture(gl.TEXTURE_2D, this.placesTexture);
    gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA32F, ACROSS, places.length / 4 / ACROSS, 0, gl.RGBA, gl.FLOAT, places);

    const w = Math.round(W * dpr), h = Math.round(H * dpr);
    const view = [2 * scale / W, -2 * scale / H, 2 * x / W - 1, 1 - 2 * y / H];
    this.lightSize(w, h);
    const { field, light } = look();
    gl.bindFramebuffer(gl.FRAMEBUFFER, this.frame);
    gl.viewport(0, 0, w, h);
    gl.clearColor(0, 0, 0, 0);
    gl.clear(gl.COLOR_BUFFER_BIT);
    const over = laysOver(this.deep, light);
    gl.blendFunc(gl.ONE, over ? gl.ONE_MINUS_SRC_ALPHA : gl.ONE);

    const line = this.use('line', { view, screen: [w, h] });
    for (const name of LAYER_NAMES) {
      const count = this.model.layers[name].ends.length / 2;
      if (!count) continue;
      gl.uniform1f(line.alpha, LAYERS[name].alpha);
      gl.uniform1f(line.width, thickness * dpr * (LAYERS[name].wide ?? 1));
      gl.vertexAttrib3fv(2, rgb(token(LAYERS[name].token)));
      gl.bindVertexArray(this.lines[name].made);
      gl.drawArraysInstanced(gl.TRIANGLE_STRIP, 0, 4, count);
    }
    gl.bindVertexArray(this.points);
    this.use('halo', { view, zoom: magnify * dpr, rest: light ? 0.06 : 0.14 });
    gl.drawArrays(gl.POINTS, 0, N);

    gl.bindFramebuffer(gl.FRAMEBUFFER, null);
    gl.viewport(0, 0, this.canvas.width, this.canvas.height);
    gl.blendFunc(gl.ONE, gl.ZERO);
    gl.bindTexture(gl.TEXTURE_2D, this.light);
    this.use('expose', { field, pale: light ? 1 : 0, over: over ? 1 : 0 });
    gl.bindVertexArray(this.blank);
    gl.drawArrays(gl.TRIANGLES, 0, 3);

    gl.blendFunc(gl.ONE, gl.ONE_MINUS_SRC_ALPHA);
    gl.bindTexture(gl.TEXTURE_2D, this.placesTexture);
    this.use('point', { view, zoom: magnify * dpr, least: 2 * dpr, field });
    gl.bindVertexArray(this.points);
    gl.drawArrays(gl.POINTS, 0, N);
    gl.bindVertexArray(null);
  }

  lightSize(w, h) {
    const { gl } = this;
    if (this.size[0] === w && this.size[1] === h) return;
    this.size = [w, h];
    gl.bindTexture(gl.TEXTURE_2D, this.light);
    if (this.deep) gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA16F, w, h, 0, gl.RGBA, gl.HALF_FLOAT, null);
    else gl.texImage2D(gl.TEXTURE_2D, 0, gl.RGBA8, w, h, 0, gl.RGBA, gl.UNSIGNED_BYTE, null);
    gl.bindFramebuffer(gl.FRAMEBUFFER, this.frame);
    gl.framebufferTexture2D(gl.FRAMEBUFFER, gl.COLOR_ATTACHMENT0, gl.TEXTURE_2D, this.light, 0);
    gl.bindTexture(gl.TEXTURE_2D, this.placesTexture);
  }

  // The browser allows few contexts, so one that is not needed is given back
  stop() { this.gl.getExtension('WEBGL_lose_context')?.loseContext(); }
}
