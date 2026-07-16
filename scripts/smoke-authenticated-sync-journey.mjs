import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const apiBase = process.env.HAYPET_API_BASE || 'http://127.0.0.1:18080/api/v1';
const wsBase = process.env.HAYPET_WS_BASE || 'ws://127.0.0.1:18080/ws';
const adminEmail = process.env.HAYPET_ADMIN_EMAIL || 'sync-admin@example.com';
const adminPassword = process.env.HAYPET_ADMIN_PASSWORD || 'test123456';
const vueUrl = process.env.HAYPET_VUE_URL || '';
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

async function uploadAudio(page, petId, token) {
  return page.evaluate(
    async ({ apiBase, petId, token }) => {
      const bytes = new TextEncoder().encode('haypet-real-audio-smoke');
      const form = new FormData();
      form.append('file', new File([bytes], 'lesson-smoke.mp3', { type: 'audio/mpeg' }));
      const response = await fetch(`${apiBase}/pets/${petId}/media/upload`, {
        method: 'POST',
        headers: { authorization: `Bearer ${token}` },
        body: form,
      });
      return { ok: response.ok, status: response.status, data: await response.json() };
    },
    { apiBase, petId, token },
  );
}

async function streamAi(page, petId, token) {
  return page.evaluate(
    async ({ apiBase, petId, token }) => {
      const response = await fetch(`${apiBase}/ai-chat/chat/stream`, {
        method: 'POST',
        headers: {
          'content-type': 'application/json',
          authorization: `Bearer ${token}`,
        },
        body: JSON.stringify({
          pet_id: petId,
          messages: [{ role: 'user', content: '请根据真实记录分析体重' }],
        }),
      });
      const text = await response.text();
      const events = text
        .split('\n\n')
        .filter(Boolean)
        .map((block) => {
          const name = block.match(/^event:\s*(.+)$/m)?.[1];
          const raw = block.match(/^data:\s*(.+)$/m)?.[1];
          return { name, data: raw ? JSON.parse(raw) : null };
        });
      return { ok: response.ok, status: response.status, events };
    },
    { apiBase, petId, token },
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
    localStorage.setItem('flutter.access_token', JSON.stringify(token));
  }, token);
}

async function enableFlutterSemantics(page) {
  const placeholder = page.locator('flt-semantics-placeholder');
  if (await placeholder.count()) {
    await placeholder.focus();
    await page.keyboard.press('Enter');
  }
  await page.waitForTimeout(300);
}

async function assertFlutterAccountUi(page, token) {
  await putToken(page, token);
  await page.reload({ waitUntil: 'networkidle', timeout: 30000 });
  await page.waitForSelector('flutter-view', { timeout: 30000 });
  await enableFlutterSemantics(page);

  const settingsButton = page.locator('flt-semantics[role="button"]', {
    hasText: /^设置$/,
  }).last();
  if (!(await settingsButton.count())) {
    const labels = await page.locator('flt-semantics').evaluateAll((elements) =>
      elements.map((element) => ({
        tag: element.tagName.toLowerCase(),
        label: element.getAttribute('aria-label') || element.textContent?.trim(),
      })),
    );
    const flutterMarkup = await page.locator('flutter-view').evaluate(
      (element) => element.innerHTML.slice(0, 2000),
    );
    throw new Error(
      `Flutter semantics did not expose settings: ${JSON.stringify(labels)} ${flutterMarkup}`,
    );
  }
  await settingsButton.waitFor({ state: 'visible', timeout: 10000 });
  await settingsButton.click();

  const cloudServiceEntry = page.locator('flt-semantics[role="button"]', {
    hasText: /^云服务\n/,
  }).first();
  await cloudServiceEntry.waitFor({ state: 'visible', timeout: 10000 });
  await cloudServiceEntry.click();

  const cloudTab = page.locator('flt-semantics[role="button"]', {
    hasText: /^云同步$/,
  });
  await cloudTab.waitFor({ state: 'visible', timeout: 10000 });
  await cloudTab.click();
  try {
    await page.locator('flt-semantics', { hasText: /账号已连接/ }).first().waitFor({
      state: 'visible',
      timeout: 10000,
    });
    await page.locator('flt-semantics', { hasText: /手动同步/ }).first().waitFor({
      state: 'visible',
      timeout: 10000,
    });
  } catch (error) {
    const texts = await page.locator('flt-semantics').allTextContents();
    throw new Error(`Cloud sync panel missing manual sync: ${JSON.stringify(texts)}`, {
      cause: error,
    });
  }

  await page.goBack();
  const syncEntry = page.locator('flt-semantics[role="button"]', {
    hasText: /^同步\n/,
  }).first();
  await syncEntry.waitFor({ state: 'visible', timeout: 10000 });
  await syncEntry.click();
  await page.locator('flt-semantics', { hasText: /本地待同步/ }).first().waitFor({
    state: 'visible',
    timeout: 10000,
  });
}

async function assertFlutterPetRefresh(page, token, petName) {
  await putToken(page, token);
  await page.reload({ waitUntil: 'networkidle', timeout: 30000 });
  await page.waitForSelector('flutter-view', { timeout: 30000 });
  await enableFlutterSemantics(page);
  await page.locator('flt-semantics', { hasText: new RegExp(petName) }).first().waitFor({
    state: 'visible',
    timeout: 15000,
  });
}

async function openVueClient(browser, username, email, password) {
  if (!vueUrl) return null;
  const context = await browser.newContext({ viewport: { width: 1280, height: 900 } });
  const page = await context.newPage();
  await page.goto(`${vueUrl}/login`, { waitUntil: 'networkidle', timeout: 30000 });
  await page.locator('input[type="email"]').fill(email);
  await page.locator('#form_item_password').fill(password);
  await page.locator('button[type="submit"]').click();
  await page.waitForURL(/\/(home)?$/, { timeout: 15000 });

  await page.locator('.d-settings-btn').click();
  await page.waitForURL(/\/settings$/, { timeout: 10000 });
  await page.getByText('设备管理', { exact: true }).click();
  await page.waitForURL(/\/settings\/devices$/, { timeout: 10000 });
  await page.getByText('设备管理', { exact: true }).first().waitFor({
    state: 'visible',
    timeout: 10000,
  });
  return { context, page, username };
}

async function assertVuePetRefresh(client, petName) {
  if (!client) return;
  await client.page.goto(`${vueUrl}/home`, { waitUntil: 'networkidle', timeout: 30000 });
  await client.page.getByText(petName, { exact: true }).first().waitFor({
    state: 'visible',
    timeout: 15000,
  });
}

async function assertVueReports(client, petName) {
  if (!client) return false;
  const errors = [];
  client.page.on('pageerror', (error) => errors.push(error.message));
  const reports = [
    ['/reports/weight?scope=year&year=2026', ['43', '品种基准']],
    ['/reports/expense?scope=year&year=2026', ['98', '财务报告']],
    ['/reports/event?scope=year&year=2026', ['网课真实验收', '事件']],
    ['/annual-report?year=2026', [petName, '2026']],
  ];
  for (const [path, expected] of reports) {
    await client.page.goto(`${vueUrl}${path}`, { waitUntil: 'networkidle', timeout: 30000 });
    for (const text of expected) {
      try {
        await client.page.getByText(text, { exact: false }).first().waitFor({
          state: 'visible',
          timeout: 15000,
        });
      } catch (error) {
        const snapshot = await client.page.evaluate(() => ({
          text: document.body.innerText.slice(0, 3000),
          activePetId: localStorage.getItem('activePetId'),
          token: Boolean(localStorage.getItem('access_token')),
        }));
        throw new Error(`Report ${path} missing ${text}: ${JSON.stringify(snapshot)}`, {
          cause: error,
        });
      }
    }
    const layout = await client.page.evaluate(() => ({
      width: document.documentElement.scrollWidth,
      viewport: document.documentElement.clientWidth,
      height: document.body.scrollHeight,
    }));
    if (layout.width > layout.viewport + 2 || layout.height < 300) {
      throw new Error(`Report layout invalid at ${path}: ${JSON.stringify(layout)}`);
    }
    if (path.includes('/reports/weight') && (await client.page.locator('body').innerText()).includes('品种基准\n未配置')) {
      throw new Error('Weight report did not apply the effective pet-config baseline');
    }
  }
  if (errors.some((message) => /overflow|uncaught|failed/i.test(message))) {
    throw new Error(`Report page errors: ${JSON.stringify(errors)}`);
  }
  return true;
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
  const vueClient = await openVueClient(
    browser,
    username,
    `${username}@example.com`,
    password,
  );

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

  await assertFlutterAccountUi(clientA.page, tokenA);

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
  const websocketEventCount = await clientB.page.evaluate(
    () => window.__haypetSyncEvents?.length ?? 0,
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

  const pet = assertOk(
    await api(clientA.page, '/pets', {
      method: 'POST',
      token: tokenA,
      body: {
        name: '同步鸟',
        type: 'parrot',
        species: 'budgerigar',
        birth_date: '2024-04-12',
        avatar_url: '/defaults/bird-avatar-green.svg',
      },
    }),
    'create real-account pet',
  );
  for (const [weight, date] of [[42, '2026-05-13'], [42.5, '2026-06-13'], [43, '2026-07-13']]) {
    assertOk(
      await api(clientA.page, `/pets/${pet.id}/weights`, {
        method: 'POST', token: tokenA, body: { weight, unit: 'g', date },
      }),
      'create report weight',
    );
  }
  for (const [amount, category, date] of [[98, 'food', '2026-06-13'], [128, 'medical', '2026-07-13']]) {
    assertOk(
      await api(clientA.page, `/pets/${pet.id}/expenses`, {
        method: 'POST', token: tokenA, body: { amount, category, date },
      }),
      'create report expense',
    );
  }
  assertOk(
    await api(clientA.page, `/pets/${pet.id}/events`, {
      method: 'POST', token: tokenA,
      body: { record_type: 'checkin', description: '网课真实验收', date: '2026-07-13T08:00:00Z' },
    }),
    'create report event',
  );
  const aiStream = await streamAi(clientA.page, pet.id, tokenA);
  if (!aiStream.ok) throw new Error(`AI stream failed: ${JSON.stringify(aiStream)}`);
  const aiDone = aiStream.events.find((event) => event.name === 'done')?.data;
  const aiMeta = aiStream.events.find((event) => event.name === 'meta')?.data;
  if (!aiDone?.content?.includes(pet.name) || !aiDone.content.includes('43g')) {
    throw new Error(`AI stream missed real pet context: ${JSON.stringify(aiStream)}`);
  }
  if (aiMeta?.tool_calls?.[0]?.result?.counts?.weights !== 3) {
    throw new Error(`AI tool details missed real records: ${JSON.stringify(aiMeta)}`);
  }
  await assertFlutterPetRefresh(clientB.page, tokenB, pet.name);
  await assertVuePetRefresh(vueClient, pet.name);
  const uploaded = assertOk(
    await uploadAudio(clientA.page, pet.id, tokenA),
    'upload lesson audio',
  );
  const media = assertOk(
    await api(clientA.page, `/pets/${pet.id}/photos`, {
      method: 'POST',
      token: tokenA,
      body: {
        name: uploaded.name,
        url: uploaded.url,
        type: 'audio',
        source: 'course',
        category: 'course_audio',
        mime_type: uploaded.mime_type,
        size_bytes: uploaded.size_bytes,
        storage_key: uploaded.storage_key,
        metadata: { origin: 'online_lessons' },
      },
    }),
    'create lesson media',
  );
  assertOk(
    await api(clientA.page, `/pets/${pet.id}/events`, {
      method: 'POST',
      token: tokenA,
      body: {
        record_type: 'online_lesson',
        description: '播放《lesson-smoke.mp3》1 分钟',
        date: new Date().toISOString(),
        metadata: {
          audio_id: media.id,
          audio_name: media.name,
          played_seconds: 60,
          loop_count: 1,
          completed: true,
          stopped_reason: 'completed',
        },
      },
    }),
    'create lesson event',
  );

  const eventsOnB = assertOk(
    await api(clientB.page, `/pets/${pet.id}/events`, { token: tokenB }),
    'client B reads lesson events',
  );
  if (!eventsOnB.some((event) => event.record_type === 'online_lesson')) {
    throw new Error(`Client B missing online lesson event: ${JSON.stringify(eventsOnB)}`);
  }
  const petStorage = assertOk(
    await api(clientB.page, `/storage/pets/${pet.id}`, { token: tokenB }),
    'pet storage stats',
  );
  if (petStorage.media_bytes !== uploaded.size_bytes || petStorage.record_count < 1) {
    throw new Error(`Pet storage mismatch: ${JSON.stringify(petStorage)}`);
  }
  const accountStorage = assertOk(
    await api(clientB.page, '/storage/me', { token: tokenB }),
    'account storage stats',
  );
  if (accountStorage.pet_count !== 1 || accountStorage.total_bytes < uploaded.size_bytes) {
    throw new Error(`Account storage mismatch: ${JSON.stringify(accountStorage)}`);
  }
  const adminLogin = assertOk(
    await api(clientA.page, '/auth/login', {
      method: 'POST',
      body: { username: adminEmail, password: adminPassword },
    }),
    'bootstrap admin login',
  );
  const adminStorage = assertOk(
    await api(clientA.page, '/admin/storage/accounts?page_size=100', {
      token: adminLogin.access_token,
    }),
    'admin storage stats',
  );
  const adminRow = adminStorage.items.find((item) => item.user_id === register.user.id);
  if (!adminRow || adminRow.media_bytes !== uploaded.size_bytes) {
    throw new Error(`Admin storage missing account: ${JSON.stringify(adminStorage)}`);
  }
  const reportUiVerified = await assertVueReports(vueClient, pet.name);

  console.log(
    JSON.stringify(
      {
        ok: true,
        username,
        firstCursor: pullB.cursor,
        secondCursor: pullA.cursor,
        websocketEvents: websocketEventCount,
        payloadTypes: types,
        onlineLessonEvents: eventsOnB.length,
        mediaBytes: petStorage.media_bytes,
        accountBytes: accountStorage.total_bytes,
        vueUiVerified: Boolean(vueClient),
        reportUiVerified,
        aiStreamMode: aiMeta?.mode,
      },
      null,
      2,
    ),
  );

  await clientA.context.close();
  await clientB.context.close();
  await vueClient?.context.close();
} finally {
  await browser.close();
}
