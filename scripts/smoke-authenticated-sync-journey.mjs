import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const apiBase = process.env.HAYPET_API_BASE || 'http://127.0.0.1:18080/api/v1';
const wsBase = process.env.HAYPET_WS_BASE || 'ws://127.0.0.1:18080/ws';
const [urlA, urlB] = (process.env.HAYPET_WEB_URLS ||
  'http://127.0.0.1:5190,http://127.0.0.1:5191')
  .split(',')
  .map((url) => url.trim())
  .filter(Boolean);

if (!urlA || !urlB) {
  throw new Error('HAYPET_WEB_URLS must contain two URLs');
}

async function launchBrowser() {
  try {
    return await chromium.launch({
      channel: process.env.PW_CHANNEL || 'msedge',
      headless: true,
    });
  } catch (_) {
    return chromium.launch({ headless: true });
  }
}

async function openClient(browser, url) {
  const context = await browser.newContext({
    viewport: { width: 428, height: 882 },
  });
  const page = await context.newPage();
  await page.goto(`${url}/?auth-sync=${Date.now()}`, {
    waitUntil: 'networkidle',
    timeout: 30000,
  });
  await page.waitForSelector('flutter-view', { timeout: 30000 });
  return { context, page };
}

async function api(page, path, { method = 'GET', token, body } = {}) {
  return page.evaluate(
    async ({ apiBase, path, method, token, body }) => {
      const response = await fetch(`${apiBase}${path}`, {
        method,
        headers: {
          'content-type': 'application/json',
          ...(token ? { authorization: `Bearer ${token}` } : {}),
        },
        body: body == null ? undefined : JSON.stringify(body),
      });
      const text = await response.text();
      let data = null;
      try {
        data = text ? JSON.parse(text) : null;
      } catch (_) {
        data = text;
      }
      return { ok: response.ok, status: response.status, data };
    },
    { apiBase, path, method, token, body },
  );
}

function assertOk(response, label) {
  if (!response.ok) {
    throw new Error(`${label} failed: ${response.status} ${JSON.stringify(response.data)}`);
  }
  return response.data;
}

async function putToken(page, token) {
  await page.evaluate((token) => {
    localStorage.setItem('access_token', token);
    localStorage.setItem('flutter.access_token', token);
  }, token);
}

async function connectSyncSocket(page, token) {
  await page.evaluate(
    ({ wsBase, token }) => {
      window.__haypetSyncEvents = [];
      window.__haypetSyncSocket = new WebSocket(`${wsBase}?token=${encodeURIComponent(token)}`);
      window.__haypetSyncSocket.addEventListener('message', (event) => {
        try {
          window.__haypetSyncEvents.push(JSON.parse(event.data));
        } catch (_) {
          window.__haypetSyncEvents.push({ raw: event.data });
        }
      });
    },
    { wsBase, token },
  );
  await page.waitForFunction(
    () => window.__haypetSyncSocket?.readyState === WebSocket.OPEN,
    null,
    { timeout: 10000 },
  );
}

const browser = await launchBrowser();

try {
  const clientA = await openClient(browser, urlA);
  const clientB = await openClient(browser, urlB);
  const username = `sync_browser_${Date.now()}`;
  const password = 'test123456';
  const now = new Date(Date.now() - 5 * 60 * 1000);

  const register = assertOk(
    await api(clientA.page, '/auth/register', {
      method: 'POST',
      body: {
        username,
        email: `${username}@example.com`,
        password,
      },
    }),
    'register',
  );
  const tokenA = register.access_token;
  await putToken(clientA.page, tokenA);

  const login = assertOk(
    await api(clientB.page, '/auth/login', {
      method: 'POST',
      body: { username, password },
    }),
    'login',
  );
  const tokenB = login.access_token;
  await putToken(clientB.page, tokenB);
  await connectSyncSocket(clientB.page, tokenB);

  const firstPush = assertOk(
    await api(clientA.page, '/sync/push', {
      method: 'POST',
      token: tokenA,
      body: {
        changes: [
          {
            entity_type: 'weight',
            entity_id: 'browser-weight-1',
            action: 'update',
            data: {
              id: 'browser-weight-1',
              pet_id: 'pet-browser',
              weight: 43,
              unit: 'g',
            },
            device_id: 'browser-a',
            updated_at: now.toISOString(),
          },
        ],
      },
    }),
    'device A push',
  );
  if (firstPush.results?.[0]?.status !== 'accepted') {
    throw new Error(`Expected first push accepted, got ${JSON.stringify(firstPush)}`);
  }

  await clientB.page.waitForFunction(
    () =>
      window.__haypetSyncEvents?.some(
        (event) =>
          event.type === 'sync_change' &&
          event.entity_type === 'weight' &&
          event.device_id === 'browser-a',
      ),
    null,
    { timeout: 10000 },
  );

  const pullB = assertOk(
    await api(clientB.page, '/sync/pull?cursor=0', { token: tokenB }),
    'device B pull',
  );
  const firstChange = pullB.changes?.find(
    (change) => change.entity_id === 'browser-weight-1',
  );
  if (!firstChange || firstChange.data?.weight !== 43) {
    throw new Error(`Device B did not pull A change: ${JSON.stringify(pullB)}`);
  }

  const secondTime = new Date(now.getTime() + 60 * 1000);
  const secondPush = assertOk(
    await api(clientB.page, '/sync/push', {
      method: 'POST',
      token: tokenB,
      body: {
        changes: [
          {
            entity_type: 'weight',
            entity_id: 'browser-weight-1',
            action: 'update',
            data: {
              id: 'browser-weight-1',
              pet_id: 'pet-browser',
              weight: 44,
              unit: 'g',
            },
            device_id: 'browser-b',
            updated_at: secondTime.toISOString(),
          },
        ],
      },
    }),
    'device B push',
  );
  if (secondPush.results?.[0]?.status !== 'accepted') {
    throw new Error(`Expected second push accepted, got ${JSON.stringify(secondPush)}`);
  }

  const pullA = assertOk(
    await api(clientA.page, `/sync/pull?cursor=${pullB.cursor}`, { token: tokenA }),
    'device A pull',
  );
  const secondChange = pullA.changes?.find(
    (change) => change.entity_id === 'browser-weight-1',
  );
  if (!secondChange || secondChange.data?.weight !== 44) {
    throw new Error(`Device A did not pull B change: ${JSON.stringify(pullA)}`);
  }

  const stalePush = assertOk(
    await api(clientA.page, '/sync/push', {
      method: 'POST',
      token: tokenA,
      body: {
        changes: [
          {
            entity_type: 'weight',
            entity_id: 'browser-weight-1',
            action: 'update',
            data: { weight: 42 },
            device_id: 'browser-a',
            updated_at: new Date(now.getTime() - 60 * 1000).toISOString(),
          },
        ],
      },
    }),
    'stale device A push',
  );
  if (stalePush.results?.[0]?.status !== 'rejected') {
    throw new Error(`Expected stale push rejected, got ${JSON.stringify(stalePush)}`);
  }

  await api(clientA.page, '/sync/push', {
    method: 'POST',
    token: tokenA,
    body: {
      changes: [
        {
          entity_type: 'settings',
          entity_id: 'appearance',
          action: 'update',
          data: { settings: { theme: 'dark', showSystemLogs: true } },
          device_id: 'browser-a',
          updated_at: new Date(secondTime.getTime() + 1000).toISOString(),
        },
        {
          entity_type: 'photo',
          entity_id: 'browser-photo-1',
          action: 'update',
          data: {
            id: 'browser-photo-1',
            pet_id: 'pet-browser',
            name: '浏览器照片',
            url: 'https://example.com/browser-photo.jpg',
            type: 'image',
            tags: ['体重记录'],
          },
          device_id: 'browser-a',
          updated_at: new Date(secondTime.getTime() + 2000).toISOString(),
        },
      ],
    },
  });

  const payloadPull = assertOk(
    await api(clientB.page, `/sync/pull?cursor=${pullA.cursor}`, { token: tokenB }),
    'payload pull',
  );
  const types = payloadPull.changes.map((change) => change.entity_type);
  if (!types.includes('settings') || !types.includes('photo')) {
    throw new Error(`Payload pull missing settings/photo: ${JSON.stringify(payloadPull)}`);
  }

  console.log(
    JSON.stringify(
      {
        ok: true,
        username,
        firstCursor: pullB.cursor,
        secondCursor: pullA.cursor,
        websocketEvents: await clientB.page.evaluate(
          () => window.__haypetSyncEvents?.length ?? 0,
        ),
        payloadTypes: types,
      },
      null,
      2,
    ),
  );

  await clientA.context.close();
  await clientB.context.close();
} finally {
  await browser.close();
}
