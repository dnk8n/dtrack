import { beforeAll, describe, expect, test } from 'vitest';

import { ensureProjectWorld, ProjectWorld } from './helpers';

/**
 * The UI ↔ API contract: PostgREST features the react-admin data provider
 * (@raphiniert/ra-data-postgrest) and the UI's queries depend on. If one of
 * these breaks, screens break even though plain CRUD still works.
 */
let w: ProjectWorld;
beforeAll(async () => {
  w = await ensureProjectWorld('contract');
});

describe('UI-API contract', () => {
  test('TC-API-201: column aliasing via select (id,name:username)', async () => {
    const res = await w.power.get('/employees?select=id,name:username&limit=1');
    expect(res.status).toBe(200);
    expect(res.body[0]).toHaveProperty('name');
    expect(res.body[0]).not.toHaveProperty('username');
  });

  test('TC-API-202: jsonb containment filter on embedded relations', async () => {
    // ProjectSelectInput filters projects by area of work this way
    const filter = encodeURIComponent(`[{"id": ${w.aowId}}]`);
    const res = await w.alice.get(`/projects?areas_of_work=cs.${filter}&select=id`);
    expect(res.status).toBe(200);
    expect(res.body.map((r: any) => r.id)).toContain(w.projectId);
  });

  test('TC-API-203: exact counts via Prefer: count=exact', async () => {
    const res = await w.power.get('/employees?select=id&limit=1', {
      Prefer: 'count=exact',
    });
    expect(res.status).toBeLessThan(300);
    const contentRange = res.headers.get('content-range');
    expect(contentRange).toBeTruthy();
    expect(contentRange).toMatch(/\/\d+$/);
  });

  test('TC-API-204: ordering by nested jsonb field (user->name)', async () => {
    // TimeTrackingList sorts by user->name when showing the Employee column
    const res = await w.alice.get('/time_trackings?order=user->name.asc&limit=5');
    expect(res.status).toBe(200);
  });

  test('TC-API-205: created rows come back with Prefer: return=representation', async () => {
    const name = `api contract aow rep ${Date.now()}`;
    const res = await w.power.post(
      '/areas_of_work',
      { name },
      { Prefer: 'return=representation' },
    );
    expect(res.status).toBe(201);
    expect(res.body?.[0]?.name).toBe(name);
    expect(typeof res.body?.[0]?.id).toBe('number');
  });

  test('TC-API-207: creates return the generated id, as the data provider asks', async () => {
    // react-admin 5 rejects a create response without an id. The data
    // provider asks for a single object back (Accept: vnd.pgrst.object+json),
    // and the INSTEAD OF triggers must fill in the generated key.
    const asDataProvider = {
      Accept: 'application/vnd.pgrst.object+json',
      Prefer: 'return=representation',
    };
    const stamp = Date.now();
    const today = new Date().toISOString().slice(0, 10);
    const creates: [string, Record<string, unknown>, typeof w.power][] = [
      ['/areas_of_work', { name: `api contract id aow ${stamp}` }, w.power],
      ['/activities', { name: `api contract id activity ${stamp}` }, w.power],
      ['/areas_of_expertise', { name: `api contract id aoe ${stamp}` }, w.power],
      [
        '/projects',
        {
          name: `api contract id project ${stamp}`,
          description: 'contract',
          lead_ids: [w.aliceId],
          member_ids: [],
          activity_ids: [w.activityId],
          aow_ids: [w.aowId],
        },
        w.power,
      ],
      [
        '/time_trackings',
        {
          description: `api contract id tt ${stamp}`,
          date: today,
          duration: '0.25 hrs',
          user: { id: w.bobId },
          project: { id: w.projectId },
          activity: { id: w.activityId },
          aow: { id: w.aowId },
        },
        w.bob,
      ],
    ];
    for (const [path, body, client] of creates) {
      const res = await client.post(path, body, asDataProvider);
      expect(res.status, path).toBe(201);
      expect(typeof res.body?.id, path).toBe('number');
      const back = await client.get(`${path}?id=eq.${res.body.id}&select=id`);
      expect(back.body, path).toHaveLength(1);
    }
  });

  test('TC-API-206: jsonb arrow filters used by list filters (user->>id)', async () => {
    const res = await w.bob.get(`/time_trackings?user->>id=eq.${w.bobId}&select=id`);
    expect(res.status).toBe(200);
  });
});
