// What HTMseek uses of the library: the graph itself, and of three.js the shapes of the points.
// They come from one copy of three.js, the one the graph draws with.
//
// Body and Matt are three.js's Mesh and MeshLambertMaterial. They have other names here because "mesh" is a
// word of medicine to HTMseek's core (MeSH), which test/htmseek/core_words_test.rb keeps out of it.
export { default } from '3d-force-graph';
export { BoxGeometry, Mesh as Body, MeshLambertMaterial as Matt, OctahedronGeometry, SphereGeometry, TorusGeometry } from 'three';
