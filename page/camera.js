// The red line, without asking the game anything: the page knows the camera and the angle, it finds the point by itself.
// In meters, for a man of 1.80 m, measured on a drawing. A model of another size: the point is a little off.

// Sent by the game when the screen opens, from config.lua and VIEWS in client.lua: distance, height above the middle of the
// character, tilt, vertical field of view.
let CAMERAS = {};
// Part: the view, towards the left of the character, towards the front, above the middle, the angle to turn to.
// Always on the left of the screen, where the words are: seen from the back, that is the left of the character.
const POINTS = {
  chest: ['top', -0.05, 0.12, 0.42],
  belly: ['top', -0.09, 0.12, 0.15],
  arms: ['top', -0.24, 0.00, 0.26],
  upper_back: ['top', 0.19, -0.12, 0.46, 180],
  hips: ['legs', -0.16, 0.08, -0.10],
  legs: ['legs', -0.14, 0.08, -0.46],
  head: ['head', -0.08, 0.12, 0.67],
  eyes: ['head', -0.05, 0.12, 0.70],
  teeth: ['head', 0.00, 0.12, 0.63],
  hair: ['head', -0.09, 0.08, 0.76],
  hair_back: ['head', 0.10, -0.10, 0.61, 180],
  wig: ['head', -0.05, 0.06, 0.80],
  brows: ['head', -0.05, 0.12, 0.72],
  beard: ['head', -0.06, 0.12, 0.62],
  mustache: ['head', -0.02, 0.12, 0.65],
  goatee: ['head', 0.00, 0.12, 0.60],
  stubble: ['head', -0.07, 0.12, 0.64],
  skin: ['head', -0.07, 0.12, 0.67],
  fingernails: ['middle', -0.30, 0.05, -0.18],
  toenails: ['feet', -0.20, 0.12, -0.89],
  body_hair_all: ['top', -0.04, 0.12, 0.42],
  eyeshadow: ['head', -0.05, 0.12, 0.72],
  eyeliner: ['head', -0.06, 0.12, 0.70],
  mascara: ['head', -0.04, 0.12, 0.71],
  lashes: ['head', -0.04, 0.12, 0.71],
  lipstick: ['head', -0.02, 0.12, 0.63],
  blush: ['head', -0.07, 0.12, 0.67],
  tattoo_head: ['head', -0.04, 0.06, 0.55],
  tattoo_chest: ['top', -0.03, 0.12, 0.42],
  tattoo_belly: ['middle', -0.09, 0.12, 0.15],
  tattoo_back: ['top', 0.19, -0.12, 0.46, 180],
  tattoo_arms: ['middle', -0.27, 0.03, 0.02],
  tattoo_hands: ['middle', -0.30, 0.05, -0.13],
  tattoo_legs: ['legs', -0.14, 0.08, -0.46],
  tattoo_feet: ['feet', -0.20, 0.12, -0.89],
  top: ['all', -0.19, 0.12, 0.33],
  at_bottom: ['legs', -0.17, 0.08, -0.35],
  whole: ['all', -0.19, 0.12, 0.12],
  swimwear: ['all', -0.19, 0.12, 0.12],
  shoes: ['feet', -0.21, 0.12, -0.89],
  socks: ['feet', -0.12, 0.05, -0.78],
  hat: ['head', -0.07, 0.08, 0.80],
  glasses: ['head', -0.07, 0.12, 0.70],
  mask: ['head', -0.06, 0.12, 0.63],
  piercing: ['head', -0.09, 0.12, 0.67],
  necklace: ['top', -0.02, 0.12, 0.50],
  watch: ['middle', -0.29, 0.03, -0.03],
  gloves: ['middle', -0.30, 0.05, -0.13],
  backpack: ['top', 0.15, -0.15, 0.38, 180],
  anklet: ['feet', -0.16, 0.08, -0.82],
};
const WOMAN = 0.95;   // for the heights, as in photo_plan.lua

// Where a point is on the screen, in vh: x from the middle, y from the top. angle: as in client.lua, the character turns
// towards its left. behind: the body hides it.
function project([left, front, up], angle, [distance, height, tilt, fov]) {
  const a = angle * Math.PI / 180, t = tilt * Math.PI / 180;
  const side = left * Math.cos(a) + front * Math.sin(a), near = front * Math.cos(a) - left * Math.sin(a);
  const away = distance - near, v = up - height, k = 50 / Math.tan(fov * Math.PI / 360);
  const depth = away * Math.cos(t) + v * Math.sin(t);
  return { x: side / depth * k, y: 50 - (v * Math.cos(t) - away * Math.sin(t)) / depth * k, behind: near < -0.1 };
}
