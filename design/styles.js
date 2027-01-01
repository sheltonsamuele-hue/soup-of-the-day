// Every style shares the same features. A style supplies colors, type, a scene
// drawn for the number of finished tasks, and the name of what you collect.
// ctx: { items: task types in finishing order, seed: number for the day, happy, nap, mini }
// Rules: any count from 1 up must look finished. Never draw a total or what is
// missing. One "next" hint at most, only on today's live scene (c.next).
(function (root) {
  const R = (x, y, w, h, f, e = '') => `<rect x="${x}" y="${y}" width="${w}" height="${h}" fill="${f}" ${e}/>`;
  const C = (x, y, r, f, e = '') => `<circle cx="${x}" cy="${y}" r="${r}" fill="${f}" ${e}/>`;
  const E = (x, y, a, b, f, e = '') => `<ellipse cx="${x}" cy="${y}" rx="${a}" ry="${b}" fill="${f}" ${e}/>`;
  const P = (d, f = 'none', e = '') => `<path d="${d}" fill="${f}" ${e}/>`;
  const S = (d, c, w, e = '') => P(d, 'none', `stroke="${c}" stroke-width="${w}" stroke-linecap="round" stroke-linejoin="round" ${e}`);
  const T = (x, y, s, t, f, a = 'start', w = 600) => `<text x="${x}" y="${y}" font-size="${s}" fill="${f}" text-anchor="${a}" font-weight="${w}">${t}</text>`;
  const full = f => R(-800, -800, 2000, 2000, f);
  const floor = (y, f) => R(-800, y, 2000, 1200, f);
  const pick = (a, i) => a[((i % a.length) + a.length) % a.length];
  const piece = (c, i, s) => `<g${c.happy && i === c.k - 1 ? ' class="new"' : ''}>${s}</g>`;
  const rnd = s => () => ((s = (s * 16807) % 2147483647) - 1) / 2147483646;
  const TYPES = ['carrot', 'herb', 'onion', 'potato', 'mushroom', 'tomato']; // personal long/short, work short/long, must-do, repeating
  const ti = t => Math.max(0, TYPES.indexOf(t));
  const clean = t => String(t).replace(/[&<>"']/g, c => '&#' + c.charCodeAt(0) + ';');

  const plain = {
    name: 'Plain', about: 'Just today’s schedule', tab: 'My week', title: 'My week', cap: 99, day: w => w, added: () => 'Done', list: true,
    font: 'Hanken+Grotesk:wght@400;500;600;700', head: "'Hanken Grotesk',system-ui,sans-serif", body: "'Hanken Grotesk',system-ui,sans-serif", hw: 700,
    c: { bg: '#ffffff', ink: '#1f1f1d', mut: '#5c5c58', line: '#1f1f1d', pri: '#1f1f1d', on: '#ffffff', sel: '#e3e3df', field: '#ffffff', rad: '8px' },
    scene(c) {
      const rows = c.plan || [];
      return full('#fff') + rows.slice(0, c.rows || 6).map((r, i) => {
        const y = 14 + i * 54, t = r.kind === 'next' ? ['#1f1f1d', '#ffffff', ''] : r.kind === 'busy' ? ['#e9e9e6', '#4b4b48', ''] : ['#ffffff', '#1f1f1d', 'stroke="#1f1f1d" stroke-width="1.5"'];
        const label = r.label.length > 24 ? r.label.slice(0, 23) + '…' : r.label;
        return T(72, y + 28, 14, r.time, '#5c5c58', 'end', 500) + R(84, y, 286, 44, t[0], 'rx="6" ' + t[2]) + T(98, y + 28, 16, clean(label), t[1]) + T(358, y + 28, 14, r.dur, t[1], 'end', 500);
      }).join('');
    }
  };

  const TREES = ['Cedar', 'Juniper', 'Fox', 'Granite', 'Heron', 'Larkspur', 'Aspen', 'Otter', 'Birch', 'Clover', 'Finch', 'Willow'];
  const ROUTES = [[[40, 306], [84, 262], [140, 282], [186, 240], [150, 190], [206, 158], [262, 176], [304, 128], [262, 78]], [[40, 300], [70, 240], [126, 214], [110, 156], [168, 134], [222, 168], [274, 210], [318, 156], [262, 78]], [[60, 306], [122, 288], [182, 300], [238, 268], [212, 218], [158, 206], [138, 150], [196, 116], [262, 78]]];
  const MARKS = ['lake', 'woods', 'signpost', 'bridge', 'cabin', 'meadow'];
  const mark = (t, x, y) => C(x, y, 15, '#fffdf2', 'stroke="#a63a1e" stroke-width="2.5"') + [
    () => E(x, y + 1, 9, 5.5, '#4f8fa5') + S(`M${x - 4} ${y}h5M${x} ${y + 3}h4`, '#fffdf2', 1.4),
    () => P(`M${x - 4} ${y - 8}l6 11h-12ZM${x + 4} ${y - 4}l5 9h-10Z`, '#3f6a3f') + S(`M${x - 4} ${y + 3}v4M${x + 4} ${y + 5}v3`, '#6b5233', 2),
    () => S(`M${x} ${y + 9}V${y - 9}`, '#6b5233', 2.5) + P(`M${x - 7} ${y - 8}h10l4 3l-4 3h-10Z`, '#a63a1e'),
    () => S(`M${x - 9} ${y + 5}Q${x} ${y - 7} ${x + 9} ${y + 5}M${x - 5} ${y + 1}V${y + 6}M${x} ${y - 1}V${y + 6}M${x + 5} ${y + 1}V${y + 6}`, '#6b5233', 2.2),
    () => P(`M${x - 10} ${y}l10 -9l10 9Z`, '#a63a1e') + R(x - 7, y, 14, 8, '#6b5233') + R(x - 2, y + 2, 4, 6, '#fffdf2'),
    () => [[-5, 2], [0, -4], [5, 3]].map(([a, b]) => S(`M${x + a} ${y + b}V${y + 8}`, '#3f6a3f', 1.8) + C(x + a, y + b, 3.2, '#c04f78')).join('')][ti(t)]();
  const curve = a => a.reduce((d, p, i) => { if (!i) return `M${p[0]} ${p[1]}`; const q = a[i - 1], b = a[i - 2] || q, n = a[i + 1] || p; return d + `C${q[0] + (p[0] - b[0]) / 6} ${q[1] + (p[1] - b[1]) / 6} ${p[0] - (n[0] - q[0]) / 6} ${p[1] - (n[1] - q[1]) / 6} ${p[0]} ${p[1]}`; }, '');
  const part = (a, i, j) => { let d = ''; for (let n = i; n < j; n++) { const q = a[n], p = a[n + 1], b = a[n - 1] || q, x = a[n + 2] || p; d += (n === i ? `M${q[0]} ${q[1]}` : '') + `C${q[0] + (p[0] - b[0]) / 6} ${q[1] + (p[1] - b[1]) / 6} ${p[0] - (x[0] - q[0]) / 6} ${p[1] - (x[1] - q[1]) / 6} ${p[0]} ${p[1]}`; } return d; };
  const blob = (cx, cy, r, s) => { const f = rnd(s), p = [f() * 6, f() * 6, f() * 6], a = []; for (let i = 0; i < 40; i++) { const t = i / 20 * Math.PI, q = r * (1 + .1 * Math.sin(2 * t + p[0]) + .06 * Math.sin(3 * t + p[1]) + .03 * Math.sin(5 * t + p[2])); a.push(`${(cx + q * 1.25 * Math.cos(t)).toFixed(0)} ${(cy + q * Math.sin(t)).toFixed(0)}`); } return 'M' + a.join('L') + 'Z'; };
  const trail = {
    name: 'Trail map', about: 'See where today’s trail goes', tab: 'Trails', title: 'Trails', cap: 8, day: (w, s) => pick(TREES, s) + ' Trail', item: (s, d, it) => pick(TREES, s) + (it.length > 7 ? ' Peak' : ' ' + MARKS[ti(it.at(-1))]), added: t => 'Reached the ' + MARKS[ti(t)],
    font: 'Overpass:wght@400;500;600;700;800', head: "Overpass,system-ui,sans-serif", body: "Overpass,system-ui,sans-serif", hw: 800,
    c: { bg: '#fbf9ee', ink: '#24402f', mut: '#4e5f4c', line: '#7d8c6e', pri: '#a63a1e', on: '#ffffff', sel: '#dfe3c6', field: '#ffffff', rad: '6px' },
    scene(c) {
      const flip = c.seed % 2, m = flip ? p => [390 - p[0], p[1]] : p => p, a = pick(ROUTES, c.seed >> 1).map(m), top = a[8], sd = 3 + c.seed % 17;
      let s = full('#dfe3c6');
      [[235, '#d3dbb4'], [185, '#c5d09f'], [138, '#b4c38b'], [96, '#cdbf8d'], [58, '#dccfa4']].forEach(([r, f]) => s += P(blob(top[0], top[1] + 14, r, sd), f));
      for (let r = 26; r < 420; r += 16) s += P(blob(top[0], top[1] + 14, r, sd), 'none', 'stroke="#7d7a45" stroke-width=".9" opacity=".45"');
      const river = flip ? 'M-400 330C-60 300 60 334 200 324S420 262 800 250' : 'M-400 250C-60 262 60 334 190 324S420 300 800 330';
      s += S(river, '#6fa3b5', 12) + S(river, '#9cc4d1', 7);
      [[350, 250], [366, 264], [30, 120], [48, 134], [20, 146]].map(m).forEach(([x, y]) => s += P(`M${x} ${y - 20}L${x + 10} ${y}H${x - 10}Z`, '#4f7046'));
      s += P(`M${top[0] - 20} ${top[1]}L${top[0]} ${top[1] - 34}L${top[0] + 20} ${top[1]}Z`, '#24402f') + P(`M${top[0] - 7} ${top[1] - 22}L${top[0]} ${top[1] - 34}L${top[0] + 7} ${top[1] - 22}L${top[0]} ${top[1] - 17}Z`, '#fffdf2');
      if (c.next && c.k < 8) s += S(part(a, c.k, c.k + 1), '#a63a1e', 4, 'stroke-dasharray="1 9"') + C(a[c.k + 1][0], a[c.k + 1][1], 7, '#fffdf2', 'stroke="#a63a1e" stroke-width="2.5"');
      if (c.k) s += S(part(a, 0, c.k), '#fffdf2', 10) + S(part(a, 0, c.k), '#a63a1e', 5);
      s += C(a[0][0], a[0][1], 7, '#a63a1e', 'stroke="#fffdf2" stroke-width="2.5"');
      c.set.forEach((t, i) => { const [x, y] = a[i + 1]; if (i < 7) s += piece(c, i, mark(t, x, y)); });
      if (c.k > 7) s += piece(c, 7, S(`M${top[0]} ${top[1] - 32}V${top[1] - 66}`, '#24402f', 3.5) + P(`M${top[0]} ${top[1] - 68}l26 8l-26 9Z`, '#a63a1e', 'stroke="#fffdf2" stroke-width="2"'));
      const [x, y] = a[c.k];
      if (c.nap) s += P(`M${x + 14} ${y + 8}l22 -34l22 34Z`, '#a63a1e', 'stroke="#fffdf2" stroke-width="3"') + P(`M${x + 29} ${y + 8}l7 -18l7 18Z`, '#24402f');
      else if (!c.k) s += P(`M${x} ${y}C${x - 20} ${y - 24} ${x - 18} ${y - 44} ${x} ${y - 44}S${x + 20} ${y - 24} ${x} ${y}Z`, '#24402f', 'stroke="#fffdf2" stroke-width="3"') + C(x, y - 27, 6, '#fffdf2');
      return s;
    }
  };

  const CH = [[0,1],[1,2],[2,3],[3,4],[4,5],[5,6],[6,7]];
  const SKY = [
    ['The Ladle', [[48, 96], [98, 92], [146, 108], [190, 136], [204, 196], [262, 214], [306, 176], [290, 122]], [...CH, [7, 3]]],
    ['The Crown', [[90, 210], [70, 110], [134, 160], [195, 88], [256, 160], [320, 110], [300, 210], [195, 226]], [...CH, [7, 0]]],
    ['The Kite', [[195, 30], [252, 84], [195, 146], [138, 84], [224, 176], [182, 200], [222, 228], [184, 254]], [[0, 1], [1, 2], [2, 3], [3, 0], [2, 4], [4, 5], [5, 6], [6, 7]]],
    ['The Sailboat', [[90, 196], [136, 240], [254, 240], [300, 196], [195, 196], [195, 50], [276, 164], [118, 164]], [[0, 1], [1, 2], [2, 3], [3, 4], [4, 0], [4, 5], [5, 6], [5, 7], [7, 6]]],
    ['The Fish', [[80, 150], [140, 100], [214, 100], [264, 150], [326, 104], [326, 196], [214, 200], [140, 200]], [[0, 1], [1, 2], [2, 3], [3, 4], [4, 5], [5, 3], [3, 6], [6, 7], [7, 0]]],
    ['The Key', [[80, 150], [120, 106], [160, 150], [120, 194], [230, 150], [310, 150], [230, 196], [310, 206]], [[0, 1], [1, 2], [2, 3], [3, 0], [2, 4], [4, 5], [4, 6], [5, 7]]],
    ['The Range', [[46, 226], [110, 124], [150, 174], [205, 64], [262, 166], [298, 124], [346, 226], [198, 240]], [...CH, [7, 0]]]];
  const TINT = ['#ffd9a8', '#d6f0c8', '#cfe0ff', '#b9ccff', '#f9edc4', '#ffc9d6'], TN = ['An amber', 'A green', 'A silver', 'A blue', 'A gold', 'A rose'];
  const NUM = ['', 'One', 'Two', 'Three', 'Four', 'Five', 'Six', 'Seven'];
  const night = {
    name: 'Night sky', about: 'Add a star for every task', tab: 'Star map', title: 'Star map', cap: 8, day: w => w + '’s sky', item: (s, d, it) => it.length > 7 ? pick(SKY, s)[0] : NUM[it.length] + '-star sky', added: t => TN[ti(t)] + ' star lit',
    font: 'Marcellus&family=Figtree:wght@400;500;600;700', head: "Marcellus,Georgia,serif", body: "Figtree,system-ui,sans-serif", hw: 400, dark: true,
    c: { bg: '#141a3c', ink: '#f3f4ff', mut: '#c0c8ec', line: '#5a67a3', pri: '#f6e7b4', on: '#141a3c', sel: '#3a4779', field: '#1f2850', rad: '22px' },
    scene(c) {
      const [name, pts, edges] = pick(SKY, c.seed), a = c.seed % 3 === 1 ? pts.map(([x, y]) => [390 - x, y]) : pts, f = rnd(c.seed * 97 + 11), won = c.k > 7;
      let s = '<defs><linearGradient id="nsky" x1="0" y1="0" x2="0" y2="1"><stop offset=".3" stop-color="#1b2350"/><stop offset=".62" stop-color="#3a4779"/></linearGradient></defs>' + R(-800, -400, 2000, 1000, 'url(#nsky)');
      for (let i = 0; i < 110; i++) s += C((f() * 560 - 85).toFixed(0), (f() * 380 - 90).toFixed(0), (.6 + f()).toFixed(1), '#dfe5ff', `opacity="${(.3 + f() * .4).toFixed(1)}"`);
      edges.forEach(([i, j]) => { if (i < c.k && j < c.k) s += S(`M${a[i]}L${a[j]}`, '#f6e7b4', 2); });
      c.set.forEach((t, i) => { const [x, y] = a[i], r = won ? 23 : 17, z = [15, 12, 12, 15, 17, 13][ti(t)]; s += piece(c, i, C(x, y, r, TINT[ti(t)], 'opacity=".2"') + P(`M${x} ${y - z}Q${x + 2} ${y - 2} ${x + z} ${y}Q${x + 2} ${y + 2} ${x} ${y + z}Q${x - 2} ${y + 2} ${x - z} ${y}Q${x - 2} ${y - 2} ${x} ${y - z}Z`, TINT[ti(t)])); });
      if (c.next && !won) s += C(a[c.k][0], a[c.k][1], 13, 'none', 'stroke="#f6e7b4" stroke-width="2" stroke-dasharray="3 5"') + C(a[c.k][0], a[c.k][1], 3.5, '#f6e7b4');
      s += P('M-800 300L0 292C60 262 110 266 170 286S300 268 390 250L1200 260V1200H-800Z', '#27315f') + P('M-800 330L0 320C80 292 150 312 220 316S330 294 390 300L1200 310V1200H-800Z', '#141a3c');
      if (won && !c.mini) s += T(195, 306, 18, name, '#f6e7b4', 'middle', 600);
      return s + P('M322 300V280L337 268L352 280V300Z', '#0d1230') + R(332, 283, 10, 10, c.nap ? '#27315f' : '#f6d98a') + (c.nap ? P('M352 4a26 26 0 1 0 22 38a21 21 0 0 1 -22 -38Z', '#f9edc4') : '');
    }
  };

  const BG = [['#f4bd2a', ['#d8402b', '#14438c', '#ffffff', '#161616']], ['#f3ead6', ['#d8402b', '#14438c', '#f4bd2a', '#161616']], ['#bcd7ea', ['#d8402b', '#14438c', '#ffffff', '#161616']], ['#f2a08a', ['#14438c', '#ffffff', '#161616', '#f4bd2a']]];
  // Square tiles [x, y, size] for each count, so every poster is a whole composition.
  const TILES = [[], [3, [0, 0, 3]], [3, [0, 1, 2], [2, 0, 1]], [3, [0, 1, 2], [2, 0, 1], [2, 2, 1]], [3, [0, 1, 2], [2, 0, 1], [2, 2, 1], [0, 0, 1]], [3, [0, 1, 2], [2, 0, 1], [2, 2, 1], [0, 0, 1], [2, 1, 1]], [3, [0, 1, 2], [2, 0, 1], [2, 2, 1], [0, 0, 1], [2, 1, 1], [1, 0, 1]], [4, [0, 0, 2], [2, 2, 2], [2, 0, 2], [0, 2, 1], [1, 2, 1], [0, 3, 1], [1, 3, 1]], [4, [0, 1, 3], [0, 0, 1], [1, 0, 1], [2, 0, 1], [3, 0, 1], [3, 1, 1], [3, 2, 1], [3, 3, 1]], [3, ...[0, 1, 2].flatMap(y => [0, 1, 2].map(x => [x, y, 1]))]];
  const SHAPE = ['Arch', 'Quarter circle', 'Circle', 'Stripes', 'Triangle', 'Square'];
  const shape = (t, x, y, q, a, b) => { const o = f => f === '#ffffff' ? 'stroke="#161616" stroke-width="2"' : '', h = q / 2; return [
    () => P(`M${x} ${y + q}V${y + h}A${h} ${h} 0 0 1 ${x + q} ${y + h}V${y + q}Z`, a, o(a)) + P(`M${x + q * .3} ${y + q}V${y + h}A${q * .2} ${q * .2} 0 0 1 ${x + q * .7} ${y + h}V${y + q}Z`, b, o(b)),
    () => P(`M${x} ${y + q}A${q} ${q} 0 0 1 ${x + q} ${y}V${y + q}Z`, a, o(a)),
    () => C(x + h, y + h, h, a, o(a)) + C(x + h, y + h, q * .18, b, o(b)),
    () => [0, .35, .7].map(d => R(x, y + q * d, q, q * .3, a, o(a))).join(''),
    () => P(`M${x} ${y + q}L${x + h} ${y}L${x + q} ${y + q}Z`, a, o(a)),
    () => R(x, y, q, q, a, o(a)) + P(`M${x} ${y + h}A${h} ${h} 0 0 1 ${x + q} ${y + h}Z`, b, o(b))][ti(t)](); };
  const bold = {
    name: 'Bold shapes', about: 'Every task changes the poster', tab: 'Posters', title: 'Posters', cap: 9, day: w => w, item: (s, d) => d + '’s poster', added: t => SHAPE[ti(t)] + ' added',
    font: 'Archivo:wght@400;500;600;700;800', head: "Archivo,system-ui,sans-serif", body: "Archivo,system-ui,sans-serif", hw: 800,
    c: { bg: '#ffffff', ink: '#161616', mut: '#4a4a4a', line: '#161616', pri: '#14438c', on: '#ffffff', sel: '#f7d374', field: '#ffffff', rad: '0px' },
    scene(c) {
      const [bg, ink] = pick(BG, c.seed), [n, ...t] = TILES[c.k], u = 312 / (n || 1);
      let s = '';
      if (!c.k && c.next) s += R(95, 70, 200, 200, 'none', 'stroke="#161616" stroke-width="3" stroke-dasharray="10 9"');
      c.set.forEach((type, i) => { const [x, y, q] = t[i], j = i + (c.seed >> 2); s += piece(c, i, shape(type, 39 + x * u + 2, 14 + y * u + 2, q * u - 4, pick(ink, j), pick(ink, j + 1 + (j >> 2) % 3))); });
      return full(bg) + (c.nap ? `<g transform="translate(45 4) scale(.77)">${s}</g>` + R(75, 272, 240, 54, '#161616') + T(195, 309, 28, 'Time off', '#ffffff', 'middle', 800) : s);
    }
  };

  const PN = ['Rubber plant', 'Shrub', 'Cactus', 'Snake plant', 'Tulips', 'Lavender'];
  const PLANT = [
    (x, y) => [-1, 1].map(d => P(`M${x} ${y}C${x + d * 6} ${y - 34} ${x + d * 26} ${y - 46} ${x + d * 34} ${y - 40}C${x + d * 32} ${y - 20} ${x + d * 16} ${y - 4} ${x} ${y}Z`, '#3f7650')).join('') + P(`M${x} ${y}C${x - 16} ${y - 28} ${x - 10} ${y - 58} ${x} ${y - 68}C${x + 10} ${y - 58} ${x + 16} ${y - 28} ${x} ${y}Z`, '#2c5b3d'),
    (x, y) => [[-20, -26], [18, -30], [-10, -50], [14, -56], [0, -38]].map(([a, b]) => S(`M${x} ${y}L${x + a} ${y + b}`, '#2c5b3d', 2.5) + C(x + a, y + b, 11, '#6ba06f') + C(x + a - 3, y + b - 3, 4, '#9cc79b')).join(''),
    (x, y) => R(x - 12, y - 56, 24, 60, '#4c8560', 'rx="12"') + S(`M${x + 12} ${y - 24}H${x + 24}V${y - 40}`, '#4c8560', 11) + S(`M${x - 4} ${y - 46}V${y - 8}M${x + 5} ${y - 46}V${y - 8}`, '#8dbb95', 2) + C(x, y - 58, 7, '#d8567a'),
    (x, y) => [[-14, -52, '#3f7650'], [12, -60, '#4c8560'], [0, -78, '#2c5b3d']].map(([d, h, f]) => P(`M${x + d * .4 - 6} ${y}Q${x + d - 9} ${y + h * .5} ${x + d} ${y + h}Q${x + d + 9} ${y + h * .5} ${x + d * .4 + 6} ${y}Z`, f, 'stroke="#d9dc8f" stroke-width="1.5"')).join(''),
    (x, y) => [-15, 0, 15].map((d, i) => S(`M${x} ${y}Q${x + d * .3} ${y - 26} ${x + d} ${y - 44 - (i === 1 ? 14 : 0)}`, '#3f7650', 3.5) + P(`M${x + d - 9} ${y - 62 - (i === 1 ? 14 : 0)}l4.500 5l4.500 -8l4.500 8l4.500 -5v12a9 9 0 0 1 -18 0Z`, pick(['#d8567a', '#e88f3c', '#d8567a'], i))).join(''),
    (x, y) => [-24, -12, 0, 12, 24].map(d => S(`M${x} ${y}Q${x + d * .4} ${y - 30} ${x + d} ${y - 54 + Math.abs(d) * .5}`, '#4c8560', 3) + S(`M${x + d * .75} ${y - 36 + Math.abs(d) * .3}L${x + d} ${y - 56 + Math.abs(d) * .5}`, '#8064a8', 8)).join('')];
  const WALL = [['#f3d3c7', '#dcebe6'], ['#dfe3c8', '#dceaf0'], ['#f0e2c0', '#dcebe6'], ['#d5dfe8', '#eaf1ee']];
  const garden = {
    name: 'Greenhouse', about: 'Fill your shelves with plants', tab: 'Gardens', title: 'Gardens', cap: 8, day: w => w + '’s garden', item: (s, d) => d + '’s garden', added: t => PN[ti(t)] + ' added',
    font: 'Gilda+Display&family=Nunito+Sans:wght@400;500;600;700', head: "'Gilda Display',Georgia,serif", body: "'Nunito Sans',system-ui,sans-serif", hw: 400,
    c: { bg: '#fdf3ef', ink: '#2b3f33', mut: '#5d5a52', line: '#a87a69', pri: '#2c5b3d', on: '#ffffff', sel: '#f3d3c7', field: '#ffffff', rad: '12px' },
    scene(c) {
      const [fr, gl] = pick(WALL, c.seed), frame = c.nap ? '#c9b3b4' : fr;
      let s = full(c.nap ? '#8f93ab' : gl);
      for (let i = -6; i < 16; i++) s += C(i * 52 + (c.seed * 7) % 40, 300 + (i * 37 + c.seed) % 30, 62 + (i * i * 13) % 26, c.nap ? '#7d829c' : '#c3dccb');
      for (let x = -405; x < 800; x += 130) s += R(x + 118, -400, 12, 690, frame) + P(`M${x} 290L${x + 118} 120V210L${x + 40} 290Z`, '#ffffff', 'opacity=".3"');
      s += R(-800, 60, 2000, 10, frame);
      [150, 300].forEach(y => s += R(-800, y, 2000, 12, '#a9714b') + R(-800, y + 12, 2000, 5, '#845434'));
      const pot = (i, x, y) => P(`M${x - 20} ${y - 38}H${x + 20}L${x + 15} ${y}H${x - 15}Z`, pick(['#c0643f', '#d98b62', '#b7553a', '#5f8791'], i + c.seed)) + R(x - 23, y - 42, 46, 9, pick(['#a84d30', '#bd6f47', '#98422b', '#4a6f79'], i + c.seed), 'rx="2"');
      for (let i = 0; i < 8; i++) {
        const x = 54 + (i % 4) * 94, y = i < 4 ? 300 : 150;
        if (i < c.k) s += piece(c, i, PLANT[ti(c.set[i])](x, y - 36) + pot(i, x, y));
        else if (i === c.k && c.next) s += S(`M${x} ${y - 38}v-12M${x} ${y - 46}q-9 0 -10 -9q9 0 10 9M${x} ${y - 46}q9 0 10 -9q-9 0 -10 9`, '#3f7650', 3) + pot(i, x, y);
      }
      return s + floor(317, frame);
    }
  };

  const SP = ['#e2855a', '#8fae66', '#e9dcc0', '#6bb0a7', '#d9a441', '#b887b0'];
  const books = {
    name: 'Bookshelf', about: 'Shelve a book for every task', tab: 'Library', title: 'Library', cap: 12, day: w => w + '’s shelf', item: (s, d) => d + '’s shelf', added: () => 'Book shelved',
    font: 'Libre+Baskerville:wght@400;700&family=Figtree:wght@400;500;600;700', head: "'Libre Baskerville',Georgia,serif", body: "Figtree,system-ui,sans-serif", hw: 400, dark: true,
    c: { bg: '#17343a', ink: '#f7efdd', mut: '#c3d0c8', line: '#5f8084', pri: '#d9a441', on: '#1b2a2c', sel: '#2f565c', field: '#20444a', rad: '4px' },
    scene(c) {
      const f = rnd(c.seed * 31 + 5); let s = full('#1f444b'), x = 40;
      [148, 306].forEach(y => s += R(-800, y, 2000, 12, '#8a5a36') + R(-800, y + 12, 2000, 6, '#5f3b22'));
      s += R(290, 138, 54, 10, '#c69a4a', 'rx="2"') + R(314, 72, 6, 68, '#c69a4a') + P('M286 76L298 34H336L348 76Z', c.nap ? '#6f7f74' : '#f3dc9c') + (c.nap ? '' : P('M286 76H348L384 148H250Z', '#f3dc9c', 'opacity=".16"'));
      for (let i = 0; i < 12; i++) {
        if (i === 7) x = 40;
        const t = ti(c.set[i]), low = i < 7, w = (low ? 32 : 28) + Math.floor(f() * 8) + (i < c.k && (t === 0 || t === 3) ? 7 : 0), h = 84 + Math.floor(f() * 38), y = low ? 306 : 148, d = '#4a2f1c';
        if (i < c.k) s += piece(c, i, R(x, y - h, w, h, SP[t], 'rx="2"') + R(x, y - h + 12, w, 4, d, 'opacity=".7"') + R(x, y - 20, w, 4, d, 'opacity=".7"') + (i % 3 === 1 ? C(x + w / 2, y - h * .55, 6, d, 'opacity=".6"') : i % 3 === 2 ? R(x + 5, y - h * .7, w - 10, 22, d, 'opacity=".45" rx="2"') : R(x + w / 2 - 3, y - h + 28, 6, h - 62, d, 'opacity=".45" rx="2"')));
        else if (i === c.k && c.next) s += R(x + 1, y - h + 1, w - 2, h - 2, 'none', 'rx="2" stroke="#f3dc9c" stroke-width="2" stroke-dasharray="5 5"');
        x += w + 4;
      }
      return s;
    }
  };

  const K = 'stroke="#0d3a4a" stroke-width="2.5" stroke-linejoin="round"';
  const fish = (a, b) => P('M-18 0L-38 -15V15Z', b, K) + P('M-26 0C-12 -24 18 -22 30 0C18 22 -12 24 -26 0Z', a, K) + P('M-2 -18C4 -6 4 6 -2 18C5 18 10 16 14 14C18 4 18 -4 14 -14C10 -16 5 -18 -2 -18Z', b) + C(20, -4, 3, '#0d2f3f');
  const SEA = ['Manta ray', 'Jellyfish', 'Yellow tang', 'Seahorse', 'Sea turtle', 'Striped fish'];
  const SWIM = [
    () => P('M34 0C20 -10 14 -26 0 -26C-2 -14 -10 -6 -20 0C-10 6 -2 14 0 26C14 26 20 10 34 0Z', '#8fa3c7', K) + S('M-20 0Q-34 -4 -42 6', '#0d3a4a', 2.5) + C(24, -3, 2, '#0d2f3f') + C(24, 3, 2, '#0d2f3f'),
    () => S('M-14 0q-6 14 0 28M-5 0q6 16 0 34M5 0q-6 16 0 32M14 0q5 12 0 26', '#f5b8cf', 3.5) + P('M-24 2a24 24 0 0 1 48 0Z', '#f5b8cf', K),
    () => fish('#f4e36b', '#f7b733'),
    () => S('M4 -12Q-12 -4 -2 10Q8 22 -2 30Q-14 32 -12 22', '#0d3a4a', 15) + S('M4 -12Q-12 -4 -2 10Q8 22 -2 30Q-14 32 -12 22', '#f7b733', 10) + P('M0 -22L24 -18L22 -11L6 -6Z', '#f7b733', K) + C(8, -16, 2.2, '#0d2f3f'),
    () => `<g transform="rotate(35)">${E(14, 24, 7, 17, '#a5d193', K)}</g><g transform="rotate(-35)">${E(14, -24, 7, 17, '#a5d193', K)}</g>` + E(-28, 9, 9, 5, '#a5d193', K) + E(-28, -9, 9, 5, '#a5d193', K) + E(38, 0, 11, 9, '#a5d193', K) + E(0, 0, 31, 23, '#4f8a55', K) + E(0, 0, 19, 13, '#a5d193') + C(42, -3, 2, '#0d2f3f'),
    () => fish('#ff9a7c', '#ffffff')];
  const reef = {
    name: 'Coral reef', about: 'A new visitor for every task', tab: 'Reefs', title: 'Reefs', cap: 8, day: w => w + '’s reef', item: (s, d) => d + '’s reef', added: t => SEA[ti(t)] + ' arrived',
    font: 'Quicksand:wght@500;600;700', head: "Quicksand,system-ui,sans-serif", body: "Quicksand,system-ui,sans-serif", hw: 700,
    c: { bg: '#eefaf8', ink: '#0d3a4a', mut: '#3f6370', line: '#55909a', pri: '#0b6178', on: '#ffffff', sel: '#bfe6e4', field: '#ffffff', rad: '23px' },
    scene(c) {
      const f = rnd(c.seed * 53 + 7), id = 'sea' + (c.nap ? 'n' : ''), out = '#0d3a4a';
      const spots = [[82, 62], [196, 78], [306, 56], [136, 132], [262, 138], [72, 196], [196, 200], [320, 200]].map(p => [f(), p]).sort((a, b) => a[0] - b[0]).map(p => p[1]);
      const line = (d, a) => S(d, out, 15) + S(d, a, 10), coral = (x, a) => line(`M${x} 304V252M${x} 288Q${x - 20} 284 ${x - 20} 262M${x} 280Q${x + 18} 276 ${x + 18} 250`, a), fan = (x, a) => P(`M${x} 306C${x - 46} 288 ${x - 38} 240 ${x} 240S${x + 46} 288 ${x} 306Z`, a, K) + S(`M${x} 304V250M${x} 300L${x - 20} 260M${x} 300L${x + 20} 260`, '#ffffff', 2.5, 'opacity=".6"'), star = x => P(`M${x} 296l6 13l14 2l-10 10l3 14l-13 -7l-13 7l3 -14l-10 -10l14 -2Z`, '#f7b733', K);
      let s = `<defs><linearGradient id="${id}" x1="0" y1="0" x2="0" y2="1"><stop offset=".25" stop-color="${c.nap ? '#2c6f8c' : '#9be0df'}"/><stop offset=".7" stop-color="${c.nap ? '#0d3a5a' : '#3ba3b5'}"/></linearGradient></defs>` + R(-800, -400, 2000, 1000, `url(#${id})`);
      if (!c.nap) s += P('M60 -400L150 300H30L-60 -400ZM260 -400L330 300H250L170 -400Z', '#ffffff', 'opacity=".14"');
      [[20, 150], [150, 96], [372, 120]].forEach(([x, h]) => s += S(`M${x} 310q-14 -${h / 6} 0 -${h / 3}t0 -${h / 3}t0 -${h / 3}`, c.nap ? '#164a68' : '#2b8a93', 10));
      s += P('M-800 300C-200 280 40 310 190 292S500 300 1200 288V1200H-800Z', c.nap ? '#8a8f86' : '#f0d9a6');
      const d = [x => coral(x, '#f2735c'), x => fan(x, '#c98ac4'), star, x => coral(x, '#f5b8cf'), x => fan(x, '#f7b733')], q = c.seed % 5;
      s += d[q](86) + d[(q + 1 + c.seed % 2) % 5](216) + d[(q + 3) % 5](326);
      c.set.forEach((t, i) => { const [x, y] = spots[i]; s += piece(c, i, `<g transform="translate(${x} ${y}) scale(${x > 210 && ti(t) !== 1 ? -1 : 1} 1)">${SWIM[ti(t)]()}</g>`); });
      if (c.next && c.k < 8) { const [x, y] = spots[c.k]; s += E(x, y, 27, 17, '#ffffff', 'opacity=".3"') + E(x, y, 27, 17, 'none', 'stroke="#ffffff" stroke-width="2.5" stroke-dasharray="5 6"'); }
      return s + [[148, 168], [154, 150], [360, 130], [366, 112], [30, 110]].map(([x, y], i) => C(x, y, 3 + i % 3, 'none', 'stroke="#ffffff" stroke-width="1.6" opacity=".7"')).join('');
    }
  };

  const GROOVE = ['#f28b66', '#9ccb6b', '#fdeef0', '#7cc6b5', '#f5bf4f', '#ef7fa4'];
  const A1 = ['Slow', 'Blue', 'Golden', 'Quiet', 'Second', 'Paper', 'Velvet', 'Sunday', 'Long', 'Little', 'Warm', 'Silver'], A2 = ['Morning', 'Kitchen', 'Static', 'Window', 'Harbor', 'Detour', 'Garden', 'Weather', 'Letters', 'Lights', 'Avenue', 'Echoes'];
  const album = s => pick(A1, s) + ' ' + pick(A2, Math.floor(s / 12));
  const records = {
    name: 'Record player', about: 'Fill a record, track by track', tab: 'Records', title: 'Records', cap: 8, day: (w, s) => album(s), item: s => album(s), added: () => 'Track added',
    font: 'Outfit:wght@400;500;600;700', head: "Outfit,system-ui,sans-serif", body: "Outfit,system-ui,sans-serif", hw: 700, dark: true,
    c: { bg: '#3a1f3d', ink: '#fdeef0', mut: '#dcbfd0', line: '#a07a9f', pri: '#f5bf4f', on: '#3a1f3d', sel: '#5d3760', field: '#4a2a4d', rad: '14px' },
    scene(c) {
      if (c.cover) {
        let s = R(-800, -800, 2000, 2000, '#4a2a4d') + R(35, 10, 320, 320, pick(['#2c4a5a', '#5d3760', '#7a3b3b', '#3d4b2b', '#274b6d'], c.seed)); const sh = c.seed % 4;
        c.set.forEach((t, i) => { const r = 148 * (c.k - i) / c.k, f = GROOVE[ti(t)]; s += [() => C(195, 170, r, f), () => R(195 - r, 170 - r, r * 2, r * 2, f), () => P(`M${195 - r} 318V${318 - r}A${r} ${r} 0 0 1 ${195 + r} ${318 - r}V318Z`, f), () => P(`M195 ${170 - r}L${195 + r} 170L195 ${170 + r}L${195 - r} 170Z`, f)][sh](); });
        return s;
      }
      let s = full('#5d3760') + R(14, 8, 362, 324, '#c98a55', 'rx="18"') + R(24, 18, 342, 304, '#e3ad76', 'rx="10"') + C(172, 170, 140, '#1c1220');
      for (let i = 0; i < 8; i++) { const r = 130 - i * 10.5, nx = i === c.k && c.next; s += i < c.k ? piece(c, i, C(172, 170, r, 'none', `stroke="${GROOVE[ti(c.set[i])]}" stroke-width="7"`)) : C(172, 170, r, 'none', nx ? 'stroke="#fdeef0" stroke-width="2.5" stroke-dasharray="6 7"' : 'stroke="#4a3a4e" stroke-width="1.5"'); }
      return s + C(172, 170, 42, pick(['#f5bf4f', '#ef7fa4', '#7cc6b5', '#f28b66'], c.seed)) + C(172, 170, 5, '#1c1220') + T(172, 153, 15, c.nap ? 'Paused' : c.n ? c.n + (c.n === 1 ? ' track' : ' tracks') : 'Side A', '#1c1220', 'middle', 700) + `<g transform="rotate(${c.nap ? 0 : 16 + c.k * 2.9} 328 56)">` + C(328, 56, 19, '#6b4a3a') + S('M328 56V206L318 232', '#3a1f3d', 10) + S('M328 56V206L318 232', '#f6ede4', 6.5) + R(307, 226, 17, 28, '#f6ede4', 'rx="3" stroke="#3a1f3d" stroke-width="2" transform="rotate(20 315 240)"') + C(328, 56, 8, '#f6ede4') + '</g>' + C(340, 296, 13, '#6b4a3a') + R(338.500, 285, 3, 11, '#f6ede4');
    }
  };

  const G = ['#d3dcae', '#9aa873', '#5a6a42', '#20291a'];
  const LEVELS = ['Forest', 'Cave', 'Rooftop', 'Cloud', 'Beach', 'Desert'];
  const handheld = {
    name: 'Handheld', about: 'Plant seeds across a pixel world', tab: 'Walks', title: 'Walks', cap: 8, day: (w, s) => pick(LEVELS, s) + ' walk', item: s => pick(LEVELS, s) + ' walk', added: () => 'Seed planted',
    font: 'Pixelify+Sans:wght@400;500;600&family=Work+Sans:wght@400;500;600;700', head: "'Pixelify Sans',monospace", task: "'Work Sans',system-ui,sans-serif", tw: 600, body: "'Work Sans',system-ui,sans-serif", hw: 500,
    c: { bg: '#e4eac9', ink: '#20291a', mut: '#465235', line: '#5a6a42', pri: '#3d4b2b', on: '#f1f5dd', sel: '#c3cf98', field: '#f1f5dd', rad: '0px' },
    scene(c) {
      const u = 6, B = (x, y, w, h, n) => R(x * u, y * u, w * u, h * u, G[n]), X = [11, 18, 25, 32, 39, 46, 53, 60], lv = c.seed % 6, f = rnd(c.seed * 41 + 3), up = [0, 1, 2, 3].map(() => [0, 8, 12][Math.floor(f() * 3)]), g = i => 47 - up[i >> 1];
      let s = `<g shape-rendering="crispEdges">` + full(G[0]);
      if (lv === 1) { for (let x = -70; x < 140; x += 9) { const h = 5 + (x * x + c.seed) % 9; s += B(x, -60, 9, 60 + h, 1) + B(x + 3, h, 3, 4, 1); } }
      else [[6, 17], [28, 13], [47, 18]].forEach(([x, y]) => s += B(x, y, 9, 2, 1) + B(x + 2, y - 1, 5, 1, 1));
      for (let x = -66; x < 130; x += 22) s += [() => B(x + 4, 43, 9, 2, 1) + B(x + 5, 40, 7, 3, 1) + B(x + 6, 37, 5, 3, 1) + B(x + 7, 34, 3, 3, 1) + B(x + 8, 45, 1, 2, 1) + B(x + 15, 42, 5, 3, 1) + B(x + 16, 39, 3, 3, 1) + B(x + 17, 45, 1, 2, 1), () => B(x + 2, 40, 6, 7, 1) + B(x + 4, 36, 2, 4, 1), () => B(x, 30, 9, 17, 1) + B(x + 2, 33, 2, 2, 0) + B(x + 5, 33, 2, 2, 0) + B(x + 2, 38, 2, 2, 0) + B(x + 11, 36, 8, 11, 1) + B(x + 13, 39, 2, 2, 0), () => B(x, 43, 14, 4, 1) + B(x + 3, 41, 8, 2, 1), () => B(x + 9, 32, 1, 15, 1) + B(x + 5, 31, 9, 2, 1) + B(x + 4, 33, 2, 2, 1) + B(x + 13, 33, 2, 2, 1), () => B(x + 8, 34, 3, 13, 1) + B(x + 4, 38, 2, 5, 1) + B(x + 4, 42, 5, 2, 1) + B(x + 13, 36, 2, 5, 1) + B(x + 10, 40, 5, 2, 1)][lv]();
      s += R(-800, 282, 2000, 1200, G[2]) + R(-800, 282, 2000, 6, G[3]);
      for (let x = -66; x < 130; x += 6) s += B(x, 49, 3, 1, 3) + B(x + 3, 52, 3, 1, 3);
      up.forEach((h, i) => { if (h) s += B(X[i * 2] - 5, 47 - h, 14, 2, 2) + B(X[i * 2] - 5, 47 - h, 14, .5, 3); });
      const seed = (x, y) => B(x, y - 1, 1, 4, 3) + B(x - 2, y - 2, 2, 1, 3) + B(x - 2, y - 1, 1, 1, 3) + B(x + 1, y - 3, 2, 1, 3) + B(x + 2, y - 2, 1, 1, 3) + B(x - 1, y + 2, 3, 2, 3);
      c.set.forEach((t, i) => { const x = X[i], y = g(i); if (i < c.k - 1 || c.mini) s += B(x, y - 3, 1, 3, 2) + [() => B(x - 1, y - 6, 3, 3, 3), () => B(x - 1, y - 5, 1, 2, 3) + B(x + 1, y - 5, 1, 2, 3), () => B(x - 1, y - 5, 3, 2, 3) + B(x, y - 6, 1, 1, 3), () => B(x - 2, y - 5, 5, 2, 3), () => B(x - 2, y - 5, 5, 2, 3) + B(x - 1, y - 6, 3, 1, 3), () => B(x - 1, y - 7, 1, 2, 3) + B(x + 1, y - 7, 1, 2, 3) + B(x - 1, y - 5, 3, 2, 3)][ti(t)](); });
      if (c.next && c.k < 8) s += seed(X[c.k], g(c.k) - 4);
      const p = c.k ? [X[c.k - 1] + (c.mini ? 3 : -2), g(c.k - 1)] : [4, 47], y = p[1] - 8, x = p[0] - 3;
      if (c.k && (c.mini || c.nap || c.k > 7)) { const q = c.k > 7 ? x - 6 : x + 9; s += B(q, y + 7, 5, 1, 3) + B(q + 1, y + 4, 3, 3, 3) + B(q + 2, y + 2, 1, 2, 3) + B(q + 2, y + 5, 1, 2, 0); }
      s += `<g${c.happy ? ' class="new"' : ''}>` + B(x, y, 7, 6, 3) + B(x + 1, y + 1, 5, 3, 0) + (c.nap ? B(x + 1, y + 3, 2, 1, 3) + B(x + 4, y + 3, 2, 1, 3) : B(x + 2, y + 2, 1, 1, 3) + B(x + 4, y + 2, 1, 1, 3)) + B(x + 1, y + 6, 2, 2, 3) + B(x + 4, y + 6, 2, 2, 3) + '</g>';
      for (let i = 0; i < c.k && !c.mini; i++) s += seed(5 + i * 6, 5);
      return s + '</g>' + (c.nap ? R(117, 90, 156, 48, G[3]) + `<text x="195" y="123" font-size="26" fill="${G[0]}" text-anchor="middle" font-family="'Pixelify Sans',monospace">Paused</text>` : '');
    }
  };

  const TREE = ['Tree', 'M58 282V236M58 240C34 240 34 192 58 188C82 192 82 240 58 240Z'], FENCE = ['Fence', 'M326 262H384M326 272H384M332 282V254M346 282V254M360 282V254M374 282V254'];
  const BUILD = [
    ['cottage', ['Cottage', 'M120 282V190H230V282Z', 'M106 190L175 126L244 190Z', 'M162 282V228H190V282Z'], ['Window', 'M130 210H152V234H130ZM141 210V234M130 222H152'], ['Window', 'M199 210H221V234H199ZM210 210V234M199 222H221'], ['Chimney', 'M204 153V112H222V170Z'], ['Side room', 'M230 282V212H316V282Z', 'M238 184H300L326 212H230V190Z'], ['Side window', 'M254 230H294V258H254ZM274 230V258'], TREE, FENCE],
    ['barn', ['Barn', 'M110 282V198H260V282Z', 'M98 198L120 152L185 122L250 152L272 198Z', 'M152 282V222H218V282Z'], ['Door braces', 'M152 282L218 222M152 222L218 282'], ['Hayloft', 'M170 160H200V188H170Z'], ['Silo', 'M278 282V158H318V282Z', 'M278 158A20 20 0 0 1 318 158Z'], ['Weather vane', 'M185 122V88M170 98H200M193 91L200 98L193 105'], ['Side window', 'M120 218H142V242H120ZM131 218V242'], TREE, FENCE],
    ['townhouse', ['Townhouse', 'M130 282V186H240V282Z', 'M122 186H248V172H122Z', 'M144 282V224H174V282Z'], ['Shop window', 'M186 214H230V254H186ZM208 214V254'], ['Second floor', 'M130 172V94H240V172Z', 'M122 94H248V80H122Z'], ['Window', 'M146 112H170V150H146ZM146 131H170'], ['Window', 'M200 112H224V150H200ZM200 131H224'], ['Garage', 'M240 282V216H318V282Z', 'M240 216H326V206H248Z', 'M254 282V234H304V282ZM254 250H304M254 266H304'], TREE, ['Roof garden', 'M150 80V64M143 66Q150 46 157 66ZM185 80V60M176 62Q185 38 194 62ZM220 80V64M213 66Q220 46 227 66Z']],
    ['lighthouse', ['Lighthouse', 'M150 282L164 136H206L220 282Z', 'M166 136V104H204V136Z', 'M158 104L185 80L212 104Z', 'M172 282V246H198V282Z'], ['Light', 'M212 112L318 84M212 120H326M212 128L318 156'], ['Stripe', 'M161 170H209L212 200H158Z'], ['Keeper’s hut', 'M222 282V232H304V282Z', 'M214 232L234 206H292L312 232Z'], ['Hut window', 'M246 246H280V268H246ZM263 246V268'], ['Stripe', 'M155 228H215L216 240H154Z'], TREE, ['Gulls', 'M70 110q10 -12 18 0q8 -12 18 0M100 146q8 -10 14 0q6 -10 14 0']]];
  // Parts that belong together stay in order; the groups are shuffled per day.
  const GROUPS = [[[1], [2], [3], [4, 5], [6], [7]], [[1], [2], [3], [4], [5], [6], [7]], [[1], [2, 3, 4, 7], [5], [6]], [[1], [2], [3, 4], [5], [6], [7]]];
  const plans = s => { const b = pick(BUILD, s), f = rnd(s + 17); f(); return [b[1], ...pick(GROUPS, s).map(g => [f(), g]).sort((a, c) => a[0] - c[0]).flatMap(x => x[1]).map(i => b[i + 1])]; };
  const BACK = ['M330 50m-20 0a20 20 0 1 0 40 0a20 20 0 1 0 -40 0M330 18V8M330 92V82M298 50H288M372 50H362M307 27l-7 -7M353 73l7 7M307 73l-7 7M353 27l7 -7', 'M290 70h70a14 14 0 0 0 0 -28a22 22 0 0 0 -42 -4a16 16 0 0 0 -28 32ZM30 50h44a9 9 0 0 0 0 -18a14 14 0 0 0 -27 -2a10 10 0 0 0 -17 20', 'M340 24a24 24 0 1 0 18 40a19 19 0 0 1 -18 -40ZM60 40v10M55 45h10M110 70v8M106 74h8M270 30v8M266 34h8', 'M40 60q12 -14 20 0q10 -14 22 0M92 40q9 -11 16 0q8 -11 17 0M300 56q12 -14 20 0q10 -14 22 0'];
  const HILL = ['', 'M14 282Q70 214 150 262M240 262Q320 206 386 270', 'M14 250L70 196L120 246M262 240L318 180L386 252', 'M14 262H92M298 258H386M14 272H60M330 268H386'];
  const blueprint = {
    name: 'Blueprint', about: 'Design a building, part by part', tab: 'Buildings', title: 'Buildings', cap: 8, day: (w, s) => w + '’s ' + pick(BUILD, s)[0], item: (s, d) => d + '’s ' + pick(BUILD, s)[0], added: (t, k, s) => k < 8 ? plans(s)[k][0] + ' drawn' : 'Detail drawn',
    font: 'Barlow:wght@400;500;600;700', head: "Barlow,system-ui,sans-serif", body: "Barlow,system-ui,sans-serif", hw: 600, dark: true,
    c: { bg: '#123a6e', ink: '#f2f7ff', mut: '#c3d6f0', line: '#6f97cc', pri: '#ffffff', on: '#123a6e', sel: '#2b5a99', field: '#1b4780', rad: '3px' },
    scene(c) {
      const b = plans(c.seed), draw = (d, a, e) => d.slice(1).map(q => P(q, a && q.endsWith('Z') ? a : 'none', e + ' stroke-linejoin="round" stroke-linecap="round"')).join('');
      let s = full('#1d4f91');
      for (let i = -780; i < 1200; i += 20) s += `<path d="M${i} -800V1200M-800 ${i}H1200" stroke="#ffffff" stroke-width="${i % 100 ? .6 : 1.2}" opacity=".16"/>`;
      s += S(pick(BACK, c.seed >> 3), '#8fb2e2', 2) + S('M14 282H386', '#ffffff', 3) + `<g${(c.seed >> 2) % 2 ? ' transform="translate(390 0) scale(-1 1)"' : ''}>` + S(pick(HILL, c.seed >> 5), '#8fb2e2', 2);
      if (c.next && c.k < 8) s += draw(b[c.k], '', 'stroke="#ffd86b" stroke-width="2.5" stroke-dasharray="7 7"');
      for (let i = 0; i < c.k; i++) s += piece(c, i, draw(b[i], '#2b62ab', 'stroke="#ffffff" stroke-width="3"'));
      s += '</g>';
      if (c.k && !c.mini) s += S('M120 308H270M120 302V314M270 302V314', '#c3d6f0', 1.5) + R(157, 298, 76, 20, '#1d4f91') + T(195, 314, 16, c.n + (c.n === 1 ? ' part' : ' parts'), '#f2f7ff', 'middle');
      return s + (c.nap ? R(20, 14, 150, 46, '#1d4f91', 'stroke="#ffd86b" stroke-width="3"') + T(95, 45, 24, 'Time off', '#ffd86b', 'middle', 700) : '');
    }
  };

  const soup = {
    name: 'Soup of the Day', about: 'The original farmhouse kitchen', tab: 'Recipes', title: 'Recipe book', cap: 10, day: w => w + '’s soup', soup: true,
    font: 'Libre+Caslon+Text&family=Mulish:wght@400;500;600;700', head: "'Libre Caslon Text',Georgia,serif", body: "Mulish,system-ui,sans-serif", hw: 400,
    c: { bg: '#f6f1e6', ink: '#3d3a35', mut: '#655e52', line: '#8f836d', pri: '#59674f', on: '#fdfaf2', sel: '#dfe3d3', field: '#fffdf8', rad: '6px' }
  };

  const STYLES = { soup, plain, trail, night, bold, garden, books, reef, records, handheld, blueprint };
  // Beyond a full set the scene stays whole and a small +n counts the extras.
  function scene(style, ctx) {
    const st = STYLES[style], items = ctx.items || [], n = items.length, k = Math.min(n, st.cap);
    const c = { ...ctx, n, k, set: items.slice(0, k), next: !ctx.nap && !ctx.mini };
    return st.scene(c) + (n > k ? R(350, 6, 38, 28, st.c.ink, 'rx="14"') + T(369, 26, 16, '+' + (n - k), st.c.bg, 'middle', 700) : '');
  }
  root.SOUP = { STYLES, TYPES, scene };
  if (typeof module !== 'undefined') module.exports = root.SOUP;
})(typeof window !== 'undefined' ? window : globalThis);
