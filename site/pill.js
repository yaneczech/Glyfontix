/* The download button, drawn like the app's Add fonts button (PillGoo in LibraryTheme.swift):
   a dark pill with its icon seated at the end. On hover the pill draws back and the icon swells out
   to the right into a coral circle, still joined by a soft neck in which the dark runs into the coral.
   Without JavaScript, or with Reduce Motion, the button stays a plain pill. */
(() => {
  const btn = document.querySelector('.btn.drop');
  if (!btn || matchMedia('(prefers-reduced-motion: reduce)').matches) return;
  const NS = 'http://www.w3.org/2000/svg', M = 10, GAP = 8, CORAL = [255, 114, 71], CARBON = [36, 36, 35];
  const ico = btn.querySelector('.ico');
  const mk = (n, a = {}) => { const e = document.createElementNS(NS, n); for (const k in a) e.setAttribute(k, a[k]); return e; };
  const svg = mk('svg', { class: 'pill', 'aria-hidden': 'true' });
  const grad = mk('linearGradient', { id: 'pillGrad', gradientUnits: 'userSpaceOnUse', y1: 0, y2: 0 });
  const s0 = mk('stop', { offset: 0 }), s1 = mk('stop', { offset: 1 });
  grad.append(s0, s1); svg.append(mk('defs')); svg.firstChild.append(grad);
  const parts = [mk('path'), mk('path'), mk('path')];
  parts.forEach(p => { p.setAttribute('fill', 'url(#pillGrad)'); svg.append(p); });
  btn.prepend(svg);

  const rgb = s => { const t = document.createElement('i'); t.style.color = s; document.body.append(t);
    const c = getComputedStyle(t).color.match(/\d+/g).map(Number); t.remove(); return c; };
  const mix = (a, b, t) => a.map((x, i) => Math.round(x + (b[i] - x) * t));
  const css = c => `rgb(${c.join(',')})`;
  let W, H, pill, text, p = 0, v = 0, target = 0, raf = 0, last = 0;

  // The neck between two circles, the classic metaball connector (same construction as MetaballOutline).
  function neck(c1, r1, c2, r2, spread = 0.38, handle = 2.4) {
    const d = Math.hypot(c2[0] - c1[0], c2[1] - c1[1]);
    if (r2 <= 0.5 || d <= Math.abs(r1 - r2) || d >= r1 + r2 * 2.5) return '';
    const u1 = d < r1 + r2 ? Math.acos((r1 * r1 + d * d - r2 * r2) / (2 * r1 * d)) : 0;
    const u2 = d < r1 + r2 ? Math.acos((r2 * r2 + d * d - r1 * r1) / (2 * r2 * d)) : 0;
    const between = Math.atan2(c2[1] - c1[1], c2[0] - c1[0]);
    const maxSpread = Math.acos(Math.min(Math.max((r1 - r2) / d, -1), 1));
    const a1 = between + u1 + (maxSpread - u1) * spread, a2 = between - u1 - (maxSpread - u1) * spread;
    const a3 = between + Math.PI - u2 - (Math.PI - u2 - maxSpread) * spread, a4 = between - Math.PI + u2 + (Math.PI - u2 - maxSpread) * spread;
    const pt = (c, a, r) => [c[0] + r * Math.cos(a), c[1] + r * Math.sin(a)];
    const p1 = pt(c1, a1, r1), p2 = pt(c1, a2, r1), p3 = pt(c2, a3, r2), p4 = pt(c2, a4, r2);
    const base = Math.min(spread * handle, Math.hypot(p1[0] - p3[0], p1[1] - p3[1]) / (r1 + r2)) * Math.min(1, d * 2 / (r1 + r2));
    const h1 = pt(p1, a1 - Math.PI / 2, r1 * base), h2 = pt(p2, a2 + Math.PI / 2, r1 * base);
    const h3 = pt(p3, a3 + Math.PI / 2, r2 * base), h4 = pt(p4, a4 - Math.PI / 2, r2 * base);
    return `M${p1}C${h1} ${h3} ${p3}L${p4}C${h4} ${h2} ${p2}Z`;
  }
  const circle = (c, r) => `M${c[0] - r},${c[1]}a${r},${r} 0 1,0 ${2 * r},0a${r},${r} 0 1,0 ${-2 * r},0Z`;

  function measure() {
    W = btn.offsetWidth; H = btn.offsetHeight;
    svg.setAttribute('width', W + 2 * M); svg.setAttribute('height', H + 2 * M);
    svg.setAttribute('viewBox', `${-M} ${-M} ${W + 2 * M} ${H + 2 * M}`);
    const cs = getComputedStyle(btn);
    pill = rgb(cs.getPropertyValue('--pill').trim() || '#242423'); text = rgb(cs.getPropertyValue('--pilltext').trim() || '#E8EDDF');
    draw();
  }
  function draw() {
    const circleD = H, pillEnd = W - (circleD + GAP) * p, r = H / 2;
    const rest = W - r, center = rest + (W - circleD / 2 - rest) * p;
    const radius = circleD / 2 * (0.55 + 0.45 * p);
    const pe = Math.max(pillEnd, H);
    const q = Math.min(Math.max(p, 0), 1);
    const from = pillEnd - 1, to = Math.max(center - radius + 2, from + 6);
    grad.setAttribute('x1', from); grad.setAttribute('x2', to);
    s0.setAttribute('stop-color', css(pill)); s1.setAttribute('stop-color', css(mix(pill, CORAL, q)));
    parts[0].setAttribute('d', `M${r},0H${pe - r}A${r},${r} 0 0 1 ${pe - r},${H}H${r}A${r},${r} 0 0 1 ${r},0Z`);
    parts[1].setAttribute('d', circle([center, r], radius));
    parts[2].setAttribute('d', neck([pe - r, r], r, [center, r], radius));
    svg.style.filter = q > 0.01 ? `drop-shadow(0 4px 12px rgba(255,114,71,${(0.35 * q).toFixed(3)}))` : 'none';
    ico.style.left = (center - 9) + 'px'; ico.style.right = 'auto';
    ico.style.color = css(mix(text, CARBON, Math.min(Math.max((q - 0.6) / 0.3, 0), 1)));
  }
  function step(t) {
    const dt = Math.min((t - last) / 1000, 1 / 30); last = t;
    const w = 2 * Math.PI / 0.55, z = 0.72;   // spring: duration .55 s, bounce .28
    v += (-w * w * (p - target) - 2 * z * w * v) * dt; p += v * dt;
    draw();
    if (Math.abs(p - target) > 0.001 || Math.abs(v) > 0.001) raf = requestAnimationFrame(step);
    else { p = target; v = 0; draw(); raf = 0; }
  }
  const go = t => { target = t; if (!raf) { last = performance.now(); raf = requestAnimationFrame(step); } };
  btn.addEventListener('pointerenter', e => { if (e.pointerType === 'mouse') go(1); });
  btn.addEventListener('pointerleave', () => go(0));
  btn.addEventListener('focus', () => { if (btn.matches(':focus-visible')) go(1); });
  btn.addEventListener('blur', () => go(0));
  new ResizeObserver(measure).observe(btn);
  matchMedia('(prefers-color-scheme: dark)').addEventListener('change', measure);
  (document.fonts ? document.fonts.ready : Promise.resolve()).then(measure);
  measure(); btn.classList.add('live');
  window.__pill = { go, get p() { return p; } };
})();
