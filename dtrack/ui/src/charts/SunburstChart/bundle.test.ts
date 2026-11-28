// @vitest-environment node
import { fileURLToPath } from 'node:url';

import type { Rollup } from 'vite';
import { build } from 'vite';
import { expect, test } from 'vitest';

// The zoom calls selection.transition(), a method that d3-transition adds to
// d3-selection as an import side effect. The chart never names an export of
// d3-transition, so a bundler that drops the side effect (Vite 8's Rolldown
// did, via d3's "sideEffects": false barrel) ships a chart whose clicks throw
// "transition is not a function". Only the production bundle shows this: the
// dev server and the jsdom tests load d3 unbundled.
test('TC-UI-004: the production bundle keeps d3-transition for the zoom', async () => {
  const entry = fileURLToPath(new URL('./SunburstZoomChart.tsx', import.meta.url));
  const result = await build({
    configFile: false,
    logLevel: 'silent',
    build: {
      write: false,
      lib: { entry, formats: ['es'], fileName: 'chart' },
      // Only d3 matters here; leave React and MUI out of the bundle.
      rollupOptions: { external: (id) => /^(react|@mui)(\/|$)/.test(id) },
    },
  });
  const [output] = (Array.isArray(result) ? result : [result]) as Rollup.RollupOutput[];
  const code = output.output
    .filter((file): file is Rollup.OutputChunk => file.type === 'chunk')
    .map((chunk) => chunk.code)
    .join('\n');
  expect(
    code.includes('prototype.transition'),
    'selection.prototype.transition is missing from the bundle',
  ).toBe(true);
}, 60_000);
