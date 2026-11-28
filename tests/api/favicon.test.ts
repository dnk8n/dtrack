import { afterAll, beforeAll, describe, expect, test } from 'vitest';

import { API_URI, ensurePersonas, Fixtures } from './helpers';

// A 1×1 PNG, and the ICO signature followed by filler (only the signature
// is checked).
const PNG =
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAIAAACQd1PeAAAADElEQVR4nGP4z8AAAAMBAQDJ/pLvAAAAAElFTkSuQmCC';
const ICO = Buffer.from([0, 0, 1, 0, 1, 0, 16, 16]).toString('base64');

/** GET /rpc/favicon the way nginx does: anonymous, any media type. */
async function fetchFavicon() {
  const res = await fetch(`${API_URI}/rpc/favicon`, { headers: { Accept: '*/*' } });
  return {
    status: res.status,
    type: res.headers.get('content-type'),
    bytes: Buffer.from(await res.arrayBuffer()),
  };
}

let f: Fixtures;
beforeAll(async () => {
  f = await ensurePersonas();
});
afterAll(async () => {
  await f?.power.post('/rpc/clear_favicon');
});

describe('favicon', () => {
  test('TC-FAV-101: only power users can change the favicon', async () => {
    expect((await f.bob.post('/rpc/set_favicon', { image: PNG })).status).toBe(403);
    expect((await f.bob.post('/rpc/clear_favicon')).status).toBe(403);
    const anon = await fetch(`${API_URI}/rpc/set_favicon`, {
      method: 'POST',
      headers: { 'Content-Type': 'application/json' },
      body: JSON.stringify({ image: PNG }),
    });
    expect(anon.status).toBe(401);
  });

  test('TC-FAV-102: an uploaded favicon is served anonymously with its type', async () => {
    const png = await f.power.post('/rpc/set_favicon', { image: PNG });
    expect(png.status).toBe(200);
    expect(png.body).toMatchObject({ media_type: 'image/png' });
    let got = await fetchFavicon();
    expect(got.status).toBe(200);
    expect(got.type).toBe('image/png');
    expect(got.bytes.equals(Buffer.from(PNG, 'base64'))).toBe(true);

    expect((await f.power.post('/rpc/set_favicon', { image: ICO })).status).toBe(200);
    got = await fetchFavicon();
    expect(got.type).toBe('image/x-icon');
    expect(got.bytes.equals(Buffer.from(ICO, 'base64'))).toBe(true);
  });

  test('TC-FAV-103: non-PNG/ICO, oversized or non-base64 uploads are refused', async () => {
    const svg = Buffer.from('<svg xmlns="http://www.w3.org/2000/svg"/>').toString('base64');
    const big = Buffer.concat([
      Buffer.from(PNG, 'base64'),
      Buffer.alloc(64 * 1024),
    ]).toString('base64');
    for (const image of [svg, big, 'not base64!']) {
      const res = await f.power.post('/rpc/set_favicon', { image });
      expect(res.status).toBe(400);
    }
    // The previous favicon is untouched.
    expect((await fetchFavicon()).type).toBe('image/x-icon');
  });

  test('TC-FAV-104: clearing restores the default (404 from the API)', async () => {
    expect((await f.power.post('/rpc/clear_favicon')).status).toBe(204);
    expect((await fetchFavicon()).status).toBe(404);
  });
});
