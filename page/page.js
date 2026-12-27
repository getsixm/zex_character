// The character screen: the creation, the clothing store and the hairdresser. The page decides nothing: it asks, the game
// and the server answer. Every word comes from them. Only the pieces on the screen exist in the page, and nothing runs
// while nothing is touched.
const $ = (s, p = document) => p.querySelector(s), $$ = (s, p = document) => [...p.querySelectorAll(s)];
const root = $('#screen');
const call = (name, d = {}) => fetch(`https://${GetParentResourceName()}/${name}`, { method: 'POST', body: JSON.stringify(d) }).then(r => r.json());
const send = (name, d) => call(name, d).catch(() => null);
const pause = ms => new Promise(ok => setTimeout(ok, ms));
const vh = () => innerHeight / 100, same = (a, b) => JSON.stringify(a) === JSON.stringify(b);
const clamp = (v, min, max) => Math.max(min, Math.min(max, v));
const still = matchMedia('(prefers-reduced-motion: reduce)');

let words = {}, lang = 'en', way = 1;   // way: -1 when the language is read from right to left
const esc = text => String(text ?? '').replace(/[&<>"']/g, c => `&#${c.charCodeAt(0)};`);
const fill = (key, ...v) => { let i = 0; return (words[key] ?? key).replace(/%[sd]/g, () => v[i++]); };
const T = (key, ...v) => esc(fill(key, ...v));
const num = n => n.toLocaleString(lang === 'ar' ? 'ar-u-nu-latn' : lang).replace(/\s/g, ' ');   // the fonts have no thin space
const icon = name => `<svg viewBox="0 0 24 24">${ICONS[name] || ICONS.tshirt}</svg>`;
const list = l => Array.isArray(l) ? l : Object.values(l || {});   // an empty table of Lua is { }

// ---- the screens. A part: its word, the places of the game under it, its icon. Its camera and its point: camera.js.
const single = (...l) => l.map(([word, i]) => [word, [word], i]);
const SCREENS = {
  identity: { step: 0, icon: 'person', parts: [] },
  model: { step: 1, icon: 'person', word: 'cat_person', parts: single(['person', 'person']) },
  body: { step: 1, icon: 'body', parts: ['chest', 'belly', 'arms', 'upper_back', 'hips', 'legs'].map(zone => [zone, []]) },
  face: { step: 1, icon: 'face', parts: single(['head', 'face'], ['eyes', 'eye'], ['teeth', 'tooth']) },
  hair: { step: 1, icon: 'scissors', parts: single(['hair', 'scissors'], ['hair_back', 'nape'], ['wig', 'wig']) },
  beard: { step: 1, icon: 'beard', word: 'tab_beard', parts: single(['brows', 'brows'], ['beard', 'beard'], ['mustache', 'mustache'], ['goatee', 'goatee'], ['stubble', 'stubble']) },
  skin: { step: 1, icon: 'drop', parts: [...single(['skin', 'drop'], ['fingernails', 'nail'], ['toenails', 'nail']), ['body_hair_all', ['chest_hair', 'body_hair', 'armpit_hair', 'leg_hair'], 'stubble']] },
  makeup: { step: 1, icon: 'lips', parts: single(['eyeshadow', 'eye'], ['eyeliner', 'eye'], ['mascara', 'lashes'], ['lashes', 'lashes'], ['lipstick', 'lips'], ['blush', 'brush']) },
  tattoos: { step: 1, icon: 'ink', parts: ['head', 'chest', 'belly', 'back', 'arms', 'hands', 'legs', 'feet'].map(zone => [`tattoo_${zone}`, null, 'ink']) },   // null: the places the game sends for this part
  clothes: { step: 2, icon: 'tshirt', parts: [['top', ['tshirt', 'shirt', 'tanktop', 'sweater', 'hoodie', 'jacket', 'vest', 'gilet', 'corset', 'sports_top', 'bra']], ['at_bottom', ['pants', 'shorts', 'skirt', 'leggings', 'swim_bottoms', 'towel']],
    ['whole', ['dress', 'swimsuit', 'jumpsuit', 'costume', 'bodysuit', 'lingerie']],
    ['swimwear', ['swimsuit', 'bra', 'swim_bottoms', 'shorts', 'towel']], ['shoes', ['shoes', 'boots']], ['socks', ['socks']]] },
  accessories: { step: 3, icon: 'glasses', parts: [['hat', ['hat', 'helmet', 'bandana', 'headphones']], ['glasses', ['glasses', 'goggles', 'eyeglasses']], ['mask', ['mask', 'wraps']], ['piercing', ['piercing', 'earlobes', 'ear_top_left', 'ear_top_right', 'nose_ring', 'lip_ring', 'brow_left', 'brow_right', 'grillz']],
    ['necklace', ['necklace', 'scarf']], ['watch', ['watch', 'bracelet', 'bracelet_left']], ['gloves', ['gloves', 'ring']], ['backpack', ['backpack']], ['anklet', ['anklet']]] },
  done: { step: 4, icon: 'check', parts: [] },
};
const STEPS = ['cat_identity', 'step_look', 'cat_clothes', 'cat_accessories', 'step_done'];
const SHOPS = { clothes: ['clothes', 'accessories'], hair: ['hair', 'beard'] };
const ICON_OF = { shirt: 'shirt', tanktop: 'tanktop', sweater: 'sweater', hoodie: 'hoodie', jacket: 'jacket', vest: 'jacket', bra: 'tanktop', pants: 'pants', shorts: 'shorts', skirt: 'skirt',
  dress: 'dress', swimsuit: 'swimsuit', costume: 'dress', bodysuit: 'dress', lingerie: 'dress', shoes: 'shoe', boots: 'boot', socks: 'sock', hat: 'hat', helmet: 'hat', bandana: 'hat', headphones: 'headphones',
  glasses: 'glasses', goggles: 'glasses', mask: 'mask', piercing: 'ring', necklace: 'necklace', scarf: 'necklace', watch: 'watch', bracelet: 'bracelet', anklet: 'bracelet', ring: 'ring', gloves: 'glove',
  gilet: 'jacket', corset: 'tanktop', sports_top: 'tanktop', leggings: 'pants', swim_bottoms: 'swimsuit', towel: 'skirt', jumpsuit: 'dress', wraps: 'mask', eyeglasses: 'glasses', bracelet_left: 'bracelet',
  grillz: 'tooth', earlobes: 'ring', ear_top_left: 'ring', ear_top_right: 'ring', nose_ring: 'ring', lip_ring: 'lips', brow_left: 'brows', brow_right: 'brows' };
const ZOOMS = { head: ['all', 'top', 'head'], top: ['all', 'top', 'head'], all: ['all', 'top', 'head'], middle: ['all', 'middle'], feet: ['all', 'legs', 'feet'], legs: ['all', 'legs', 'feet'] };
const BOTTOMS = ['pants', 'shorts', 'skirt', 'dress', 'costume', 'leggings', 'swim_bottoms', 'towel', 'jumpsuit'];   // the last one worn stays on
const FILTERS = { m: 'male', f: 'female', o: 'filter_o', a: 'filter_a' };
const HEADWEAR = ['hat', 'helmet', 'bandana', 'headphones', 'glasses', 'goggles', 'eyeglasses', 'mask', 'wraps'], BARE = ['face', 'hair', 'beard', 'skin', 'makeup'];   // off while the head is worked on
const TOPS = ['tshirt', 'shirt', 'tanktop', 'sweater', 'hoodie', 'jacket', 'vest', 'gilet', 'corset', 'sports_top', 'bra', 'dress', 'swimsuit', 'jumpsuit', 'costume', 'bodysuit', 'lingerie'];
// Where a piece goes, said beside its name.
const ZONE = { eyeshadow: 'eyes', eyeliner: 'eyes', mascara: 'eyes', lashes: 'eyes', hat: 'part_scalp', helmet: 'part_scalp', bandana: 'part_scalp', headphones: 'part_scalp', glasses: 'eyes', goggles: 'eyes', eyeglasses: 'eyes',
  mask: 'head', piercing: 'head', necklace: 'part_neck', scarf: 'part_neck', watch: 'part_wrist', bracelet: 'part_wrist', gloves: 'part_hand', ring: 'part_hand' };
const NEAR = 21, STEP = 18.5, LINE = 17.6, KEPT = 120;   // the first neighbor, the next ones, a line of the gallery, in vh; the photos kept

// ---- what is open
let visit = 0, turn = 0;        // a new screen, a new character: what was asked before is too late
let S = null;                   // { screen, part, gallery, name, first, test, shop, canIdentity, busy, picked: the model is their choice, checked: the identity the server accepted }
let who = {}, rules = {};       // the identity as it is written
let people = [], anyModel = true, filter = 'm', search = '', failed = new Set();
let tabs = null, reading = true, tabOf = {}, swims = new Set(), swimTab = false;   // the tabs of the game (null: not here yet), the tab of each place, the places with some swimwear in them, whether swimwear has a tab
let parts = {};                 // place → { variants: how many styles each piece has, tints, names, photos, refused, canBeNone, part, side }
let want = {}, worn = {}, start = {};   // place → { i, style }: what is chosen here, what the character wears, what it wore at first. person → a model
let body = {}, limits = {}, bodyStart = {};
let spot = {}, kind = {}, last = {};    // for each part: the piece in the middle, the kind shown, the last kind chosen
let failing = '', failTimer = 0;   // 'place i': what the game has just not put on, marked for a moment
let past = [];                  // to undo: { want, body, place, set, off: what was aside }
let under = {}, aside = {}, moving = new Set();   // the plain clothes under the others. The hat, the glasses and the mask while the head is worked on, and those on their way
let tryOn = false, aim = null, trial = null, aimTimer = 0, untried = new Set();   // the piece under the mouse, the one the character wears because of it, those the game did not show

const key = () => `${S.screen}.${part()[0]}`;
const mixed = (p, place) => p[0] === 'swimwear' && !['swimsuit', 'swim_bottoms', 'towel'].includes(place);   // of this place, only the swimwear is shown here
const shown = (p, place) => p[0] === 'swimwear' ? swimTab && (!mixed(p, place) || swims.has(place)) : place !== 'swimsuit' || !swimTab;
const placesOf = p => (p[1] || tabs?.find(t => t.id === p[0])?.parts || []).filter(place => place === 'person' || tabOf[place] && shown(p, place));
const fewOf = (p, place) => mixed(p, place) ? parts[place]?.swim || [] : null;   // their numbers. null: all of them
const wears = (p, place) => !!want[place] && (fewOf(p, place)?.includes(want[place].i) ?? true);
const partsOf = screen => SCREENS[screen].parts.filter(p => screen === 'body' || placesOf(p).length);
const part = () => partsOf(S.screen)[S.part] || partsOf(S.screen)[0] || SCREENS[S.screen].parts[0] || [];
const kindNow = () => tabOf[kind[key()]] ? kind[key()] : '';
const spotKey = () => key() + kindNow();
const hasStrip = () => !['identity', 'body', 'done'].includes(S.screen);
const usable = () => (S.shop ? SHOPS[S.shop] : Object.keys(SCREENS)).filter(k => k === 'identity' ? S.canIdentity : k === 'done' || (tabs ? partsOf(k).length : k !== 'face'));
const beside = n => { const l = usable(); return l[l.indexOf(S.screen) + n]; };
const onlyBrows = () => !!tabs && same(partsOf('beard').map(p => p[0]), ['brows']);
const nameOf = k => k === 'done' ? 'step_done' : k === 'beard' && onlyBrows() ? 'brows' : SCREENS[k].word || `cat_${k}`;

// ---- the models
const plain = text => text.normalize('NFD').replace(/\p{M}/gu, '').toLowerCase();   // andrés → andres
const folk = () => people.filter(p => (anyModel || p.sex === who.sex || p.model === worn.person) && (search ? plain(p.name).includes(plain(search)) : !anyModel || p.sex === filter));
const person = model => people.find(p => p.model === model);
function readPeople(d) {
  const n = { m: 0, f: 0, o: 0, a: 0 };
  people = d.models.map(([model, name, sex], i) => ({ model, sex, photo: !!d.photos?.[i], name: name || fill({ m: 'passer_by_m', f: 'passer_by_f' }[sex] || 'someone', ++n[sex]) }));
  anyModel = d.any !== false;
}

// ---- the list in the middle: the kinds, one after the other
const swapping = () => want.person !== worn.person;   // the lists of the model of before are not shown
const count = place => place === 'person' ? folk().length : !swapping() && parts[place]?.variants.length || 0;
const countIn = (p, place) => Math.min(count(place), fewOf(p, place)?.length ?? Infinity);
function kinds() {
  let from = 0;
  return (kindNow() ? [kindNow()] : placesOf(part())).map(place => { const r = { place, from, count: countIn(part(), place), few: fewOf(part(), place) }; from += r.count; return r; });
}
const total = l => l.reduce((n, x) => n + x.count, 0);
const at = (l, pos) => { const x = l.find(x => pos < x.from + x.count) || l.at(-1); return { place: x.place, i: x.few ? x.few[pos - x.from] ?? 1 : pos - x.from + 1 }; };
function position(l = kinds()) {
  const end = Math.max(0, total(l) - 1), o = spot[spotKey()];
  const find = (place, i) => { const x = l.find(x => x.place === place); return !x ? -1 : x.few ? (x.few.includes(i) ? x.from + x.few.indexOf(i) : -1) : i >= 1 && i <= x.count ? x.from + i - 1 : -1; };
  if (o && find(o.place, o.i) >= 0) return find(o.place, o.i);
  if (l[0]?.place === 'person') return Math.max(0, folk().findIndex(p => p.model === want.person));
  const recent = last[part()[0]], on = l.some(x => x.place === recent) && want[recent] ? recent : l.find(x => want[x.place])?.place, pos = on ? find(on, want[on].i) : -1;
  return pos >= 0 ? pos : Math.min(4, end >> 1);
}
const here = () => { const l = kinds(); return l.length ? at(l, position(l)) : { place: '', i: 0 }; };
const isOn = (place, i) => place === 'person' ? !!folk()[i - 1] && folk()[i - 1].model === want.person : want[place]?.i === i;
const blocked = (place, i) => { const k = parts[place]?.costs?.get(i); return k && worn[k.id]?.i === k.i ? k : null; };   // it would undress them, as long as they wear this
const isRefused = (place, i, style) => place === 'person' ? failed.has(folk()[i - 1]?.model) : !!parts[place] && (!!blocked(place, i) || parts[place].refused.has(`${i}`) || !!style && parts[place].refused.has(`${i}:${style}`));
const colorOf = place => parts[`${place}_color`] && `${place}_color`;
const styles = (place, i) => parts[place]?.variants[i - 1] || 0;
const styleOf = (place, i) => want[place]?.i === i ? want[place].style : 1;
const tattoo = place => parts[place]?.part && parts[place];
const pieceName = (place, i) => parts[place]?.names?.[i - 1] || '';
const label = (place, i) => place === 'person' ? folk()[i - 1]?.name || '' : `${tattoo(place) ? `${fill('part_' + tattoo(place).part)}, ${fill('side_' + tattoo(place).side)}` : fill(place)} ${num(i)}`;
// What is left once this part is taken off, or null if nothing can go. In "All", every kind of it. Nobody is ever naked.
function without() {
  const l = kindNow() || S.screen === 'tattoos' ? [here().place] : placesOf(part()), w = { ...want };
  let bottom = '', top = false;
  for (const x of l) {
    if (!want[x] || !parts[x] || !BOTTOMS.includes(x) && !parts[x].canBeNone) continue;
    if (BOTTOMS.includes(x)) bottom = x;
    top ||= TOPS.includes(x);
    delete w[x];
  }
  if (bottom && !BOTTOMS.some(x => w[x])) if (under.shorts && parts.shorts) w.shorts = { i: under.shorts, style: 1 }; else w[bottom] = want[bottom];
  if (top && under.bra && parts.bra && !TOPS.some(x => w[x])) w.bra = { i: under.bra, style: 1 };
  return [...new Set([...Object.keys(want), ...Object.keys(w)])].some(k => w[k]?.i !== want[k]?.i) ? w : null;
}

// ---- the colors: 16 names given to 16 real colors of the game. Any other goes to the nearest name, or to "Other colors"
const NAMED = { c_black: '#121212', c_dark_brown: '#3C2D23', c_brown: '#553D2C', c_light_brown: '#84694E', c_dark_blond: '#9D8860', c_blond: '#CCA07A', c_light_blond: '#E6D8CB', c_white: '#E5E5E5',
  c_grey: '#8E908C', c_auburn: '#702E23', c_red: '#BD5D1B', c_burgundy: '#6A1628', c_pink: '#F0ADB4', c_purple: '#8B56B6', c_blue: '#2570B7', c_turquoise: '#26A0A3' };
function lab(hex) {
  const [r, g, b] = [1, 3, 5].map(i => parseInt(hex.slice(i, i + 2), 16) / 255).map(v => v > .04045 ? ((v + .055) / 1.055) ** 2.4 : v / 12.92), f = t => t > .008856 ? Math.cbrt(t) : 7.787 * t + 16 / 116;
  const x = f((.4124 * r + .3576 * g + .1805 * b) / .95047), y = f(.2126 * r + .7152 * g + .0722 * b), z = f((.0193 * r + .1192 * g + .9505 * b) / 1.08883);
  return [116 * y - 16, 500 * (x - y), 200 * (y - z)];
}
const apart = (a, b) => Math.hypot((a[0] - b[0]) * .6, (a[1] - b[1]) * 1.6, (a[2] - b[2]) * 1.3);   // the color counts more than how light it is
const LABS = Object.entries(NAMED).map(([k, hex]) => [k, lab(hex)]);
const tint = (place, i) => parts[place]?.tints?.[i - 1] ? `#${parts[place].tints[i - 1].slice(0, 6)}` : '';
// { name: [{ i, hex, light }] }, dark to light. Every piece is in one of them.
function families(place) {
  const p = parts[place];
  if (p.families?.size === p.variants.length) return p.families.names;
  const names = Object.fromEntries([...LABS.map(x => [x[0], []]), ['c_other', []]]);
  p.variants.forEach((_, k) => {
    const hex = tint(place, k + 1);
    if (!hex) return names.c_other.push({ i: k + 1 });
    const a = lab(hex), [name, d] = LABS.map(([n, b]) => [n, apart(a, b)]).sort((x, y) => x[1] - y[1])[0];
    names[d > 24 ? 'c_other' : name].push({ i: k + 1, hex, light: a[0] });
  });
  for (const k in names) if (names[k].length) names[k].sort((a, b) => (a.light ?? 999) - (b.light ?? 999)); else delete names[k];
  p.families = { size: p.variants.length, names };
  return names;
}
const familyOf = (place, i) => Object.entries(families(place)).find(([, f]) => f.some(x => x.i === i))?.[0] || Object.keys(families(place))[0];
function nearest(place, name) {
  const f = families(place)[name], b = NAMED[name] && lab(NAMED[name]);
  return b ? f.slice().sort((x, y) => apart(lab(x.hex), b) - apart(lab(y.hex), b))[0] : f[0];
}

// ---- the photos. The game says which ones exist; they are asked one at a time, for what is on the screen, once it is still
const got = new Map();   // key → the image, '' if it did not come
let queue = [], fetching = false, painting = false;
function photoKey(place, i, style = styleOf(place, i)) {
  if (place === 'person') return folk()[i - 1]?.photo ? `person ${folk()[i - 1].model}` : '';
  const has = parts[place]?.photos?.[i - 1] || 0;   // one bit for each style
  return has ? `${place} ${i} ${has >> (style - 1) & 1 ? style : Math.log2(has & -has) + 1}` : '';
}
const photo = (place, i, style) => got.get(photoKey(place, i, style)) || '';
function wish(pieces) {
  queue = pieces.map(x => photoKey(...x)).filter(k => k && !got.has(k));
  fetchPhotos();
}
async function fetchPhotos() {
  if (fetching) return;
  fetching = true;
  while (queue.length) {
    const k = queue.shift(), [id, i, style] = k.split(' '), mine = turn, opened = visit;
    if (got.has(k)) continue;
    const r = await send('photo', id === 'person' ? { id, model: i } : { id, i: +i, style: +style });
    if (opened !== visit || mine !== turn && id !== 'person') continue;
    got.set(k, r?.image || '');
    if (got.size > KEPT) got.delete(got.keys().next().value);
    if (!painting) { painting = true; requestAnimationFrame(() => { painting = false; if (S) repaint(); }); }
  }
  fetching = false;
}
function repaint() {
  if (S.screen === 'done') return drawSummary();
  paintStrip();
  if (S.gallery) paintTiles();
  if ($$('[data-style]').some(b => !$('img', b) && photo(here().place, here().i, +b.dataset.style))) drawSide();
}
const image = src => `<img src="${esc(src)}" alt="">`;
function card(place, i) {
  const name = place === 'person', text = name ? folk()[i - 1]?.name || '' : num(i), hex = tint(place, i);
  return `<div class="card ${hex ? 'color' : ''}" ${hex ? `style="background:linear-gradient(165deg,${hex},color-mix(in srgb,${hex},#000 45%))"` : ''}>${icon(ICON_OF[place] || part()[2])}${name ? '' : `<small>${T(tattoo(place) ? `part_${tattoo(place).part}` : place)}</small>`}<b class="${name ? 'name' : text.length > 3 ? 'long' : ''}">${esc(text)}</b></div>`;
}
const cover = (place, i) => { const p = photo(place, i); return p ? image(p) : card(place, i); };
const coverState = (place, i) => `${place} ${i} ${photo(place, i) && photoKey(place, i)}`;

// ---- what goes to the game: one change at a time. A first choice goes at once; in a fast gesture, only the last one, 150 ms after
let before = null, hub = '', held = null, timer = 0, running = false, special = null;
const whole = () => ({ ...want, ...aside });   // with what is only aside for a moment
const bare = w => { for (const k in aside) delete w[k]; return w; };
const snapshot = () => ({ want: whole(), body: { ...body } });
function settle() {
  clearTimeout(timer);
  timer = 0;
  if (before && !same(before.want, whole())) past.push(before);
  before = null;
  marks();
  run();
}
let chosen = 0;
function later() { const now = performance.now(), alone = !timer && !running && now - chosen > 300; chosen = now; clearTimeout(timer); timer = setTimeout(settle, alone ? 0 : 150); }
// A fast gesture always starts again from what was there: the pieces passed on the way are not kept.
// In "All", a piece of another kind replaces the one in the middle. In one kind, it is added to the others.
function choose(place, i, style, keep) {
  if (place === 'person') {
    if (isRefused(place, i)) return say(fill('model_failed'));
    want.person = folk()[i - 1].model;
    S.picked = true;
    return later();
  }
  if (before) want = bare({ ...before.want }); else { before = snapshot(); hub = here().place; }
  const k = i && blocked(place, i);
  if (k) say(`${fill('does_not_fit')} ${fill('you_keep', label(k.id, k.i))}`);
  else if (i && isRefused(place, i, style || 1)) say(fill('refused_one'));
  else {
    if (!keep && i && place !== hub && !kindNow() && want[hub] && (BOTTOMS.includes(hub) || parts[hub]?.canBeNone)) delete want[hub];
    if (i && part()[0] === 'swimwear' && BOTTOMS.includes(place)) for (const b of BOTTOMS) delete want[b];   // not under the pants
    if (i) want[place] = { i, style: style || 1 }; else delete want[place];
    if (i && !keep) last[part()[0]] = place;
  }
  later();
}
function nextJob() {
  if (timer) return null;
  if (swapping()) return { id: 'person', model: want.person, sex: who.sex };
  if (reading) return null;
  const on = Object.keys(want).filter(k => k !== 'person' && !same(want[k], worn[k])).sort((a, b) => (b === 'head') - (a === 'head'))[0];
  const off = Object.keys(worn).find(k => !want[k]);   // after the others: the pants come off once the shorts are on
  if (trial && (on || off || special || !aim || aim.id !== trial.id || aim.i !== trial.i)) {
    if (!special && on === trial.id && same(want[on], { i: trial.i, style: trial.style })) return { id: on, ...want[on], kept: true };
    return { id: trial.id, i: worn[trial.id]?.i || 0, style: worn[trial.id]?.style || 1, set: 'try', side: 'from', back: true };
  }
  if (special) { const j = special; special = null; return j; }
  if (on) return { id: on, ...want[on] };
  if (off) return { id: off, i: 0, style: 1 };
  return aim && !trial && !untried.has(`${aim.id} ${aim.i}`) ? { ...aim, try: true } : null;
}
async function run() {
  if (running || !S) return;
  running = true;
  const opened = visit;
  for (let job; (job = nextJob());) {
    const entry = moving.has(job.id) ? null : past.at(-1);
    busy();
    let r = await send(job.kept ? 'kept' : 'wear', job);
    if (opened !== visit) return;
    if (r?.busy) { if (job.set && !job.back) special = job; await pause(200); if (opened !== visit) return; }   // the game is still at something else
    else if (job.id === 'person') changed(job.model, r);
    else if (job.try) { if (r?.ok) trial = { ...job, r }; else untried.add(`${job.id} ${job.i}`); }
    else if (job.kept) { r = { ...trial?.r, ok: true, set: r?.set }; trial = null; applied(job, r, entry); }
    else if (job.back) { trial = null; if (!r?.ok) { reading = true; askLists(); } }   // not sure of what is worn: everything is read again
    else { applied(job, r, entry); moving.delete(job.id); }
  }
  running = false;
  busy();
}
function forget() {   // another model: other clothes, other lists
  turn++;
  under = {}; aside = {}; moving.clear(); aim = null; trial = null; untried.clear();
  parts = {}; start = {}; past = []; spot = {}; last = {}; special = null; before = null;
  worn = { person: worn.person }; want = { person: want.person };
  for (const k of got.keys()) if (!k.startsWith('person ')) got.delete(k);
}
function changed(model, r) {
  if (worn.person === model) return;   // its tabs have arrived before this answer
  if (r?.ok) { worn.person = model; reading = true; tabs = null; tabOf = {}; forget(); askLists(); }
  else {
    failed.add(model);
    if (want.person === model) want.person = worn.person;
    spot = {};
    say(r?.text || fill('game_no_answer'));
  }
  refresh();
}
// Other places changed with a choice: a head comes with its eyes, its teeth and its hair.
function also(changes, all) {
  for (const a of list(changes)) {
    const free = same(want[a.id], worn[a.id]), p = parts[a.id];
    if (p && a.to.i) {
      while (p.variants.length < a.to.i) { p.variants.push(1); p.tints?.push(a.tint || false); }
      p.variants[a.to.i - 1] = Math.max(p.variants[a.to.i - 1], a.styles || 1);
    }
    if (a.to.i) worn[a.id] = { i: a.to.i, style: a.to.style }; else delete worn[a.id];
    if (free || all) { if (a.to.i) want[a.id] = { ...worn[a.id] }; else delete want[a.id]; }
  }
}
// What left for another piece: "Replaces: Shorts 4".
const left = changes => list(changes).filter(a => a.from.i && !a.to.i).map(a => label(a.id, a.from.i)).join(', ');
const replaced = changes => { const names = left(changes); return names && fill('replaces', names); };
// The game took a piece back after it said yes: the page shows what is really worn. A newer choice stays.
function undone(d) {
  if (trial && d.id === trial.id) { untried.add(`${trial.id} ${trial.i}`); d = { ...d, text: null, refused: null }; }   // only a look: nothing to say
  const others = replaced(list(d.also).filter(a => a.id !== d.id));
  also(d.also);
  if (d.refused) parts[d.id]?.refused.add(`${d.refused}`);
  const all = whole();
  if (past.length && !before && [...new Set([...Object.keys(past.at(-1).want), ...Object.keys(all)])].every(k => k === 'person' || same(past.at(-1).want[k], all[k])) && same(past.at(-1).body, body)) past.pop();
  const on = worn[d.id];
  if (d.text) say(`${d.text}${on ? ` ${fill('you_keep', label(d.id, on.i))}` : ''}`); else say(others);
  refresh(!timer && !running);   // the middle goes back to it, unless they are already choosing
  if (hasStrip()) drawStrip();
}
function applied(job, r, entry) {
  if (r?.ok) {
    if (job.i) worn[job.id] = { i: job.i, style: job.style }; else delete worn[job.id];
    also(r.also, !!job.set);
    if (!job.set) say(replaced(r.also));
    if (r.set && entry) Object.assign(entry, { set: r.set, place: job.id, off: Object.keys(aside).join() });
    if (r.also) refresh();
    return;
  }
  if (r?.refused) parts[job.id]?.refused.add(`${r.refused}`);
  if (r?.keep && parts[job.id]) (parts[job.id].costs ??= new Map()).set(job.i, r.keep);
  // Nothing has changed on the character: the choice goes back to what it was.
  if (entry && past.at(-1) === entry && !before && !job.set) { past.pop(); want = bare({ ...entry.want, person: want.person }); }
  for (const k of job.set ? new Set([...Object.keys(want), ...Object.keys(worn)]) : [job.id]) if (worn[k]) want[k] = worn[k]; else delete want[k];
  if (before) { if (worn[job.id]) before.want[job.id] = worn[job.id]; else delete before.want[job.id]; }
  const on = job.i && worn[job.id], color = job.id.endsWith('_color');
  const kept = r?.keep ? label(r.keep.id, r.keep.i) : on && !color ? label(job.id, on.i) : '';   // keep: what it would have taken off
  say(`${r?.text || fill('game_no_answer')}${kept ? ` ${fill('you_keep', kept)}` : ''}`);
  failing = `${job.id} ${job.i}`;
  clearTimeout(failTimer);
  failTimer = setTimeout(() => { failing = ''; if (S && hasStrip()) { paintStrip(); if (S.gallery) paintTiles(); } }, 2500);
  refresh();
}
function undo() {
  if (before) { clearTimeout(timer); timer = 0; want = bare({ ...before.want, person: want.person }); before = null; run(); return refresh(true); }
  const e = past.pop();
  if (!e) return;
  if (e.set && !running && e.off === Object.keys(aside).join()) special = { id: e.place, i: e.want[e.place]?.i || 0, style: e.want[e.place]?.style || 1, set: e.set, side: 'from' };
  want = bare({ ...e.want, person: want.person });
  shape(e.body);
  refresh(true);
  run();
}
function reset() {
  const was = snapshot(), zone = part()[0];
  if (S.screen === 'body') shape(Object.fromEntries(['fat', 'muscle'].map(k => [`${zone}_${k}`, bodyStart[`${zone}_${k}`] || 0])));
  else for (const place of placesOf(part())) for (const k of [place, colorOf(place)]) if (parts[k]) { if (start[k]) want[k] = { ...start[k] }; else delete want[k]; }
  if (!same(was, snapshot())) past.push(was);
  refresh(true);
  run();
}

// The hat, the glasses and the mask go away while the head is worked on, and come back after: they are always part of what is kept.
function headwear(off = !!S && BARE.includes(S.screen)) {
  if (reading || !tabs || !off === !Object.keys(aside).length && !off) return;
  if (timer) settle();
  const l = off ? HEADWEAR.filter(k => want[k] && parts[k]?.canBeNone) : Object.keys(aside);
  if (!l.length) return;
  for (const k of l) { moving.add(k); if (off) { aside[k] = want[k]; delete want[k]; } else want[k] = aside[k]; }
  if (!off) aside = {};
  order('aside', { pieces: aside });
  run();
}

// One order of each name on its way, whatever the mouse does. The last one always arrives.
const lanes = {};
async function order(name, d, lane = name) {
  const l = lanes[lane] ||= {};
  l.next = d;
  if (l.busy) return;
  l.busy = true;
  while (l.next) { const x = l.next; l.next = null; await send(name, x); }
  l.busy = false;
}
function shape(values) {
  for (const id in values) if (values[id] !== body[id]) { body[id] = values[id]; order('build', { id, value: body[id] }, id); }
}

// ---- what the game says
// The lists come all together: every tab, every piece, what is worn. No screen asks for its own, so none can open empty.
// Lost, or not ready: asked again each second as long as the screen is open. The page says that they are coming, never 0.
let asking = 0;
function askLists() {
  clearTimeout(asking);
  if (!S || !reading) return;
  asking = setTimeout(async () => {
    if (!S || !reading) return;
    const opened = visit, r = await Promise.race([send('lists'), pause(5000)]);   // 5 seconds: lost too
    if (!S || opened !== visit || !reading) return;
    if (r?.rubrics) gotTabs(r); else askLists();
  }, 1000);
}
function gotTabs(d) {
  if (want.person === worn.person) want.person = d.model;
  worn.person = d.model;
  forget();
  for (const x of list(d.sliders)) { limits[x.id] = [x.min, x.max]; body[x.id] ??= x.value; bodyStart[x.id] ??= x.value; }
  reading = !!d.reading;
  tabs = reading ? null : list(d.rubrics);
  tabOf = {}; under = d.under && !Array.isArray(d.under) ? d.under : {}; tryOn = d.try === true;
  for (const t of tabs || []) for (const place of t.parts || []) tabOf[place] = t.id;
  swimTab = d.swimwear === true;
  swims = new Set((tabs || []).flatMap(t => list(t.swim)));
  for (const p of list(d.parts)) {
    parts[p.id] = { ...p, variants: list(p.variants), swim: list(p.swim), refused: new Set(list(p.refused).map(String)) };
    if (p.current) for (const l of [worn, want, start]) l[p.id] ??= { i: p.current, style: p.style || 1 };
  }
  if (tabs && d.aside && !Array.isArray(d.aside)) for (const k in d.aside) if (parts[k] && !want[k]) { aside[k] = d.aside[k]; start[k] ??= d.aside[k]; }
  if (!S) return;
  if (['identity', 'model'].includes(S.screen)) { $('.steps').innerHTML = steps(); fit(); refresh(); }   // the field being written stays
  else { if (!usable().includes(S.screen)) Object.assign(S, { screen: S.shop ? usable()[0] : 'body', part: 0, gallery: false }); draw(); }
  askLists();
  headwear();
  run();
}
async function open(d, screen) {
  visit++;
  CAMERAS = d.cameras;
  S = { screen, part: 0, gallery: false, first: d.first === true, test: d.test === true, shop: d.shop, name: d.name || '', canIdentity: d.canIdentity === true };
  clearTimeout(timer);
  timer = 0; running = false; queue = []; body = {}; limits = {}; bodyStart = {}; kind = {}; search = ''; failed = new Set(); people = [];
  angle = goal = 0; cam = null; view = '';
  tabs = null; tabOf = {}; reading = true;
  worn = { person: d.model }; want = { person: d.model };
  forget();
  const [day, month, year] = (d.identity?.dateofbirth || '').split('/');
  who = { firstname: d.identity?.firstname || '', lastname: d.identity?.lastname || '', day: day || '', month: month || '', year: year || '', sex: d.identity?.sex || ({ m: 'm', f: 'f' })[d.sex] || '' };
  draw();
  askLists();
  const mine = visit;
  let r;
  do {   // the models, asked again until they come
    r = await Promise.race([send('rubric', { id: 'person' }), pause(5000)]);
    if (!r?.models) await pause(1000);
    if (mine !== visit) return;
  } while (!r?.models);
  readPeople(r);
  worn.person ||= r.current; want.person ||= r.current;
  const sex = person(want.person)?.sex;
  if (!who.sex) setSex(sex === 'f' ? 'f' : 'm', true);
  filter = sex || who.sex;
  refresh();
  drawSide();
}
function close() {
  if (!S) return;
  S = null;
  visit++;
  clearTimeout(timer); clearTimeout(aimTimer); clearTimeout(hush); clearTimeout(failTimer); clearTimeout(asking);
  failing = '';
  timer = 0; running = false; people = []; who = {}; queue = [];
  got.clear(); cells.clear();
  root.className = '';
  $('#page').textContent = '';
  $('#message').className = '';
}

// ---- the page
let hush;
function say(text) {
  if (!text) return;
  $('#message').textContent = text;
  $('#message').className = 'on';
  clearTimeout(hush);
  hush = setTimeout(() => { $('#message').className = ''; }, 4500);
}
const toolbar = (off = true) => `<div class="tools"><button data-random>${icon('dice')}${T('random')}</button>${off ? `<button data-off>${icon('nothing')}${T('take_off')}</button>` : ''}<button data-undo>${icon('undo')}${T('undo')}</button><button data-reset>${icon('reset')}${T('reset')}</button></div>`;
function steps() {
  const l = usable(), button = (k, word, cls, n = '') => `<button class="t ${cls}" data-screen="${k}">${n}${T(word)}</button>`, on = k => k === S.screen ? 'on' : '';
  if (S.shop) return l.map(k => button(k, k === 'beard' && !onlyBrows() ? 'cat_beard' : nameOf(k), `alone ${on(k)}`)).join('');
  const all = STEPS.map((word, n) => [word, n, l.filter(k => SCREENS[k].step === n)]).filter(x => x[2].length), now = SCREENS[S.screen].step;
  const mine = (all.find(x => x[1] === now) || [, , []])[2];
  return all.map(([word, step, its], n) => button(its[0], word, step === now ? 'on' : '', `<b>${n + 1}</b>`)).join('')
    + (mine.length > 1 ? `<span class="tabs">${mine.map(k => button(k, nameOf(k), `tab ${on(k)}`)).join('')}</span>` : '');
}
// Drawn: no font of the page has these arrows.
const ARROWS = { across: '<svg class="arrows" viewBox="0 0 44 18"><path d="M19 9H2M8 4 2 9l6 5M25 9h17M36 4l6 5-6 5"/></svg>', along: '<svg class="arrows" viewBox="0 0 28 18"><path d="M7 16V2M2 8l5-6 5 6M21 2v14M16 10l5 6 5-6"/></svg>' };
const keys = (l, word, cls = '') => `<span class="${cls}">${l.map(x => `<kbd class="m-key">${ARROWS[x] || esc(x)}</kbd>`).join('')}${T(word)}</span>`;
const atEnd = () => !!S.shop || S.screen === 'done', lastWord = () => S.test ? 'end_test' : S.first ? 'create' : 'save';
function heading() {
  const k = S.screen;
  if (S.shop) return [`shop_${S.shop}`, 'shop_help', S.shop === 'hair' ? 'scissors' : 'tshirt'];
  if (k === 'model') return ['cat_person', S.first && !S.canIdentity ? 'first_look' : 'about_person', 'person'];
  return k === 'beard' && onlyBrows() ? ['brows', '', 'brows'] : [k === 'done' ? 'step_done' : `cat_${k}`, `about_${k}`, SCREENS[k].icon];
}
function draw() {
  if (held) { held.late = true; return; }   // not under the mouse: once it lets go
  const k = S.screen, strip = hasStrip(), [title, about, pic] = heading(), l = partsOf(k), step = Math.min(8, 40 / Math.max(1, l.length - 1)), blank = k === 'identity' || k === 'done';
  S.part = clamp(S.part, 0, Math.max(0, l.length - 1));
  root.className = `open ${k} ${strip ? '' : 'no-strip'} ${S.gallery && strip ? 'gallery-open' : ''}`;
  const names = l.map((p, n) => `<button class="t" style="--y:${19 + n * step}" data-part="${n}">${T(p[0])}${k === 'body' ? '' : '<small></small>'}</button>`).join('');
  const note = S.test ? 'only_a_test' : S.first ? 'new_character' : '';
  $('#page').innerHTML = `<svg class="line"><polyline/></svg><b class="m-dot tip"></b>
<header class="head"><i class="m-square">${icon(pic)}</i><div><h1 class="m-title">${T(title)}</h1><p class="m-sub">${about ? T(about) : ''}</p></div></header>
<nav class="steps">${steps()}</nav><div class="end"><button class="m-button next" data-go ${atEnd() ? '' : 'data-next'}><span>${atEnd() ? '' : T('next_to', fill(nameOf(beside(1) || 'done')))}</span>${icon(atEnd() ? 'check' : 'arrow')}</button></div>
${k === 'identity' ? form() : k === 'done' ? '<div id="summary"></div>' : k === 'model' ? '' : `<div class="parts">${names}</div>`}<div id="side"></div>
${strip ? `<div class="strip"></div><div class="rail"><div class="keys m-help" data-here>${keys(['across', fill('key_wheel')], 'browse')}</div><div class="bar"><button class="number" title="${T('type_number')}"></button><div class="track"><i></i></div><span id="total"></span></div><button class="all" data-gallery>${icon('grid')}${T('see_all')}<kbd class="m-key">G</kbd></button></div>` : ''}
<footer class="foot"><div>${blank ? '' : `<span class="t name">${esc(S.name)}</span>`}${note && (!blank || S.test) ? `<span class="note">${T(note)}</span>` : ''}${S.first || S.shop ? '' : `<button class="quit" data-quit>${T('quit')}</button>`}</div><div class="keys m-help">${l.length < 2 ? '' : keys(['along'], 'body_part')}${strip ? keys(['0–9'], 'type_number') : ''}${keys([fill('key_drag')], 'turn')}${k === 'done' ? '' : keys([fill('key_wheel')], 'zoom', 'far')}${keys([fill('key_esc')], S.shop || !S.first && !beside(-1) ? 'quit' : 'back')}</div></footer>`;
  cells.clear();
  hovered = null;
  if (strip) { drawStrip(true); if (S.gallery) openGallery(); }
  if (k === 'done') drawSummary();
  drawSide(); marks(); busy(); fit(); turnTo(part());
}
// Something has changed: what is chosen, or a list has arrived. back: the strip comes back to what is worn.
function refresh(back) {
  if (!S) return;
  if (back) spot = {};
  if (S.screen === 'done') drawSummary();
  if (hasStrip()) { drawStrip(true); if (S.gallery) openGallery(); }
  if (document.activeElement?.id !== 'search') drawSide();
  marks(); busy();
  follow(50);
}
function fit() {   // the two lines above keep one size on every screen: only the language or a narrow screen makes them smaller
  const n = $('.steps'), t = $('.steps .tabs'), v = vh(), h = $('.head h1'), free = innerWidth - 91 * v;
  for (const [e, name, size] of [[n, '--nav', 2.4], [t, '--tabs', 2.05]]) {
    if (!e) continue;
    n.style.setProperty(name, `${size}vh`);
    n.style.setProperty(name, `${Math.max(1.7, Math.min(size, size * free / e.offsetWidth))}vh`);
  }
  for (let size = 3.3; n && h && size >= 2.2; size -= .1) {   // a long title gives way
    const a = h.getBoundingClientRect();
    if ([n, t].every(e => { const b = e?.getBoundingClientRect(); return !b || b.left > a.right + 2 * v || a.left > b.right + 2 * v; })) break;
    h.style.fontSize = `${size}vh`;
  }
  // A long name of a part stays on the screen when it is the big one.
  const room = $('.parts')?.clientWidth - 3.4 * v;
  for (const b of $$('.parts button')) b.style.setProperty('--big', `${Math.min(4.6, room / (b.offsetWidth / parseFloat(getComputedStyle(b).fontSize)) / v)}vh`);
}
function marks() {
  if (!S) return;
  const l = partsOf(S.screen), u = $('[data-undo]'), off = $('[data-off]');
  $$('[data-part]').forEach((b, k) => {
    if (!l[k]) return;
    const n = placesOf(l[k]).reduce((a, x) => a + countIn(l[k], x), 0);
    b.classList.toggle('on', k === S.part);
    b.classList.toggle('worn', S.screen === 'body' ? ['fat', 'muscle'].some(x => body[`${l[k][0]}_${x}`]) : placesOf(l[k]).some(x => wears(l[k], x)));
    if ($('small', b)) $('small', b).textContent = n ? num(n) : '';
  });
  if (u) u.disabled = !past.length && !before;
  if (off) off.disabled = !without();
}
function busy() {   // the last button waits for the character to be whole
  const b = $('[data-go]');
  if (!b) return;
  b.disabled = !!(S.busy || atEnd() && (running || reading || trial));
  if (atEnd()) $('span', b).textContent = fill(S.busy ? 'saving' : lastWord());
}

// ---- the strip: only the cells on the screen exist
// A cell is there whole or not at all: it fades before the edge of the screen. EDGE: what stays free there, in vh.
const cells = new Map(), EDGE = 1, sizeOf = a => a ? Math.max(.74, 1 - a * .055) : 1.38, placeOf = a => a ? NEAR + (a - 1) * STEP : 0;
const lastPlace = a => innerWidth / vh() / 2 - EDGE - 8 * sizeOf(a);   // where a cell of this size still fits
function around() { let a = 1; while (placeOf(a + 1) <= lastPlace(a + 1)) a++; return a; }
let calm;
function paintStrip() {
  const box = $('.strip');
  if (!box) return;
  const l = kinds(), n = total(l), p = position(l), far = around(), shown = spotKey() + filter + search;
  if (box.shown !== shown) { box.shown = shown; cells.forEach(b => b.remove()); cells.clear(); }
  for (const [k, b] of cells) if (Math.abs(k - p) > far + 1 || k >= n) { b.remove(); cells.delete(k); }
  // One more on each side, not seen: it comes and leaves with the others, without crossing the edge.
  for (let k = Math.max(0, p - far - 1); k <= Math.min(n - 1, p + far + 1); k++) {
    const o = at(l, k), d = k - p, a = Math.abs(d), state = coverState(o.place, o.i);
    let b = cells.get(k);
    if (!b) { b = document.createElement('button'); b.className = 'cell new'; b.dataset.pos = k; cells.set(k, b); box.append(b); }
    if (b.state !== state) { b.innerHTML = cover(o.place, o.i); b.state = state; b.setAttribute('aria-label', label(o.place, o.i)); }
    b.style.cssText = `--x:${Math.sign(d) * (a > far ? Math.min(placeOf(a), lastPlace(a)) : placeOf(a))};--e:${sizeOf(a)};--o:${a > far ? 0 : Math.max(.3, 1 - Math.max(0, a - 2) * .2)}`;
    b.inert = a > far;
    b.classList.toggle('on', !a && isOn(o.place, o.i));
    b.classList.toggle('refused', isRefused(o.place, o.i));
    b.classList.toggle('failed', failing === `${o.place} ${o.i}` && !isRefused(o.place, o.i));
    if (b.classList.contains('new')) { b.offsetWidth; b.classList.remove('new'); }
  }
  const o = n ? at(l, p) : null, field = $('button.number'), track = $('.track'), edges = l.slice(1).filter(x => x.from && x.from < n).map(x => x.from / n * 100);
  if (field) field.textContent = !o ? '' : o.place === 'person' ? label('person', o.i) : !want[o.place] && !isRefused(o.place, o.i) ? fill('none') : l.length > 1 ? label(o.place, o.i) : fill('number', num(o.i));
  $('#total').textContent = n ? num(n) : '';
  track.style.setProperty('--p', `${n > 1 ? 2.9 + p / (n - 1) * 94.2 : 50}%`);
  track.style.setProperty('--kinds', edges.length ? `linear-gradient(${toward()}deg,${edges.map(x => `#34343b ${x - .4}%,transparent 0 ${x + .4}%,#34343b 0`).join(',')})` : '#34343b');
}
function inPlace() {   // another size of the screen: every cell is at its place at once, it does not slide there
  cells.forEach(b => b.classList.add('new'));
  $('.strip').offsetWidth;
  cells.forEach(b => b.classList.remove('new'));
}
function drawStrip(now) {
  paintStrip();
  clearTimeout(calm);
  calm = setTimeout(() => {   // the photos, once it has stopped: the middle first, then 2 more than what is seen on each side
    if (!S || S.gallery || !hasStrip()) return;
    const l = kinds(), n = total(l), p = position(l), pieces = [];
    for (let a = 0; n && a <= around() + 2; a++) for (const k of a ? [p + a, p - a] : [p]) if (k >= 0 && k < n) pieces.push([at(l, k).place, at(l, k).i]);
    const [place, i] = pieces[0] || [];
    if (styles(place, i) > 1) for (let s = 1; s <= styles(place, i); s++) pieces.push([place, i, s]);
    wish(pieces);
  }, now ? 0 : 120);
}
function go(pos) {
  const l = kinds(), n = total(l);
  if (!n) return;
  const from = here(), o = at(l, clamp(pos, 0, n - 1));
  if (o.place === from.place && o.i === from.i && isOn(o.place, o.i)) return;
  choose(o.place, o.i);
  spot[spotKey()] = o;
  drawStrip();
  if (S.gallery) scrollGallery();
  const state = sideState();
  if (state !== drawSide.state) drawSide();
  marks();
}

// ---- on the right
const toward = () => way < 0 ? 270 : 90;
function sliders() {
  return ['fat', 'muscle'].map(k => {
    const id = `${part()[0]}_${k}`, [min, max] = limits[id] || [-50, 100], v = body[id] || 0, f = x => (x - min) / (max - min) * 100;
    return `<div class="slider"><div class="title"><h2 class="t">${T(k)}</h2><b>${v > 0 ? '+' : ''}${v}</b></div><div class="rule" data-body="${id}" style="--p:${f(v)}%;--z:${f(0)}%"><u style="inset-inline-start:${Math.min(f(0), f(v))}%;width:${Math.abs(f(v) - f(0))}%"></u><s></s><i></i></div></div>`;
  }).join('');
}
function models() {
  const p = folk()[here().i - 1], words = anyModel ? Object.entries(FILTERS).map(([k, word]) => `<button class="t ${k === filter && !search ? 'on' : ''}" data-filter="${k}">${T(word)}</button>`).join('') : '';
  return `<div class="title"><h2 class="t">${esc(p?.name)}</h2></div>${words && `<div class="words">${words}</div>`}<label class="search">${icon('glass')}<input id="search" placeholder="${T('search')}" value="${esc(search)}" maxlength="40"></label>${p || !people.length ? '' : `<p class="empty">${T('nobody')}</p>`}<div class="tools"><button data-random>${icon('dice')}${T('random')}</button></div>`;
}
function colors(place) {
  const g = families(place), i = want[place]?.i || 0, f = familyOf(place, i), k = Math.max(0, g[f].findIndex(x => x.i === i)), names = Object.keys(g), half = names.length > 9 ? Math.ceil(names.length / 2) : 99;
  const row = l => l.length ? `<div class="fan">${l.map(x => `<button class="${x === f && i ? 'on' : ''} ${x === 'c_other' ? 'others' : ''}" style="--c:${NAMED[x] || '#777'}" data-family="${x}" aria-label="${T(x)}"></button>`).join('')}</div>` : '';
  const band = g[f].map((x, j) => `${x.hex || '#55555e'} ${j / g[f].length * 100}% ${(j + 1) / g[f].length * 100}%`).join(',');
  return `<div class="title"><h2 class="t">${T(place)}</h2><span id="tint">${names.length > 1 ? T(f) : i ? T('shade_of', num(k + 1), num(g[f].length)) : ''}</span></div>${names.length > 1 ? row(names.slice(0, half)) + row(names.slice(half)) : ''}${g[f].length > 1 ? `<div class="shades" data-place="${place}" style="--p:${k / (g[f].length - 1) * 98 + 1}%;--n:linear-gradient(${toward()}deg,${band})"><i></i></div>` : ''}`;
}
function looks(o) {
  const n = styles(o.place, o.i), now = styleOf(o.place, o.i), t = tattoo(o.place), rows = n > 8 ? [0, Math.ceil(n / 2)] : [0];
  const own = s => photoKey(o.place, o.i, s) === `${o.place} ${o.i} ${s}` && photo(o.place, o.i, s), some = n > 1 && !!own(1);
  const b = s => `<button class="${s === now ? 'on' : ''} ${isRefused(o.place, o.i, s) ? 'refused' : ''}" data-style="${s}" aria-label="${T('style_of', s, n)}">${some && own(s) ? image(own(s)) : `<b>${s}</b>`}</button>`;
  const note = n > 1 ? T('style_of', num(now), num(n)) : t ? T(`side_${t.side}`) : esc(pieceName(o.place, o.i));
  return `<div class="title"><h2 class="t">${T(t ? `part_${t.part}` : o.place)}</h2><span>${note}</span></div>${n > 1 ? rows.map((r, k) => `<div class="fan styles ${some ? 'photos' : ''}">${Array.from({ length: (rows[k + 1] ?? n) - r }, (_, j) => b(r + j + 1)).join('')}</div>`).join('') : ''}`;
}
const sideState = () => { const o = here(), n = styles(o.place, o.i); return `${o.place} ${!!want[o.place]} ${o.place === 'person' || n > 1 || pieceName(o.place, o.i) ? o.i : ''}`; };
function drawSide() {
  const d = $('#side'), k = S.screen, o = here(), put = html => { d.innerHTML = `<aside class="side">${html}</aside>`; marks(); };
  if (!d || k === 'identity' || k === 'done') return;
  if (held && d.contains(held)) { held.late = true; return; }
  drawSide.state = sideState();
  if (k === 'body') return put(sliders() + toolbar(false));
  if (k === 'model') return put(models());
  if (!parts[o.place] || swapping()) return put(reading || !tabs || swapping() ? `<p class="empty">${T(swapping() ? 'model_loading' : 'still_loading')}</p>` : '');
  const c = colorOf(o.place), t = tattoo(o.place), title = !kindNow() ? part()[0] : t ? `part_${t.part}` : o.place;
  const top = !want[o.place] ? `<div class="title"><h2 class="t">${T(title)}</h2><span>${T('none')}</span></div>` : c ? colors(c) : looks(o);
  put(top + kindWords() + toolbar(BOTTOMS.includes(o.place) || !!parts[o.place].canBeNone));
}
function kindWords() {
  const l = placesOf(part()), g = kindNow(), word = (text, x, on, has) => `<button class="t ${on ? 'on' : ''} ${has ? 'worn' : ''}" data-kind="${x}">${T(text)}</button>`;
  if (l.length < 2) return '';
  if (S.screen !== 'tattoos') return `<div class="words">${word('all', '', !g)}${l.map(x => word(x, x, g === x, wears(part(), x))).join('')}</div>`;
  // Tattoos: the place, then the side. Only the sides that exist.
  const all = l.filter(tattoo).map(id => ({ place: id, part: tattoo(id).part, side: tattoo(id).side })), now = all.find(x => x.place === g), sides = now ? all.filter(x => x.part === now.part) : [];
  return `<div class="words">${word('all', '', !g)}${[...new Set(all.map(x => x.part))].map(z => { const m = all.filter(x => x.part === z); return word(`part_${z}`, m[0].place, now?.part === z, m.some(x => want[x.place])); }).join('')}</div>${sides.length > 1 ? `<div class="words">${sides.map(x => word(`side_${x.side}`, x.place, x === now, want[x.place])).join('')}</div>` : ''}`;
}

// ---- all of them: 3 on a line, only the lines on the screen exist
function openGallery() {
  const old = $('.gallery'), a = document.createElement('aside'), shown = spotKey() + filter + search + total(kinds());
  if (old?.shown === shown) { const w = $('.words', old); if (w) w.outerHTML = kindWords().replace(/(<\/div>)<div.*/s, '$1'); return drawTiles(); }
  a.shown = shown;
  a.className = `gallery ${old ? '' : 'enter'}`;
  a.innerHTML = `<div class="title"><h2 class="t">${T(S.screen === 'model' ? FILTERS[filter] : part()[0])}</h2><button data-gallery>${T('close')}<kbd class="m-key">G</kbd></button></div>${S.screen === 'model' ? '' : kindWords()}<div class="grid"><div></div></div>`;
  if (old) old.replaceWith(a); else $('#page').append(a);
  const g = $('.grid');
  g.onscroll = () => { if (!g.waits) { g.waits = true; requestAnimationFrame(() => { g.waits = false; if (S?.gallery) drawTiles(); }); } };
  scrollGallery(true);
}
function scrollGallery(middle) {
  const g = $('.grid'), v = vh(), y = Math.floor(position() / 3) * LINE * v;
  g.firstElementChild.style.height = `${Math.ceil(total(kinds()) / 3) * LINE + 6}vh`;
  if (middle || y < g.scrollTop || y + LINE * v > g.scrollTop + g.clientHeight) g.scrollTop = y - g.clientHeight / 2 + LINE / 2 * v;
  drawTiles();
}
let calmTiles;
function paintTiles() {   // returns the pieces on the screen
  const g = $('.grid'), seen = [];
  if (!g) return seen;
  const d = g.firstElementChild, v = vh(), l = kinds(), p = position(l), from = Math.max(0, Math.floor(g.scrollTop / v / LINE) - 1) * 3, to = Math.min(total(l), (Math.ceil((g.scrollTop + g.clientHeight) / v / LINE) + 1) * 3);
  const there = new Map($$('.tile', d).map(b => [+b.dataset.pos, b]));
  for (const [k, b] of there) if (k < from || k >= to) b.remove();
  for (let k = from; k < to; k++) {
    const o = at(l, k), state = coverState(o.place, o.i);
    let b = there.get(k);
    seen.push([o.place, o.i]);
    if (!b) { b = document.createElement('button'); b.className = 'tile'; b.dataset.pos = k; b.style.cssText = `--c:${k % 3};--l:${Math.floor(k / 3)}`; d.append(b); }
    if (b.state !== state) { b.state = state; b.innerHTML = `${cover(o.place, o.i)}<em>${o.place === 'person' ? esc(label('person', o.i)) : num(o.i)}</em>`; }
    b.classList.toggle('on', k === p && isOn(o.place, o.i));
    b.classList.toggle('refused', isRefused(o.place, o.i));
    b.classList.toggle('failed', failing === `${o.place} ${o.i}` && !isRefused(o.place, o.i));
  }
  return seen;
}
function drawTiles() {
  const seen = paintTiles();
  clearTimeout(calmTiles);
  calmTiles = setTimeout(() => { if (S?.gallery) wish(seen); }, 120);
}

// ---- the identity
const form = () => `<section class="form">${['firstname', 'lastname'].map((k, i) => `<div class="field"><label for="${k}">${T(k)}</label><input id="${k}" data-who="${k}" value="${esc(who[k])}" maxlength="${rules.MaxLetters || 20}" autocomplete="off" spellcheck="false">${i ? '<span class="fault" data-fault="name" hidden></span>' : ''}</div>`).join('\n')}
<div class="field"><div class="label">${T('birth')}</div><div class="date">${['day', 'month', 'year'].map((k, i) => `<input data-who="${k}" inputmode="numeric" maxlength="${i < 2 ? 2 : 4}" placeholder="${T(k)}" aria-label="${T(k)}" value="${esc(who[k])}">`).join('')}</div><span class="fault" data-fault="date" hidden></span></div>
<div class="field"><div class="label">${T('sex')}</div><div class="words">${[['m', 'male'], ['f', 'female']].map(([k, word]) => `<button class="t ${who.sex === k ? 'on' : ''}" data-sex="${k}">${T(word)}</button>`).join('')}</div><span class="fault" data-fault="sex" hidden></span></div></section>`;
const age = () => { const d = new Date(), m = d.getMonth() + 1; return d.getFullYear() - who.year - (m < +who.month || m === +who.month && d.getDate() < +who.day ? 1 : 0); };
function fault(where, text) {
  const f = $(`[data-fault="${/name$/.test(where) ? 'name' : where}"]`);
  if (!f) return;
  f.hidden = !text;
  f.textContent = text || '';
}
// Only what is surely wrong, to say it at once. The server decides.
function check() {
  const { MinLetters: min = 2, MaxLetters: max = 20, MinAge: young = 18, MaxAge: old = 99 } = rules;
  const name = ['firstname', 'lastname'].map(k => {
    const text = who[k].trim(), n = [...text].length, word = fill(k);
    return text && !/^[\p{L}\p{M}' ’-]+$/u.test(text) ? fill('letters_only', word) : n < (/\p{Script=Han}/u.test(text) ? 1 : min) || n > max ? fill('length', word, min, max) : '';
  }).find(Boolean);
  const [d, m, y] = [+who.day, +who.month, +who.year], real = new Date(y, m - 1, d), date = !(y >= 1900) || real.getMonth() !== m - 1 || real.getDate() !== d ? fill('no_date') : age() < young || age() > old ? fill('age', young, old) : '';
  fault('name', name);
  fault('date', date);
  fault('sex', who.sex ? '' : fill('choose_sex'));
  return !name && !date && !!who.sex;
}

// ---- the summary: what is worn, on both sides. A click goes back to the piece
function drawSummary() {
  const find = (screen, word) => ({ screen, p: SCREENS[screen].parts.find(x => x[0] === word) }), has = x => placesOf(x.p).length > 0, on = x => placesOf(x.p).filter(place => wears(x.p, place));
  const pick = l => l.find(x => on(x).length) || l.find(has), whole = find('clothes', want.swimsuit && swimTab ? 'swimwear' : 'whole'), one = on(whole).length > 0, photos = [];
  const left = [find('hair', 'hair'), find('beard', 'brows'), pick(['beard', 'goatee', 'mustache', 'stubble'].map(w => find('beard', w))) || find('makeup', 'lipstick'), find('skin', 'skin'),
    pick(SCREENS.tattoos.parts.map(p => ({ screen: 'tattoos', p })))];
  const right = [find('accessories', 'glasses'), find('accessories', 'necklace'), one ? whole : find('clothes', 'top'), find('accessories', 'watch'), one ? null : find('clothes', 'at_bottom'), find('clothes', 'shoes')];
  const row = (x, k, { length: n }) => {
    const place = on(x)[0], v = want[place], c = place && colorOf(place), src = v && photo(place, v.i, v.style), st = v && styles(place, v.i), t = place && tattoo(place);
    if (v) photos.push([place, v.i, v.style]);
    const more = !v ? fill('none') : [t ? fill(`part_${t.part}`) : fill('number', num(v.i)), c && want[c] && tint(c, want[c].i) ? fill(familyOf(c, want[c].i)) : st > 1 ? fill('style_of', v.style, st) : pieceName(place, v.i)].filter(Boolean).join(' · ');
    return `<button class="row ${v ? '' : 'nothing'}" style="--y:${18 + k * (n > 5 ? 10.4 : 11)}" data-to="${x.screen} ${x.p[0]}"><div class="thumb">${src ? image(src) : `<div class="card">${icon(ICON_OF[place || x.p[1]?.[0]] || x.p[2])}<b>${v ? num(v.i) : ''}</b></div>`}</div><div><h3 class="t">${T(x.screen === 'tattoos' ? 'cat_tattoos' : place || x.p[0])}</h3><p>${esc(more)}</p></div></button>`;
  };
  const rows = l => l.filter(x => x && has(x)).map(row).join('');
  const about = [who.year ? fill('years_old', age()) : '', who.sex ? fill(FILTERS[who.sex]) : '', person(want.person)?.name].filter(Boolean).join(' · ');
  $('#summary').innerHTML = `<section class="summary one">${rows(left)}</section><section class="summary two">${rows(right)}</section><div class="who"><h2 class="t">${esc(S.name)}</h2><p>${esc(about)}</p></div>${reading || !tabs ? `<p class="reading">${T('still_loading')}</p>` : ''}`;
  hovered = null;
  wish(photos);
}

// ---- the camera and the red line. The line is only drawn again during a movement; then nothing runs
let angle = 0, goal = 0, view = '', cam = null, until = 0, loop = 0, tick = 0, hovered = null;
const camera = t => {
  const k = still.matches ? 1 : clamp((t - cam.t) / 600, 0, 1), e = 1 - (1 - k) ** 5;   // the same curve as film() in client.lua
  return cam.from.map((v, i) => v + (cam.to[i] - v) * e);
};
function look(v) {
  if (v === view) return follow(50);
  const now = performance.now();
  cam = { from: cam ? camera(now) : CAMERAS.all, to: CAMERAS[v], t: now };
  view = v;
  order('view', { view: v, now: still.matches });
  follow();
}
function spin(to) { goal = to; order('turn', { angle: goal }); follow(); }
// The part chosen is in front of the camera: the back of the character, or its front if we were behind.
function turnTo(p) {
  const point = POINTS[p?.[0]], back = point?.[4] || 0, off = Math.abs(((goal - back + 180) % 360 + 360) % 360 - 180);
  if (off > (back ? 60 : 90)) spin(back);
  look(S.screen === 'done' ? 'summary' : point?.[0] || 'all');
}
function follow(ms = 700) { until = Math.max(until, performance.now() + ms); loop ||= requestAnimationFrame(frame); }
function frame(t) {
  const left = ((goal - angle + 180) % 360 + 360) % 360 - 180, there = Math.abs(left) < .5 || still.matches;
  angle = there ? goal : angle + left * (1 - Math.exp(-Math.min(50, t - tick) / 60));   // as rotate() in client.lua
  tick = t;
  line(t);
  loop = S && (t < until || !there) ? requestAnimationFrame(frame) : 0;
}
function line(t) {
  const g = $('.line');
  if (!g || !cam || !S) return;
  const summary = S.screen === 'done', b = summary ? hovered : $('.parts .on'), p = POINTS[summary ? b?.dataset.to.split(' ')[1] : part()[0]], sex = person(want.person)?.sex;
  const known = b && p && (sex === 'm' || sex === 'f');   // an animal, or somebody of unknown size: no line rather than a wrong one
  const q = $('.tip');
  q.style.opacity = g.style.opacity = known ? '' : 0;
  if (!known) return;
  const [, x, front, up] = p, v = vh(), r = b.getBoundingClientRect(), s = r.left < innerWidth / 2 ? 1 : -1;   // s: the word is on the left (1) or on the right (-1)
  const c = project([x * s, front, up * (sex === 'f' ? WOMAN : 1)], angle, camera(t)), cx = innerWidth / 2 + c.x * v, cy = c.y * v, x0 = (s > 0 ? r.right : r.left) + s * 1.4 * v, y0 = r.top + r.height / 2;
  const bend = s * Math.max(x0 * s + 1.5 * v, (cx - s * 1.8 * v) * s - Math.abs(cy - y0));
  g.classList.toggle('behind', c.behind);
  q.classList.toggle('behind', c.behind);
  $('polyline', g).setAttribute('points', `${x0},${y0} ${bend},${y0} ${cx - s * 1.8 * v},${cy} ${cx},${cy}`);
  q.style.translate = `${cx}px ${cy}px`;
}

// ---- under the mouse: the name of the piece and where it goes, just above it. A moment later the character wears it, and what
// was worn comes back when the mouse leaves. Nothing is chosen without a click.
function aimAt(b) {
  const o = b && S && hasStrip() && !['model', 'face'].includes(S.screen) ? at(kinds(), +b.dataset.pos) : null, now = o ? `${o.place} ${o.i}` : '';
  let e = $('.hint');
  if (aimAt.now === now && !!e === !!o) return;
  aimAt.now = now;
  clearTimeout(aimTimer);
  if (aim) { aim = null; run(); }
  if (!o || !o.i) return e?.remove();
  if (!e) { e = document.createElement('p'); e.className = 'hint'; $('#page').append(e); }
  const t = tattoo(o.place), zone = t ? `side_${t.side}` : ZONE[o.place], r = b.getBoundingClientRect();
  e.innerHTML = `<b class="t">${T(t ? `part_${t.part}` : o.place)} ${T('number', num(o.i))}</b>${zone ? `<span>${T(zone)}</span>` : ''}`;
  const half = e.offsetWidth / 2 + vh();
  e.style.left = `${clamp(r.left + r.width / 2, half, innerWidth - half)}px`;
  e.style.top = `${Math.max(r.top, $('.grid')?.getBoundingClientRect().top || 0) - .9 * vh()}px`;
  if (!tryOn || reading || isOn(o.place, o.i) || isRefused(o.place, o.i, 1)) return;
  aimTimer = setTimeout(() => { if (S && !held && !S.busy) { aim = { id: o.place, i: o.i, style: 1 }; run(); } }, 250);
}

// ---- the gestures
function choosePart(k) {
  const n = partsOf(S.screen).length;
  S.part = (k + n) % n;
  refresh();
  turnTo(part());
}
const show = (screen, k = 0) => { aimAt(null); Object.assign(S, { screen, part: Math.max(0, k), gallery: false }); headwear(); draw(); };
const quiet = async () => { aimAt(null); while (S && (timer || running || trial)) { if (timer) settle(); await pause(50); } };   // the last choice has reached the game
// Leaving the identity: the server reads it first.
async function goTo(screen, k) {
  if (S.busy) return;
  if (S.screen !== 'identity' || screen === 'identity' || !S.canIdentity || same(S.checked, who)) return show(screen, k);
  if (!check()) return;
  const mine = visit, given = { ...who };
  S.busy = true;
  busy();
  await quiet();
  const r = mine === visit && await send('identity', given);
  if (mine !== visit) return;
  S.busy = false;
  busy();
  if (!r?.ok) return r?.field ? fault(r.field, r.text) : say(r?.text || fill('no_answer'));
  S.checked = given;
  S.name = r.name || `${given.firstname} ${given.lastname}`;
  show(screen, k);
}
async function finish() {
  const mine = visit;
  S.busy = true;
  busy();
  headwear(false);
  await quiet();
  const r = mine === visit && await send('finish');
  if (mine !== visit) return;
  S.busy = false;
  busy();
  if (!r?.ok) { say(r?.text || fill('no_answer')); headwear(); }
}
function toggleGallery() {
  S.gallery = !S.gallery;
  root.classList.toggle('gallery-open', S.gallery);
  $('.gallery')?.remove();
  refresh();
}
function random() {
  if (S.screen === 'body') {
    past.push(snapshot());
    shape(Object.fromEntries(['fat', 'muscle'].map(k => [`${part()[0]}_${k}`, Math.round(Math.random() * 90 - 30)])));
    return drawSide();
  }
  const l = kinds(), n = total(l);
  for (let k = 0; n && k < 20; k++) { const pos = Math.random() * n | 0, o = at(l, pos); if (!isRefused(o.place, o.i)) return go(pos); }
}
function setFilter(f) { filter = f; search = ''; spot = {}; refresh(); drawSide(); }
function setSex(sex, quietly) {   // another sex: a model of this sex, unless they have already chosen one themselves
  who.sex = sex;
  $$('[data-sex]').forEach(b => b.classList.toggle('on', b.dataset.sex === sex));
  if (quietly) return;
  fault('sex');
  const p = people.find(x => x.sex === sex && !failed.has(x.model));
  if (p && person(want.person)?.sex !== sex && !(S.picked && anyModel)) { want.person = p.model; later(); }
  setFilter(sex);
}
function setKind(k) {
  kind[key()] = k;
  if (k) last[part()[0]] = k;
  spot = {};
  refresh();
}
function setFamily(name) { const c = colorOf(here().place); choose(c, nearest(c, name).i, 1, true); drawSide(); }
function setStyle(s) { const o = here(); choose(o.place, o.i, s, true); drawStrip(); drawSide(); }
function takeOff() {
  const o = here(), w = without();
  if (!w) return;
  if (!before) { before = snapshot(); hub = o.place; }
  want = w;
  later();
  spot[spotKey()] = o;
  drawStrip(); drawSide();
}
function back() {
  const k = S.shop ? null : beside(-1);
  if (!S.gallery && !k && !S.first) return send('quit');
  send('stay');   // read by the page: the game must not take the mouse back
  if (S.gallery) toggleGallery(); else if (k) show(k);
}
const GESTURES = {
  pos: v => go(+v), part: v => choosePart(+v), screen: v => goTo(v), to: v => { const [screen, word] = v.split(' '); goTo(screen, partsOf(screen).findIndex(p => p[0] === word)); },
  go: () => atEnd() ? finish() : goTo(beside(1)), gallery: toggleGallery, kind: setKind, family: setFamily, style: v => setStyle(+v),
  random, off: takeOff, undo, reset, filter: setFilter, sex: v => setSex(v), quit: () => send('quit'),
};
root.addEventListener('click', e => {
  const b = e.target.closest('button');
  if (!b || !S || S.busy && !('quit' in b.dataset)) return;
  clearTimeout(aimTimer); aim = null; aimAt.now = ''; $('.hint')?.remove();   // the piece tried stays on if it is the one chosen
  if (b.classList.contains('number')) type('');
  else for (const k in GESTURES) if (k in b.dataset) { GESTURES[k](b.dataset[k]); break; }
  if (S && trial) run();
});
// The digit of a key, or ''. Without Shift, the top row of a French or Czech keyboard writes signs: the place of the key says which
// digit (e.zexmPlace: Digit1, Numpad1). A game that does not give the place: the sign is guessed, never for money (sure).
function digitOf(e, sure) {
  const p = e.key.toLowerCase(), place = /^(?:Digit|Numpad)(\d)$/.exec(e.zexmPlace || '');
  if (/^\d$/.test(p)) return p;
  if (e.zexmPlace || sure || p.length !== 1) return p.length === 1 && place ? place[1] : '';
  const row = /^cs/.test(document.documentElement.lang) ? 'é+ěščřžýáí' : 'à&é"\'(-è_ç';
  return p === '§' ? '6' : row.includes(p) ? String(row.indexOf(p)) : '';
}
// A field for a number: the same keys, with or without Shift.
function writeDigit(e, sure) {
  const digit = e.ctrlKey || e.metaKey ? '' : digitOf(e, sure);
  if (!digit || digit === e.key) return;
  e.preventDefault();
  document.execCommand('insertText', false, digit);
}
function type(text) {   // a number, from a click on it or straight from the keyboard
  const b = $('button.number');
  if (!b || !total(kinds())) return;
  const i = document.createElement('input');
  Object.assign(i, { className: 'number', value: text, inputMode: 'numeric' });
  b.replaceWith(i);
  i.focus();
  const done = () => { if (i.isConnected) { i.onblur = null; i.replaceWith(b); paintStrip(); } };
  i.onblur = done;
  i.oninput = () => { i.value = i.value.replace(/\D/g, '').slice(0, 5); };
  i.onkeydown = e => {
    e.stopPropagation();
    if (e.key === 'Escape') { send('stay'); done(); }
    if (e.key !== 'Enter') return writeDigit(e);
    const o = here(), x = kinds().find(x => x.place === o.place), n = x.few ? x.few.findLastIndex(k => k <= (+i.value || o.i)) + 1 || 1 : clamp(+i.value || o.i, 1, x.count);   // in "All": the number is for the kind shown
    done();
    go(x.from + n - 1);
  };
}
let repeats = 0;
document.addEventListener('keydown', e => {
  if (!S) return;
  if (e.target.tagName === 'INPUT') {
    if (e.key === 'Escape') { e.target.blur(); send('stay'); }
    if (e.key === 'Enter' && e.target.dataset.who) goTo(beside(1));
    if (e.target.inputMode === 'numeric') writeDigit(e);
    return;
  }
  aimAt(null);
  const h = { ArrowLeft: -way, ArrowRight: way }[e.key], v = { ArrowUp: -1, ArrowDown: 1 }[e.key], strip = hasStrip();
  if (e.key === 'Escape') back();
  else if (S.busy) return;
  else if (e.ctrlKey || e.metaKey) { if (e.key.toLowerCase() !== 'z') return; undo(); }
  else if (h && strip) { repeats = e.repeat ? repeats + 1 : 0; go(position() + h * (repeats < 8 ? 1 : repeats < 24 ? 3 : 10)); }   // held: faster and faster
  else if (e.key === 'Home' && strip) go(0);
  else if (e.key === 'End' && strip) go(Infinity);
  else if (v && S.gallery) go(position() + v * 3);
  else if (v && partsOf(S.screen).length > 1) choosePart(S.part + v);
  else if (!e.altKey && digitOf(e) && strip) type(digitOf(e));
  else if ((/^[gпעلγ]$/i.test(e.key) || e.key > '~' && e.zexmPlace === 'KeyG') && strip) toggleGallery();   // the key G, on a Russian, Ukrainian, Hebrew, Arabic or Greek keyboard too
  else return;
  e.preventDefault();
});
// Only a mouse that really moves: a strip that slides under it tries nothing.
root.addEventListener('pointermove', e => { if (S && (e.movementX || e.movementY)) aimAt(held ? null : e.target.closest('.cell, .tile')); });
root.addEventListener('pointerleave', () => { if (S) aimAt(null); });
let rolled = 0;
root.addEventListener('wheel', e => {   // over the pieces or the bar: browse. Elsewhere: zoom
  if (S) aimAt(null);
  if (!S || S.busy || e.target.closest('.grid')) return;
  if (e.target.closest('.shades')) return shade(null, Math.sign(e.deltaY));
  if (e.target.closest('.strip, .rail')) { rolled += e.deltaY; const n = Math.trunc(rolled / 100); if (n) { rolled -= n * 100; go(position() + n); } return; }
  if (S.screen === 'done') return;
  const z = ZOOMS[POINTS[part()[0]]?.[0] || 'all'], i = Math.max(0, z.indexOf(view));
  look(z[clamp(i - Math.sign(e.deltaY), 0, z.length - 1)]);
}, { passive: true });
const along = (el, x) => { const r = el.getBoundingClientRect(); return clamp((way < 0 ? r.right - x : x - r.left) / r.width, 0, 1); };
function shade(x, step) {
  const el = $('.shades'), c = el.dataset.place, f = families(c)[familyOf(c, want[c]?.i || 0)], now = f.findIndex(y => y.i === want[c]?.i);
  const k = clamp(step ? now + step : Math.floor(along(el, x) * f.length), 0, f.length - 1);
  if (k === now) return;
  choose(c, f[k].i, 1, true);
  el.style.setProperty('--p', `${k / (f.length - 1) * 98 + 1}%`);
  if (Object.keys(families(c)).length < 2) $('#tint').textContent = fill('shade_of', num(k + 1), num(f.length));
}
function pull(r, x) {   // a line of the body: 0 is easy to find again
  const [min, max] = limits[r.dataset.body] || [-50, 100], f = v => (v - min) / (max - min) * 100, u = $('u', r);
  let v = Math.round(along(r, x) * (max - min) + min);
  if (Math.abs(v) < 4) v = 0;
  shape({ [r.dataset.body]: v });
  r.style.setProperty('--p', `${f(v)}%`);
  u.style.insetInlineStart = `${Math.min(f(0), f(v))}%`;
  u.style.width = `${Math.abs(f(v) - f(0))}%`;
  $('b', r.parentNode).textContent = (v > 0 ? '+' : '') + v;
  marks();
}
// Dragging: the bar, the shades, the lines of the body, or the character itself.
root.addEventListener('pointerdown', e => {
  const [track, shades, rule, scene] = ['.track', '.shades', '.rule', '#scene'].map(s => e.target.closest(s)), x0 = e.clientX, from = goal, mine = visit;
  if (!S || S.busy || !track && !shades && !rule && !scene) return;
  const move = e => {
    if (mine !== visit) return up();
    if (track) { track.classList.add('held'); go(Math.round(clamp((along(track, e.clientX) - .029) / .942, 0, 1) * (total(kinds()) - 1))); }
    if (shades) shade(e.clientX);
    if (rule) pull(rule, e.clientX);
    if (scene) spin(from + (e.clientX - x0) / vh() * 2);
  };
  const up = () => {
    removeEventListener('pointermove', move);
    removeEventListener('pointerup', up);
    track?.classList.remove('held');
    const late = held?.late;
    held = null;
    if (late && S) draw();
  };
  held = track || shades || rule || scene;
  held.late = false;
  if (rule) past.push(snapshot());
  if (scene) document.activeElement?.blur(); else move(e);
  addEventListener('pointermove', move);
  addEventListener('pointerup', up);
});
root.addEventListener('pointerover', e => {
  if (!S) return;
  const name = e.target.closest('[data-family]')?.dataset.family, title = $('#tint'), row = e.target.closest('.row');
  $('.far')?.classList.toggle('dim', !!e.target.closest('.strip, .rail, .grid'));
  $('[data-here]')?.classList.toggle('dim', !!e.target.closest('#scene'));
  if (title && $('[data-family]')) {   // the name of the color under the mouse
    const c = colorOf(here().place), now = familyOf(c, want[c]?.i || 0);
    title.textContent = fill(name || now);
  }
  if (S.screen === 'done' && row !== hovered) {   // the feet are below the screen: the camera goes there for the shoes
    hovered = row;
    look(POINTS[row?.dataset.to.split(' ')[1]]?.[0] === 'feet' ? 'feet' : 'summary');
  }
});
root.addEventListener('input', e => {
  const i = e.target, field = i.dataset.who, from = i.selectionStart;
  if (field) {
    if (/^(day|month|year)$/.test(field)) { i.value = i.value.replace(/\D/g, ''); if (i.value.length === i.maxLength) $(`[data-who="${{ day: 'month', month: 'year' }[field]}"]`)?.focus(); }
    who[field] = i.value;
    fault(/name$/.test(field) ? 'name' : 'date');
  }
  if (i.id !== 'search') return;
  search = i.value;
  spot = {};
  refresh();
  drawSide();
  $('#search').focus();
  $('#search').setSelectionRange(from, from);
});
addEventListener('resize', () => { if (!S) return; if (hasStrip()) { drawStrip(); inPlace(); } if (S.gallery) scrollGallery(true); fit(); follow(50); });

addEventListener('message', ({ data }) => {
  if (data?.words) {
    words = data.words;
    lang = data.lang || 'en';
    way = /^(ar|fa|he|ur)/.test(lang) ? -1 : 1;
    document.documentElement.lang = lang;
    document.documentElement.dir = way < 0 ? 'rtl' : 'ltr';
    $$('[data-text]').forEach(e => { e.textContent = fill(e.dataset.text); });
  }
  if (data?.action === 'identity') { rules = data.rules || {}; open({ ...data, canIdentity: true }, 'identity'); }
  if (data?.action === 'character') {
    if (data.opening) open(data, data.shop ? SHOPS[data.shop][0] : 'model');
    else if (S) {   // the identity was accepted, the lists follow. changing: with another model
      if (data.loading) reading = true;
      if (data.changing) { tabs = null; tabOf = {}; forget(); }
      askLists();
      spin(0);
      refresh();
    }
  }
  if (data?.action === 'rubrics') gotTabs(data);
  if (data?.action === 'worn' && S) undone(data);
  if (data?.action === 'veil') {
    const veil = $('#veil');
    veil.className = data.on ? 'on' : '';
    // tell: said back once it is drawn, and nothing can be seen through it.
    if (data.on && data.tell) Promise.allSettled(veil.getAnimations().map(a => a.finished)).then(() => requestAnimationFrame(() => requestAnimationFrame(() => { if (veil.className) send('veiled'); })));
  }
  if (data?.action === 'close') { $('#veil').className = ''; close(); }
});
document.fonts.ready.then(() => { if (S) { fit(); follow(50); } });
send('ready', { veil: true });
