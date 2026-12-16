/*
  A small stand-in for the design kit's ui.js (the kit's fragment library is not shipped with this site).
  layout.js and system.js import it for one thing: ui.loop(box, play, { still, rest }), which runs a short
  story inside a piece of UI again and again while it is on the screen, carries a pause button, restarts
  when the pointer enters the box and shows the finished picture under reduced motion.
  load, start and grounds are only called for kit fragments, which this site does not use.
*/
const reduced = () => matchMedia('(prefers-reduced-motion: reduce)').matches;
const PAUSE = '<svg viewBox="0 0 14 14" aria-hidden="true"><rect x="3" y="2" width="3" height="10" rx="1"/><rect x="8" y="2" width="3" height="10" rx="1"/></svg>';
const PLAY = '<svg viewBox="0 0 14 14" aria-hidden="true"><path d="M4 2.5v9l7.5-4.5z"/></svg>';

function loop(box, play, { still = () => {}, rest = 600 } = {}) {
  if (reduced()) { still(); return { stop() {} }; }
  let run = 0, visible = false, paused = false, running = false;
  const stopped = () => Promise.reject(new Error('stopped'));
  const api = id => ({ wait: ms => new Promise((ok, no) => setTimeout(() => (id === run && visible && !paused ? ok() : no(new Error('stopped'))), ms)) });
  const go = async () => {
    if (running || paused || !visible) return;
    running = true;
    const id = ++run;
    try {
      for (;;) {
        await play(api(id));
        await api(id).wait(rest);
      }
    } catch { /* stopped: the finished picture stays */ } finally { if (id === run) { running = false; still(); } }
  };
  const halt = () => { run++; running = false; still(); };
  const host = box.closest('[data-ui-pause-host]') || box;
  const button = document.createElement('button');
  button.type = 'button';
  button.className = 'loop-pause';
  const label = () => { button.innerHTML = paused ? PLAY : PAUSE; button.setAttribute('aria-label', paused ? 'Play the animation' : 'Pause the animation'); };
  label();
  button.addEventListener('click', () => { paused = !paused; label(); if (paused) halt(); else go(); });
  host.append(button);
  box.addEventListener('pointerenter', () => { if (paused) return; halt(); go(); });
  new IntersectionObserver(([entry]) => { visible = entry.isIntersecting; if (visible) go(); else halt(); }, { threshold: 0.2 }).observe(box);
  return { stop: halt, stopped };
}

export default { loop, load: async () => {}, start: async () => {}, grounds: async () => {} };
