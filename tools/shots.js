// Scripted scenes for tools/make_shots.sh. Injected into a copy of the build (build/shots), never shipped.
// The scene is the page's hash: #1 title, #2 a Shirley correction, #3 the name menu, #4 the purge
// showdown, #5 the win screen, #6 a plain deck (for the cover).
(async () => {
  const wait = (ms) => new Promise((r) => setTimeout(r, ms));
  while (!(memory.exports && memory.exports.qa_advance && fontAdvance.length)) await wait(50);
  const e = memory.exports;
  const scene = parseInt(location.hash.slice(1), 10) || 1;

  // The orange frame of a dialog, read back from the canvas at logical pixel x, y.
  const orange = (x, y) => {
    const d = ctx.getImageData(Math.round(x * zoom) + 1, Math.round(y * zoom) + 1, 1, 1).data;
    return Math.abs(d[0] - 224) < 24 && Math.abs(d[1] - 123) < 24 && Math.abs(d[2] - 40) < 24;
  };
  const message = () => orange(7, 111);
  const crewMenu = () => orange(59, 23);
  const dorseyMenu = () => orange(59, 57);
  const step = (secs) => e.qa_advance(secs);
  const start = () => { e.input(4); e.input(4); step(0.5); };
  // Walk to crew slot i (tapping where they are drawn) until their menu is open.
  const reach = (i) => {
    for (let t = 0; t < 30 && !crewMenu(); t++) {
      const v = e.qa_crew_at(i);
      e.click(Math.floor(v / 1000), v % 1000);
      for (let k = 0; k < 30 && !crewMenu(); k++) step(0.05);
    }
  };
  const shirley = (i) => { reach(i); e.input(4); step(0.02); };
  const dismiss = () => { e.input(4); step(0.02); };

  const showdown = () => {
    e.qa_purge();
    e.input(4);
    step(0.3);
    for (let i = 0; i < 3; i++) {
      reach(i);
      for (let d = 0; d <= i; d++) e.input(1); // qa_purge learns the names in crew order
      e.input(4); step(0.02); dismiss();
    }
    for (let k = 0; k < 120; k++) step(0.1);
    e.click(110, 28);
    for (let k = 0; k < 60 && !dorseyMenu(); k++) step(0.1);
    e.input(1); e.input(1); step(0.02);
  };

  switch (scene) {
    case 1: step(0.6); break;
    case 2: start(); shirley(0); break;
    case 3:
      start();
      for (let i = 0; i < 4; i++) { shirley(i); dismiss(); }
      reach(4); e.input(1); e.input(1); step(0.02);
      break;
    case 4: showdown(); break;
    case 5: showdown(); e.input(4); step(0.02); dismiss(); step(0.6); break;
    case 6: start(); step(2.5); break;
  }
})();
