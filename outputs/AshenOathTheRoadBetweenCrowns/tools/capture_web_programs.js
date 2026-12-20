// Offline only. Inject before navigating to the local game in an isolated
// WebGL review profile. Collect the shader text after Godot and shell edits.
// Capture no framebuffer contents, bindings to saves, or player input.
(() => {
  const shader = new WeakMap(), program = new WeakMap();
  const sources = [], links = [];
  let afterControl = false;
  addEventListener('ashen-oath-first-control', () => { afterControl = true; }, { once: true });
  const gl = WebGL2RenderingContext.prototype;
  function hook(name, inspect) {
    const original = gl[name];
    gl[name] = function (...values) {
      const result = original.apply(this, values);
      inspect(result, ...values);
      return result;
    };
  }
  hook('shaderSource', (_, s, text) => {
    let index = sources.indexOf(text);
    if (index < 0) index = sources.push(text) - 1;
    shader.set(s, index);
  });
  hook('createProgram', p => program.set(p, {
    sources: [], binds: false, phase: window.__ashenOathBoot?.state
  }));
  hook('attachShader', (_, p, s) => program.get(p).sources.push(shader.get(s)));
  for (const name of ['transformFeedbackVaryings', 'bindAttribLocation', 'detachShader']) {
    hook(name, (_, p) => { program.get(p).binds = true; });
  }
  hook('linkProgram', (_, p) => {
    const row = program.get(p);
    links.push({ ...row, afterControl, sources: row.sources.slice() });
  });
  // Collect a clean starting sequence without any earlier queue.
  addEventListener('ashen-oath-boot', () => window.__ashenOpeningPrograms?.clear());
  window.__ashenCapture = () => ({ sources, links });
})();
