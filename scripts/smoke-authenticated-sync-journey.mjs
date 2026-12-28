import { createRequire } from 'node:module';
import { join } from 'node:path';
import { mkdir, readFile, writeFile } from 'node:fs/promises';
import { themeSettings, assertRenderedTheme, openFlutterLesson } from './audit-web-pages.mjs';
import { sharedSettingsDefaults, flattenSettings, assertSettingsEqual,
  assertNonDefaultSettings, waitForSettingsValues } from './settings-journey-values.mjs';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const apiBase = process.env.HAYPET_API_BASE || 'http://127.0.0.1:18080/api/v1';
const wsBase = process.env.HAYPET_WS_BASE || 'ws://127.0.0.1:18080/ws';
const adminEmail = process.env.HAYPET_ADMIN_EMAIL || 'sync-admin@example.com';
const adminPassword = process.env.HAYPET_ADMIN_PASSWORD || 'test123456';
const vueUrl = process.env.HAYPET_VUE_URL || '';
const reportYear = new Date().getFullYear();
const samplePng = {
  name: 'form-cross-client.png', mimeType: 'image/png',
  buffer: Buffer.from('iVBORw0KGgoAAAANSUhEUgAAADIAAAAyCAYAAAAeP4ixAAAASElEQVR42u3PMQ0AMAgAsGFjL/4tYQU08JLWQSN/9TsgREREREREREREREREREREREREREREREREREREREREREREREREREQ2BgNuaUcSjuqqAAAAAElFTkSuQmCC', 'base64'),
};
const sampleVideo = {
  name: 'form-cross-client.webm', mimeType: 'video/webm',
  buffer: await readFile(new URL('./fixtures/playback.webm', import.meta.url)),
};
const [urlA, urlB] = (process.env.HAYPET_WEB_URLS ||
  'http://127.0.0.1:5190,http://127.0.0.1:5191')
  .split(',')
  .map((url) => url.trim())
  .filter(Boolean);

if (!urlA || !urlB) {
  throw new Error('HAYPET_WEB_URLS must contain two URLs');
}

async function launchBrowser() {
  if (process.env.PW_EXECUTABLE_PATH) {
    return chromium.launch({executablePath:process.env.PW_EXECUTABLE_PATH,headless:true});
  }
  try {
    return await chromium.launch({
      channel: process.env.PW_CHANNEL || 'chrome',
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
    // Flutter Web keeps runtime requests open; networkidle is not a stable
    // readiness signal for this client.
    waitUntil: 'domcontentloaded',
    timeout: 30000,
  });
  await page.waitForSelector('flutter-view', { state: 'attached', timeout: 120000 });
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
      // A real one-second PCM WAV exercises decoding, not just upload metadata.
      const bytes = new Uint8Array(44 + 16000);
      const view = new DataView(bytes.buffer);
      const ascii = (offset, value) => {
        for (let i = 0; i < value.length; i++) bytes[offset + i] = value.charCodeAt(i);
      };
      ascii(0, 'RIFF'); view.setUint32(4, bytes.length - 8, true);
      ascii(8, 'WAVE'); ascii(12, 'fmt '); view.setUint32(16, 16, true);
      view.setUint16(20, 1, true); view.setUint16(22, 1, true);
      view.setUint32(24, 8000, true); view.setUint32(28, 16000, true);
      view.setUint16(32, 2, true); view.setUint16(34, 16, true);
      ascii(36, 'data'); view.setUint32(40, 16000, true);
      const form = new FormData();
      form.append('file', new File([bytes], 'lesson-smoke.wav', { type: 'audio/wav' }));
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

// SharedPreferences Web JSON-encodes its string value; the app's new
// credential is itself a JSON document bound to the authenticating backend.
// Never read the retired key or seed a synthetic session into the browser.
async function persistedFlutterToken(page) {
  return page.evaluate(backend => {
    const raw = localStorage.getItem('flutter.session.credentials.v2');
    if (raw === null) return null;
    try {
      const record = JSON.parse(JSON.parse(raw));
      return record.backend === backend && typeof record.token === 'string'
        && record.token.length > 0 ? record.token : null;
    } catch {
      throw new Error('Invalid backend-bound Flutter session preference');
    }
  }, apiBase.replace(/\/+$/, ''));
}

async function enableFlutterSemantics(page) {
  await page.bringToFront();
  await page.waitForSelector('flt-semantics-placeholder, flt-semantics', {
    state: 'attached', timeout: 120000,
  });
  const placeholder = page.locator('flt-semantics-placeholder');
  if (await placeholder.count()) {
    await placeholder.focus();
    await page.keyboard.press('Enter');
    if (!await page.locator('flt-semantics[role="button"]').count()
        && await placeholder.count()) {
      await placeholder.click({ force: true });
    }
  }
  await page.locator('flt-semantics[role="button"]').first().waitFor({
    state: 'visible', timeout: 15000,
  });
}

async function waitForActionResponse(page, predicate, action) {
  // Attach rejection handlers before clicking so failures reach the artifact writer.
  const [response] = await Promise.all([
    page.waitForResponse(predicate),
    action(),
  ]);
  return response;
}

async function fillFlutterField(page, locator, value) {
  // Focus the Flutter editor first; filling its semantics mirror can leave
  // TextEditingController unchanged. Wait for each real keyboard edit to land.
  await locator.click();
  await page.waitForFunction(() => {
    const editor = document.activeElement;
    return editor?.matches('input, textarea') && !editor.readOnly && !editor.disabled;
  });
  await page.evaluate(() => new Promise(resolve =>
    requestAnimationFrame(() => requestAnimationFrame(resolve))));
  await page.keyboard.press('ControlOrMeta+A');
  await page.waitForFunction(() => {
    const editor = document.activeElement;
    return editor?.matches('input, textarea') && editor.selectionStart === 0
      && editor.selectionEnd === editor.value.length;
  });
  await page.keyboard.press('Backspace');
  await page.waitForFunction(() => {
    const editor = document.activeElement;
    return editor?.matches('input, textarea') && editor.value === '';
  });
  await page.keyboard.insertText(value);
  await page.waitForFunction(expected => {
    const editor = document.activeElement;
    return editor?.matches('input, textarea') && editor.value === expected;
  }, value);
  await page.keyboard.press('Tab');
}

async function assertFlutterLatestWeight(page, value) {
  // The shared Miuix StatCard renders its label before the value.
  // Keep the numeric value and unit on the exact weight action, not a broad page match.
  const escaped = String(value).replace('.', '\\.');
  await page.locator('flt-semantics[role="button"]', {
    hasText: new RegExp('^最新体重\\s*' + escaped + '\\s*g(?:\\s|$)'),
  }).waitFor({ state: 'visible', timeout: 15000 });
}

async function assertFlutterAccountUi(page, token) {
  await page.reload({ waitUntil: 'domcontentloaded', timeout: 30000 });
  await page.waitForSelector('flutter-view', { state: 'attached', timeout: 120000 });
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

  await activateFlutterCloudPanel(page);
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

async function activateFlutterCloudPanel(page) {
  const syncPanel = page.getByRole('group', { name: /^同步与备份\s/ });
  await syncPanel.waitFor();
  await syncPanel.getByRole('button', { name: '云端协同', exact: true }).click();
  const activate = syncPanel.getByRole('button', {name:'启用云端协同',exact:true});
  if (await activate.isVisible()) {
    await activate.click();
    await activate.waitFor({state:'hidden'});
  }
  await syncPanel.getByRole('switch').waitFor();
  return syncPanel;
}

async function openFlutterCloudUi(page) {
  await enableFlutterSemantics(page);
  await page.getByRole('button', { name: '设置', exact: true }).last().click();
  await page.locator('flt-semantics[role="button"]', { hasText: /^云服务\n/ }).first().click();
  return activateFlutterCloudPanel(page);
}

async function loginFlutterUi(page, username, password, expectedUserId) {
  await openFlutterCloudUi(page);
  await page.locator('flt-semantics[role="button"]', { hasText: /^登录或注册/ }).first().click();
  return submitFlutterCredentials(page, username, password, expectedUserId);
}

async function submitFlutterCredentials(page, username, password, expectedUserId) {
  await fillFlutterField(page, page.getByLabel('用户名或邮箱', { exact: true }), username);
  await fillFlutterField(page, page.getByLabel('密码', { exact: true }), password);
  const response = await waitForActionResponse(page, response =>
    response.request().method() === 'POST' && response.url().endsWith('/auth/login'),
  () => page.getByRole('button', { name: '登录', exact: true }).last().click());
  const session = await response.json();
  if (!response.ok() || session.user?.id !== expectedUserId) {
    throw new Error('Flutter login form did not authenticate the expected account');
  }
  await page.locator('flt-semantics[role="button"]', { hasText: /^账号已连接/ }).first().waitFor();
  const persistedToken = await persistedFlutterToken(page);
  if (!persistedToken || persistedToken !== session.access_token) throw new Error('Flutter login did not persist the actual backend-bound session');
  const user = assertOk(await api(page, '/auth/me', { token: persistedToken }), 'Flutter persisted account');
  if (user.id !== expectedUserId) throw new Error('Flutter persisted a different account');
  return persistedToken;
}

// Settings groups sit in a lazy Flutter ListView. A Playwright locator cannot
// auto-scroll to semantics that Flutter has not built yet. Scroll the actual
// list, not the offscreen semantics DOM, and require the exact real entry.
async function findFlutterBuildSettingsEntry(page, title) {
  await page.getByRole('button',{name:'设置',exact:true}).last().click();
  await page.locator('flt-semantics',{hasText:/同步、数据、偏好和账号管理/}).last()
    .waitFor({state:'visible',timeout:15000});
  const entry=page.locator('flt-semantics[role="button"]',{
    hasText:new RegExp(`^${escapeExactRegex(title)}(?:\\s|$)`),
  }).last();
  const viewport=page.viewportSize();
  if(!viewport)throw Error('Settings viewport missing');
  for(let step=0;step<=10;step++){
    const bounds=await entry.count()?await entry.boundingBox():null;
    if(bounds && bounds.width>0 && bounds.height>0
      && bounds.y+bounds.height/2>85 && bounds.y+bounds.height/2<viewport.height-12) return entry;
    if(step===10)break;
    await page.mouse.move(viewport.width/2,viewport.height*0.65);
    await page.mouse.wheel(0,Math.floor(viewport.height*0.55));
    await page.waitForTimeout(400);
  }
  throw Error(`Flutter Settings entry not visible after bounded list scroll: ${title}`);
}

async function assertFlutterBuildIdentity(page, baseUrl, token, seededDevice, outputDir) {
  await mkdir(outputDir,{recursive:true});
  const manifestResponse=await page.request.get(new URL('version.json',baseUrl.endsWith('/')?baseUrl:baseUrl+'/').href);
  if(!manifestResponse.ok())throw Error('Flutter build has no version.json');
  const manifest=await manifestResponse.json();
  const version=String(manifest.version||'')+'+'+String(manifest.build_number||'');
  if(!/^\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?\+\d+$/.test(version))throw Error('Invalid actual Flutter Web build identity');
  const otaRequests=[];const observe=request=>{try{if(new URL(request.url()).hostname.includes('shorebird'))otaRequests.push(true)}catch{}};
  const runtimeErrors=[];const onPageError=error=>runtimeErrors.push(error.name);
  page.on('request',observe);
  page.on('pageerror',onPageError);
  try{
    await page.reload({waitUntil:'domcontentloaded',timeout:30000});
    await page.waitForSelector('flutter-view',{state:'attached',timeout:120000});
    await enableFlutterSemantics(page);
    await (await findFlutterBuildSettingsEntry(page,'关于 HeyPet')).click();
    await page.locator('flt-semantics').filter({hasText:version}).last().waitFor({timeout:30000});
    await page.locator('flt-semantics').filter({hasText:/当前构建不支持签名热补丁/}).last().waitFor({timeout:15000});
    await page.screenshot({path:join(outputDir,'flutter-web-build-identity.png')});
    // Device registration/heartbeat is lazy: opening About cannot update the
    // device. Exercise the real management screen rather than polling idle state.
    await page.reload({waitUntil:'domcontentloaded',timeout:30000});
    await page.waitForSelector('flutter-view',{state:'attached',timeout:120000});
    await enableFlutterSemantics(page);
    const deviceEntry=await findFlutterBuildSettingsEntry(page,'设备管理');
    const listing=await waitForActionResponse(page,response=>
      response.request().method()==='GET' && response.url().includes('/devices?view='),
      ()=>deviceEntry.click());
    if(!listing.ok())throw Error('Flutter device management did not load its real list');
    let matched=false;
    for(let i=0;i<40;i++){
      const result=assertOk(await api(page,'/devices?view=sessions',{token}),'device version readback');
      if(result.items.some(row=>row.id===seededDevice.id&&row.app_version===version)){matched=true;break;}
      await page.waitForTimeout(500);
    }
    if(!matched)throw Error('Existing Flutter Web device ID did not update to actual app version');
    await page.locator('flt-semantics').filter({hasText:version}).last().waitFor({timeout:15000});
    await page.screenshot({path:join(outputDir,'flutter-web-device-identity.png')});
    if(otaRequests.length)throw Error('Unsupported Flutter Web build attempted an OTA service');
    if(runtimeErrors.length)throw Error('Flutter build identity raised runtime errors: '+runtimeErrors.join(', '));
    await writeFile(join(outputDir,'flutter-web-build-identity.json'),JSON.stringify({version,existingDeviceUpdated:true,unsupportedPatchNoNetwork:true,runtimeErrors:runtimeErrors.length},null,2));
  }catch(error){
    // Preserve the actual failing route before the mandatory cleanup reload.
    try{
      await page.screenshot({path:join(outputDir,'flutter-web-build-identity-failure.png')});
      const labels=await page.locator('flt-semantics').evaluateAll(elements=>elements.map(element=>({
        role:element.getAttribute('role'),label:element.getAttribute('aria-label'),text:element.textContent?.trim(),
      })));
      await writeFile(join(outputDir,'flutter-web-build-identity-failure.json'),JSON.stringify({message:error.message,labels},null,2));
    }catch{ /* retain the original assertion failure */ }
    throw error;
  }finally{
    page.off('request',observe);
    page.off('pageerror',onPageError);
    await page.reload({waitUntil:'domcontentloaded',timeout:30000});
    await page.waitForSelector('flutter-view',{state:'attached',timeout:120000});
    await enableFlutterSemantics(page);
  }
}

// Canvas semantics can overlap a real visible control. Use actual keyboard
// activation or pointer coordinates, and require the visible preview to close.
async function closeFlutterPreview(page) {
  const close = page.getByRole('button', { name: '关闭预览', exact: true });
  await close.waitFor({state:'visible'});
  await close.focus();
  await page.keyboard.press('Enter');
  try {
    await close.waitFor({state:'hidden',timeout:1000});
  } catch {
    const bounds=await close.boundingBox();
    if (!bounds) throw new Error('Close control bounds missing');
    await page.mouse.click(bounds.x+bounds.width/2,bounds.y+bounds.height/2);
  }
  await close.waitFor({state:'hidden'});
}

async function assertRecordForms(vueClient, flutterPage, token, pet, outputDir) {
  if (!vueClient) throw new Error('Form cross-client acceptance requires Vue');
  await mkdir(outputDir, { recursive: true });
  const page = vueClient.page;
  await page.goto(`${vueUrl}/home`, { waitUntil: 'networkidle' });
  await page.locator('.d-add-btn').click();
  await page.locator('.tx-dialog .ant-input-number-input').fill('44.5');
  await page.locator('.tx-dialog textarea').fill('Web 表单同步验收');
  const webUpload = await waitForActionResponse(page, response =>
    response.request().method() === 'POST' && response.url().endsWith(`/pets/${pet.id}/media/upload`),
  () => page.locator('.tx-dialog input[type="file"]').setInputFiles(samplePng));
  const webAttachment = await webUpload.json();
  if (!webUpload.ok() || !webAttachment.url?.startsWith('/uploads/')) {
    throw new Error('Web file input did not upload durable attachment bytes');
  }
  const webResponse = await waitForActionResponse(page, response =>
    response.request().method() === 'POST' && response.url().endsWith(`/pets/${pet.id}/weights`),
  () => page.locator('.tx-btn.save').click());
  const webRecord = await webResponse.json();
  if (!webResponse.ok() || webRecord.weight !== 44.5 || !webRecord.images?.includes(webAttachment.url)) {
    throw new Error('Web weight form saved incorrect value or attachment');
  }
  await assertFlutterPetRefresh(flutterPage, token, pet.name);
  await assertFlutterLatestWeight(flutterPage, 44.5);
  await flutterPage.screenshot({ path: join(outputDir, 'web-created-flutter-observed.png') });

  await flutterPage.getByRole('button', { name: '新建记录', exact: true }).click();
  for (const label of ['4', '5', '.', '6']) {
    await flutterPage.getByText(label, { exact: true }).last().click();
  }
  await flutterPage.getByText('添加照片或视频', { exact: true }).click();
  const [chooser] = await Promise.all([
    flutterPage.waitForEvent('filechooser'),
    flutterAlbumSource(flutterPage).click(),
  ]);
  // Real PNG bytes go through the Flutter picker and shared upload repository.
  const attachmentResponse = await waitForActionResponse(flutterPage, response =>
    response.request().method() === 'POST' && response.url().endsWith(`/pets/${pet.id}/media/upload`),
  () => chooser.setFiles(samplePng));
  const attachment = await attachmentResponse.json();
  if (!attachmentResponse.ok() || !attachment.url?.includes('/uploads/') || attachment.size_bytes <= 0) {
    throw new Error('Flutter attachment picker did not upload real bytes to durable media');
  }
  await flutterPage.getByText('还可 2', { exact: true }).click();
  const [videoChooser] = await Promise.all([
    flutterPage.waitForEvent('filechooser'),
    flutterVideoSource(flutterPage).click(),
  ]);
  const videoResponse = await waitForActionResponse(flutterPage, response =>
    response.request().method() === 'POST' && response.url().endsWith(`/pets/${pet.id}/media/upload`),
  () => videoChooser.setFiles(sampleVideo));
  const videoAttachment = await videoResponse.json();
  if (!videoResponse.ok() || videoAttachment.size_bytes !== sampleVideo.buffer.length
      || !videoAttachment.url?.startsWith('/uploads/')) {
    throw new Error('Flutter video picker did not persist actual fixture bytes');
  }
  await flutterPage.getByLabel('视频', { exact: true }).click();
  const videoPreview = await assertFlutterVideoPlayback(flutterPage, outputDir, 'record-video');
  const recordVideoElement = await flutterPage.locator('video').last().elementHandle();
  await closeFlutterPreview(flutterPage);
  await flutterPage.screenshot({path:join(outputDir,'record-preview-closed.png')});
  await flutterPage.waitForFunction(video => !video.isConnected && video.paused, recordVideoElement);
  const flutterResponse = await waitForActionResponse(flutterPage, response =>
    response.request().method() === 'POST' && response.url().endsWith(`/pets/${pet.id}/weights`),
  () => flutterPage.getByText('完成', { exact: true }).last().click());
  const flutterRecord = await flutterResponse.json();
  if (!flutterResponse.ok() || flutterRecord.weight !== 45.6 || flutterRecord.unit !== 'g'
      || !flutterRecord.images?.includes(attachment.url)
      || !flutterRecord.images?.includes(videoAttachment.url)) {
    throw new Error('Flutter keypad form saved incorrect weight/unit');
  }
  await page.goto(`${vueUrl}/home`, { waitUntil: 'networkidle' });
  await page.locator('.stats-card').filter({ has: page.locator('.stats-label', { hasText: '体重' }) })
    .locator('.stats-value', { hasText: /45\.6\s*g/ }).waitFor();
  await page.screenshot({ path: join(outputDir, 'flutter-created-web-observed.png') });
  const records = assertOk(await api(flutterPage, `/pets/${pet.id}/weights`, { token }), 'form records persisted');
  for (const saved of [webRecord, flutterRecord]) {
    if (!records.some(record => record.id === saved.id && record.weight === saved.weight)) {
      throw new Error(`Form record ${saved.id} missing from backend after refresh`);
    }
  }
  await page.goto(`${vueUrl}/details`, { waitUntil: 'networkidle' });
  const flutterRow = page.locator('.record-row').filter({ hasText: /45\.6/ }).first();
  const uploadedImage = flutterRow.locator('img').first();
  await uploadedImage.waitFor();
  await page.waitForFunction(image => image.complete && image.naturalWidth > 0,
    await uploadedImage.elementHandle());
  await page.screenshot({ path: join(outputDir, 'flutter-attachment-web-decoded.png') });

  await flutterRow.click();
  await page.locator('.image-item').filter({ has: page.locator('.video-preview') })
    .locator('.preview-btn').click();
  const vueVideo = page.locator('.preview-overlay video');
  await vueVideo.waitFor();
  await page.waitForFunction(video => video.videoWidth === 160 && video.currentTime > 0.2,
    await vueVideo.elementHandle());
  const vueVideoEvidence = await vueVideo.evaluate(video => ({
    width: video.videoWidth, height: video.videoHeight, position: video.currentTime,
    source: new URL(video.currentSrc).pathname,
  }));
  await page.screenshot({ path: join(outputDir, 'flutter-video-web-decoded.png') });
  await page.locator('.preview-close').click();
  await page.waitForFunction(() => !document.querySelector('.preview-overlay video'));
  await page.locator('.tx-dialog .ant-input-number-input').fill('46.1');
  await page.locator('.tx-dialog textarea').fill('Web 修改 Flutter 记录');
  const webEdited = await waitForActionResponse(page, response =>
    response.request().method() === 'PUT' && response.url().endsWith(`/weights/${flutterRecord.id}`),
  () => page.locator('.tx-btn.save').click());
  const edited = await webEdited.json();
  if (!webEdited.ok() || edited.weight !== 46.1 || !edited.images?.includes(attachment.url)
      || !edited.images?.includes(videoAttachment.url)) {
    throw new Error('Web edit lost Flutter weight or attachment');
  }
  await assertFlutterPetRefresh(flutterPage, token, pet.name);
  await assertFlutterLatestWeight(flutterPage, 46.1);
  await flutterPage.getByRole('button', { name: '明细', exact: true }).last().click();
  await flutterPage.locator('flt-semantics[role="button"]', { hasText: /Web 表单同步验收/ }).first().click();
  await fillFlutterField(flutterPage, flutterPage.getByRole('textbox').first(), 'Flutter 修改 Web 记录');
  for (const label of ['−', '1', '=']) {
    await flutterPage.getByText(label, { exact: true }).last().click();
  }
  const flutterEdited = await waitForActionResponse(flutterPage, response =>
    response.request().method() === 'PUT' && response.url().endsWith(`/weights/${webRecord.id}`),
  () => flutterPage.getByText('更新', { exact: true }).last().click());
  const updated = await flutterEdited.json();
  if (!flutterEdited.ok() || updated.weight !== 43.5 || updated.notes !== 'Flutter 修改 Web 记录') {
    throw new Error(`Flutter edit did not persist calculation and notes: ${JSON.stringify({
      status: flutterEdited.status(), weight: updated.weight, notes: updated.notes,
    })}`);
  }
  await page.reload({ waitUntil: 'networkidle' });
  const webRow = page.locator('.record-row').filter({ hasText: 'Flutter 修改 Web 记录' }).first();
  await webRow.waitFor();
  await page.screenshot({ path: join(outputDir, 'bidirectional-form-edits.png') });
  await webRow.locator('.delete-btn').click();
  await page.locator('.ant-modal-confirm').getByRole('button', { name: /^取\s*消$/ }).click();
  await webRow.waitFor();
  await webRow.locator('.delete-btn').click();
  const deleted = await waitForActionResponse(page, response =>
    response.request().method() === 'DELETE' && response.url().endsWith(`/weights/${webRecord.id}`),
  () => page.locator('.ant-modal-confirm').getByRole('button', { name: /^删\s*除$/ }).click());
  if (!deleted.ok()) throw new Error('Web record delete failed');
  const albumTag = assertOk(await api(flutterPage, '/tags', {
    method: 'POST', token,
    body: { scope: 'photo', name: '相册同步验收', color: '#123456' },
  }), 'create real album tag');
  await assertFlutterPetRefresh(flutterPage, token, pet.name);
  const cloudPanel = await openFlutterCloudUi(flutterPage);
  await cloudPanel.getByRole('switch').click();
  await flutterPage.waitForFunction(() => localStorage.getItem('flutter.auto_sync') === 'true');
  const flutterPhotoEvents = [];
  const observePhotoNotifications = socket => {
    if (new URL(socket.url()).pathname !== '/ws') return;
    socket.on('framereceived', ({ payload }) => {
      try {
        const message = JSON.parse(String(payload));
        if (message.type === 'sync_change' && message.entity_type === 'photo') flutterPhotoEvents.push(message.entity_id);
      } catch { /* Non-JSON transport frames are not change evidence. */ }
    });
  };
  flutterPage.on('websocket', observePhotoNotifications);
  // Reload into the home page, without visiting settings, to prove saved auto-sync starts there.
  await Promise.all([
    flutterPage.waitForEvent('websocket', { predicate: socket => new URL(socket.url()).pathname === '/ws' }),
    assertFlutterPetRefresh(flutterPage, token, pet.name),
  ]);
  const finalRecords = assertOk(await api(flutterPage, `/pets/${pet.id}/weights`, { token }), 'edited/deleted form readback');
  if (finalRecords.some(record => record.id === webRecord.id)
      || !finalRecords.some(record => record.id === flutterRecord.id && record.weight === 46.1)) {
    throw new Error('Final record readback does not match bidirectional edits and deletion');
  }
  await flutterPage.getByRole('button', { name: '相册', exact: true }).last().click();
  // Keep Web open during Flutter mutations; navigation/reload cannot prove realtime.
  await page.goto(`${vueUrl}/photos`, { waitUntil: 'networkidle' });
  const webVideoCard = page.locator('.photo-card').filter({ has: page.locator('.video-overlay') }).first();
  await webVideoCard.waitFor();
  if (await page.locator('.photo-card', { hasText: 'lesson-smoke.mp3' }).count()) {
    throw new Error('Lesson audio leaked into Web album');
  }
  const recordVideoTile = flutterPage.getByRole('group', { name: /^视频\s+体重记录(?:附件)?\s+/ })
    .and(flutterPage.locator('[flt-tappable]'));
  // Reject ambiguous targets instead of clicking the first matching group.
  await recordVideoTile.click();
  const albumVideo = await assertFlutterVideoPlayback(flutterPage, outputDir, 'album-video');
  const catalog = assertOk(await api(flutterPage, `/pets/${pet.id}/photos`, { token }), 'album catalog');
  const recordMedia = catalog.filter(photo => photo.source === 'record');
  const keys = recordMedia.map(photo => `${photo.record_type}:${photo.record_id}:${photo.url}`);
  if (new Set(keys).size !== keys.length || recordMedia.some(photo => photo.record_id === webRecord.id)) {
    throw new Error('Album contains duplicate or deleted-record attachments');
  }
  if (!catalog.some(photo => photo.type === 'audio')) throw new Error('Album filtering removed lesson audio from catalog');
  const videoPhoto = recordMedia.find(photo => photo.url === videoAttachment.url);
  if (!videoPhoto) throw new Error('Record video has no canonical album identity');
  if (await flutterPage.getByRole('button', { name: '删除照片', exact: true }).count()) {
    throw new Error('Record attachment incorrectly exposes independent deletion');
  }
  // New mixed-media controls use generic names; retain the old signed candidate's photo-only labels for compatibility.
  const favoriteControl = flutterPage.getByRole('button', { name: /^(收藏|收藏照片)$/, exact: true });
  const favoriteBounds = await favoriteControl.boundingBox();
  if (!favoriteBounds) throw new Error('Album favorite control has no visible bounds');
  // Click the real Flutter canvas target rather than dispatching a semantic
  // proxy click; the response still must persist the exact canonical photo ID.
  const favorited = await waitForActionResponse(flutterPage, response =>
    response.request().method() === 'PUT' && response.url().endsWith(`/photos/${videoPhoto.id}`),
  () => flutterPage.mouse.click(favoriteBounds.x + favoriteBounds.width / 2,
    favoriteBounds.y + favoriteBounds.height / 2));
  if (!favorited.ok() || !(await favorited.json()).is_favorite) throw new Error('Flutter album favorite did not persist');
  await flutterPage.mouse.move(210, 100);
  await flutterPage.getByRole('button', { name: '取消收藏', exact: true }).waitFor();
  await webVideoCard.locator('.fav-btn.active').waitFor();
  const galleryVideo = flutterPage.locator('video').last();
  const videoBounds = await galleryVideo.boundingBox();
  if (!videoBounds) throw new Error('Album video surface has no visible bounds');
  const previousVideo = await galleryVideo.elementHandle();
  const counter = await flutterPage.getByText(/^\d+ \/ \d+$/).innerText();
  const [currentPage] = counter.split('/').map(value => Number(value.trim()));
  const start = currentPage > 1 ? 0.15 : 0.8;
  const end = currentPage > 1 ? 0.8 : 0.15;
  const albumPlay=flutterPage.getByRole('button',{name:'播放视频',exact:true});
  await albumPlay.focus();
  await flutterPage.keyboard.press('Enter');
  await flutterPage.waitForTimeout(400);
  if(await galleryVideo.evaluate(video=>video.paused)){
    const playBounds=await albumPlay.boundingBox();
    if(!playBounds)throw Error('Album play control has no visible bounds');
    await flutterPage.mouse.click(playBounds.x+playBounds.width/2,playBounds.y+playBounds.height/2);
  }
  await flutterPage.waitForFunction(video => !video.paused, previousVideo);
  const cdp = await flutterPage.context().newCDPSession(flutterPage);
  try {
    const y = videoBounds.y + videoBounds.height / 2;
    await cdp.send('Input.dispatchTouchEvent', { type: 'touchStart', touchPoints: [
      { x: videoBounds.x + videoBounds.width * start, y },
    ] });
    for (let step = 1; step <= 12; step++) {
      await cdp.send('Input.dispatchTouchEvent', { type: 'touchMove', touchPoints: [
        { x: videoBounds.x + videoBounds.width * (start + step * (end - start) / 12), y },
      ] });
    }
    await cdp.send('Input.dispatchTouchEvent', { type: 'touchEnd', touchPoints: [] });
  } finally {
    await cdp.detach();
  }
  await flutterPage.waitForFunction(video => !video.isConnected && video.paused, previousVideo);
  albumVideo.touchPageChangeDisposedPlayer = true;
  await closeFlutterPreview(flutterPage);
  // The video was already removed by the swipe; its absence cannot prove exit.
  await flutterPage.getByRole('button', { name: '关闭预览', exact: true }).waitFor({ state: 'hidden' });
  await flutterPage.waitForFunction(() => !document.querySelector('video'));

  await recordVideoTile.click();
  const reopenedVideo = flutterPage.locator('video');
  await reopenedVideo.waitFor({ state: 'attached' });
  await flutterPage.waitForFunction(({ video, source }) =>
    video.currentSrc && new URL(video.currentSrc).origin === new URL(source).origin &&
    new URL(video.currentSrc).pathname === new URL(source).pathname &&
    video.readyState >= 2 && video.paused,
  { video: await reopenedVideo.elementHandle(), source: new URL(videoPhoto.url, apiBase).href });
  await flutterPage.getByRole('button', { name: '取消收藏', exact: true }).waitFor();
  albumVideo.reopenedSameSourceAfterExit = true;
  await flutterPage.screenshot({ path: join(outputDir, 'album-video-reopened.png') });
  await webVideoCard.click();
  const unfavorited = await waitForActionResponse(page, response =>
    response.request().method() === 'PUT' && response.url().endsWith(`/photos/${videoPhoto.id}`),
  () => page.locator('.lb-action-btn.active').click());
  if (!unfavorited.ok() || (await unfavorited.json()).is_favorite) throw new Error('Web album unfavorite did not persist');
  await flutterPage.getByRole('button', { name: /^(收藏|收藏照片)$/, exact: true }).waitFor();
  await page.locator('.lb-tag-add').click();
  await page.locator('.lb-tag-input').fill(albumTag.name);
  const tagged = await waitForActionResponse(page, response =>
    response.request().method() === 'PUT' && response.url().endsWith(`/photos/${videoPhoto.id}`),
  () => page.locator('.lb-suggestion').filter({ hasText: albumTag.name }).click());
  const taggedPhoto = await tagged.json();
  if (!tagged.ok() || !taggedPhoto.tags?.includes(albumTag.id)) throw new Error('Web album did not save the private tag ID');
  const fixedTag = page.locator('.lb-tag').filter({ hasText: '体重记录' });
  if (await fixedTag.locator('.lb-tag-remove').count()) throw new Error('Fixed source tag is removable in Web album');
  await page.screenshot({ path: join(outputDir, 'album-web-persisted-tags.png') });
  await page.locator('.lb-actions .lb-action-btn').last().click();
  if (await flutterPage.getByText('lesson-smoke.mp3', { exact: true }).count()) {
    throw new Error('Lesson audio leaked into Flutter album');
  }
  await flutterPage.getByRole('checkbox', { name: albumTag.name, exact: true }).waitFor();
  await flutterPage.getByRole('button', { name: /^(收藏|收藏照片)$/, exact: true }).waitFor();
  await flutterPage.screenshot({ path: join(outputDir, 'album-flutter-persisted-tags.png') });
  await closeFlutterPreview(flutterPage);

  const manualPhoto = assertOk(await api(flutterPage, `/pets/${pet.id}/photos`, {
    method: 'POST', token, body: { name: '相册删除验收', url: attachment.url,
      type: 'image', source: 'manual', storage_key: attachment.storage_key, size_bytes: attachment.size_bytes },
  }), 'create manual deletion scenario');
  const manualWebCard = page.locator('.photo-card', { hasText: manualPhoto.name });
  await manualWebCard.waitFor();
  await manualWebCard.click();
  await page.locator('.lb-name', { hasText: manualPhoto.name }).waitFor();
  await flutterPage.getByRole('group', { name: manualPhoto.name, exact: true }).click();
  await flutterPage.getByRole('button', { name: '删除照片', exact: true }).click();
  await flutterPage.getByRole('button', { name: '取消', exact: true }).click();
  await flutterPage.getByRole('button', { name: '关闭预览', exact: true }).waitFor();
  const canceled = assertOk(await api(flutterPage, `/pets/${pet.id}/photos`, { token }), 'cancel deletion');
  if (!canceled.some(photo => photo.id === manualPhoto.id)) throw new Error('Cancel deleted manual photo');
  await flutterPage.getByRole('button', { name: '删除照片', exact: true }).click();
  const mediaDeleted = await waitForActionResponse(flutterPage, response =>
    response.request().method() === 'DELETE' && response.url().endsWith(`/photos/${manualPhoto.id}`),
  () => flutterPage.getByRole('button', { name: '删除', exact: true }).click());
  if (!mediaDeleted.ok()) throw new Error('Flutter manual photo deletion failed');
  await flutterPage.getByRole('button', { name: '关闭预览', exact: true }).waitFor({ state: 'hidden' });
  await manualWebCard.waitFor({ state: 'hidden' });
  await page.locator('.lb-overlay').waitFor({ state: 'hidden' });
  if (await page.locator('.photo-card', { hasText: manualPhoto.name }).count()) throw new Error('Deleted photo reappeared in Web album');
  if (!flutterPhotoEvents.includes(videoPhoto.id) || !flutterPhotoEvents.includes(manualPhoto.id)) {
    throw new Error('Flutter updated without the expected application photo notifications');
  }
  flutterPage.off('websocket', observePhotoNotifications);
  const finalCatalog = assertOk(await api(flutterPage, `/pets/${pet.id}/photos`, { token }), 'final album readback');
  if (finalCatalog.some(photo => photo.id === manualPhoto.id) || !finalCatalog.some(photo => photo.url === attachment.url)) {
    throw new Error('Album deletion removed a shared record attachment or failed to persist');
  }
  const pickerUploads = await assertCatalogPickerUploads(page, flutterPage, token, pet,
    finalCatalog.find(photo => photo.type === 'audio'), outputDir);
  return {
    webToFlutter: webRecord.id, flutterToWeb: flutterRecord.id,
    attachmentBytes: attachment.size_bytes,
    webAttachmentBytes: webAttachment.size_bytes,
    video: { bytes: videoAttachment.size_bytes, recordPreview: videoPreview,
      webPreview: vueVideoEvidence, albumPreview: albumVideo },
    album: { canonicalVideoId: videoPhoto.id, privateTagId: albumTag.id,
      distinctRecordAttachments: recordMedia.length, bidirectionalFavorite: true,
      webTagReadInFlutter: true, manualDeleteCancelAndReadback: true, audioCatalogPreserved: true,
      realtimeWithoutReload: true, autoSyncRestoredOnHome: true, remoteDeleteClosesPreview: true },
    pickerUploads,
    operations: 'UI login; both clients create/edit and upload attachment bytes; Flutter picker and Vue decode; Web delete/cancel; reload and API readback',
  };
}

// The new mixed source sheet exposes a stable Flutter Web semantics identifier.
// The old signed candidate has no identifier and uses the unambiguous legacy
// label; never match the underlying album tab/title.
function flutterAlbumSource(page) {
  return page.locator('flt-semantics[flt-semantics-identifier="media-source-album"]')
    .or(page.getByText('从相册选择照片', { exact: true }));
}
// Video and photo now use the same mixed album selector. Retain only the
// exact legacy video label as a compatibility fallback for old candidates.
function flutterVideoSource(page) {
  return page.locator('flt-semantics[flt-semantics-identifier="media-source-album"]')
    .or(page.getByText('选择视频', { exact: true }));
}

async function assertCatalogPickerUploads(webPage, flutterPage, token, pet, audioFixture, outputDir) {
  await flutterPage.getByRole('button', { name: /^(添加到相册|上传照片)$/, exact: true }).click();
  const [imageChooser] = await Promise.all([
    flutterPage.waitForEvent('filechooser'),
    flutterAlbumSource(flutterPage).click(),
  ]);
  const imageResponse = await waitForActionResponse(flutterPage, response =>
    response.request().method() === 'POST' && response.url().endsWith(`/pets/${pet.id}/photos`),
  () => imageChooser.setFiles({ ...samplePng, name: 'picker-album.png' }));
  const image = await imageResponse.json();
  if (!imageResponse.ok() || !image.id || image.source !== 'manual' || image.size_bytes <= 0) {
    throw new Error('Flutter album picker did not persist the uploaded image');
  }
  const card = webPage.locator('.photo-card', { hasText: image.name });
  await card.waitFor();
  await card.locator('img').first().evaluate(img => {
    if (!img.complete || img.naturalWidth <= 0) return img.decode();
  });
  await flutterPage.getByRole('group', { name: image.name, exact: true }).click();
  await flutterPage.getByRole('button', { name: '关闭预览', exact: true }).waitFor();
  await flutterPage.screenshot({ path: join(outputDir, 'album-picker-flutter.png') });
  await webPage.screenshot({ path: join(outputDir, 'album-picker-web.png') });
  await closeFlutterPreview(flutterPage);

  if (!audioFixture) throw new Error('Missing real WAV fixture for lesson picker');
  const bytes = await flutterPage.request.get(new URL(audioFixture.url, apiBase).href,
    { headers: { authorization: `Bearer ${token}` } });
  if (!bytes.ok()) throw new Error('Could not read the real WAV fixture');
  const audioBytes = await bytes.body();
  await openFlutterLesson(flutterPage);
  await webPage.goto(`${vueUrl}/online-lessons`, { waitUntil: 'networkidle' });
  const [audioChooser] = await Promise.all([
    flutterPage.waitForEvent('filechooser'),
    flutterPage.getByRole('button', { name: '上传音频', exact: true }).click(),
  ]);
  const audioResponse = await waitForActionResponse(flutterPage, response =>
    response.request().method() === 'POST' && response.url().endsWith(`/pets/${pet.id}/photos`),
  () => audioChooser.setFiles({ name: 'picker-course.wav', mimeType: 'audio/wav', buffer: audioBytes }));
  const audio = await audioResponse.json();
  if (!audioResponse.ok() || audio.type !== 'audio' || audio.source !== 'course'
      || audio.category !== 'course_audio' || audio.metadata?.origin !== 'online_lessons') {
    throw new Error('Flutter lesson picker did not persist the shared catalog contract');
  }
  await flutterPage.getByRole('button', { name: '上传音频', exact: true }).waitFor();
  await flutterPage.getByRole('group', { name: audio.name, exact: true }).waitFor();
  const audioCard = webPage.locator('.audio-card', { hasText: audio.name });
  await audioCard.waitFor();
  await audioCard.click();
  await webPage.getByLabel('循环次数', { exact: true }).fill('1');
  await webPage.waitForFunction(() => {
    const media = document.querySelector('audio');
    return media instanceof HTMLAudioElement && media.readyState >= HTMLMediaElement.HAVE_METADATA;
  });
  await flutterPage.screenshot({ path: join(outputDir, 'lesson-picker-flutter.png') });
  await webPage.screenshot({ path: join(outputDir, 'lesson-picker-web.png') });
  const eventResponse = await waitForActionResponse(webPage, response =>
    response.request().method() === 'POST' && response.url().endsWith(`/pets/${pet.id}/events`),
  () => webPage.getByRole('button', { name: '开始播放', exact: true }).click());
  const event = await eventResponse.json();
  const metadata = typeof event.metadata === 'string' ? JSON.parse(event.metadata) : event.metadata;
  if (!eventResponse.ok() || metadata?.audio_id !== audio.id || metadata?.completed !== true
      || metadata?.loop_count !== 1) throw new Error('Web playback did not record the Flutter-uploaded audio');
  // The recent playback panel is below the lazily built audio list.
  // Scroll the real viewport rather than waiting for an offscreen semantics node.
  // ListTile combines title and subtitle in one Flutter semantics node.
  // Match the real event title within its full (title + date) row.
  const playbackEntry = flutterPage.getByRole('group', { name: /^最近播放/ })
    .locator('flt-semantics').filter({ hasText: event.description }).last();
  const viewport = flutterPage.viewportSize();
  await flutterPage.mouse.move(viewport.width / 2, viewport.height * 0.65);
  for (let attempt = 0; attempt < 24; attempt++) {
    const bounds = await playbackEntry.count() ? await playbackEntry.boundingBox() : null;
    if (bounds && bounds.y >= 110 && bounds.y + bounds.height < viewport.height - 85) break;
    await flutterPage.mouse.wheel(0, 440);
    await flutterPage.waitForTimeout(400);
  }
  await playbackEntry.waitFor({ state: 'visible' });
  const playbackBounds = await playbackEntry.boundingBox();
  if (!playbackBounds || playbackBounds.y < 0 || playbackBounds.y + playbackBounds.height >= viewport.height - 75) {
    throw new Error('Synced lesson event is not visible above the Flutter bottom navigation');
  }
  const events = assertOk(await api(flutterPage, '/pets/'+pet.id+'/events', { token }), 'lesson playback readback');
  if (!events.some(row => row.id === event.id && row.description === event.description)) {
    throw new Error('Flutter lesson playback event ID or description did not persist');
  }
  await flutterPage.screenshot({ path: join(outputDir, 'lesson-playback-flutter.png') });
  const persisted = assertOk(await api(flutterPage, `/pets/${pet.id}/photos`, { token }), 'picker media readback');
  if (![image, audio].every(expected => persisted.some(photo => photo.id === expected.id
      && photo.url === expected.url && photo.size_bytes === expected.size_bytes))) {
    throw new Error('Picker uploads did not survive REST catalog readback');
  }
  // Voice training is now a real Navigator subroute. Return through its
  // actual back control before the subsequent Settings journey; never
  // reload the page to conceal a route or account-state regression.
  const lessonBack = flutterPage.getByRole('button', { name: /^(返回|Back)$/, exact: true });
  const mainHome = flutterPage.getByRole('button', { name: /^(首页|Home)$/, exact: true }).last();
  await mainHome.waitFor({ state: 'hidden' });
  await lessonBack.click();
  await mainHome.waitFor({ state: 'visible' });
  await lessonBack.waitFor({ state: 'hidden' });
  await flutterPage.screenshot({ path: join(outputDir, 'lesson-return-home-flutter.png') });
  return { albumPhotoId: image.id, courseAudioId: audio.id, playbackEventId: event.id,
    actualFlutterPickers: true, webRealtimeReadback: true, webImageDecoded: true,
    webAudioPlaybackRecorded: true, flutterPlaybackRealtimeReadback: true, restReadback: true,
    lessonReturnedToMain: true };
}

async function assertFlutterVideoPlayback(page, outputDir, name) {
  const video = page.locator('video').last();
  await video.waitFor({ state: 'attached', timeout: 30000 });
  await page.waitForFunction(video => video.readyState >= 2 && video.videoWidth === 160,
    await video.elementHandle());
  if (!await video.evaluate(video => video.paused)) {
    throw new Error(`${name}: Flutter preview must open paused`);
  }
  const play = page.getByRole('button', { name: '播放视频', exact: true });
  await play.focus();
  await page.keyboard.press('Enter');
  await page.waitForTimeout(400);
  if (await video.evaluate(video => video.paused)) {
    const bounds = await play.boundingBox();
    if (!bounds) throw new Error('play button bounds missing');
    await page.mouse.click(bounds.x + bounds.width / 2, bounds.y + bounds.height / 2);
  }
  await page.mouse.move(200, 80);
  await page.waitForFunction(video => video.currentTime > 0.25 && !video.paused,
    await video.elementHandle());
  const pause = page.getByRole('button', { name: '暂停视频', exact: true });
  await pause.focus(); await page.keyboard.press('Enter');
  await page.waitForTimeout(300);
  if (!await video.evaluate(video => video.paused)) {
    const bounds = await pause.boundingBox();
    if (!bounds) throw new Error('pause button bounds missing');
    await page.mouse.click(bounds.x + bounds.width / 2, bounds.y + bounds.height / 2);
  }
  await page.waitForFunction(video => video.paused, await video.elementHandle());
  const slider = page.getByRole('slider');
  const bounds = await slider.boundingBox();
  if (!bounds) throw new Error(`${name}: missing seek control bounds`);
  await slider.focus();
  for (let i=0; i<12; i++) {
    await page.keyboard.press('ArrowRight');
    await page.waitForTimeout(160);
    if (await video.evaluate(v => v.currentTime > v.duration * .5)) break;
  }
  if (!await video.evaluate(v => v.currentTime > v.duration * .5)) {
    // Actual track screenshot at 428x882: visible bar spans x=24..404.
    // Semantics range can bound only the thumb, not the entire visible track.
    const viewport = page.viewportSize();
    await page.mouse.click(viewport.width * .7, bounds.y + bounds.height / 2);
  }
  await page.waitForFunction(video => video.currentTime > video.duration * 0.5,
    await video.elementHandle());
  const mute = page.getByRole('button', { name: '静音', exact: true });
  await mute.focus(); await page.keyboard.press('Enter');
  await page.waitForTimeout(300);
  if (!await video.evaluate(v => v.volume === 0 || v.muted)) {
    const box = await mute.boundingBox();
    if (!box) throw new Error('mute button bounds missing');
    await page.mouse.click(box.x + box.width / 2, box.y + box.height / 2);
  }
  await page.waitForFunction(video => video.volume === 0 || video.muted, await video.elementHandle());
  const evidence = await video.evaluate(video => ({
    width: video.videoWidth, height: video.videoHeight, duration: video.duration,
    position: video.currentTime, paused: video.paused, muted: video.muted || video.volume === 0,
  }));
  await page.screenshot({ path: join(outputDir, `${name}.png`) });
  return evidence;
}

async function assertFlutterPetRefresh(page, token, petName) {
  await page.reload({ waitUntil: 'domcontentloaded', timeout: 30000 });
  await page.waitForSelector('flutter-view', { state: 'attached', timeout: 120000 });
  await enableFlutterSemantics(page);
  await page.locator('flt-semantics', { hasText: new RegExp(petName) }).first().waitFor({
    state: 'visible',
    timeout: 15000,
  });
  const persistedToken = await persistedFlutterToken(page);
  if (persistedToken !== token) throw new Error('Flutter login did not survive reload');
}

async function assertPetDeletionJourney(vueClient, flutterPage, flutterToken, accountId, survivor, outputDir) {
  const page = vueClient.page;
  const token = await page.evaluate(() => localStorage.getItem('access_token'));
  for (const [client, session] of [[page, token], [flutterPage, flutterToken]]) {
    if (assertOk(await api(client, '/auth/me', { token: session }), 'pet deletion identity').id !== accountId) {
      throw new Error('Pet deletion clients authenticated different accounts');
    }
  }
  const pet = assertOk(await api(page, '/pets', {
    method: 'POST', token, body: { name: '删除验收宠物', type: 'parrot' },
  }), 'seed disposable deletion pet');
  const uploadResponse = await page.request.post(`${apiBase}/pets/${pet.id}/media/upload`, {
    headers: { authorization: `Bearer ${token}` }, multipart: { file: samplePng },
  });
  if (!uploadResponse.ok()) throw new Error('Pet deletion media fixture upload failed');
  const media = await uploadResponse.json();
  const date = new Date().toISOString();
  const routes = {
    weights: { weight: 88.2, unit: 'g', date, images: [media.url] },
    expenses: { amount: 19.8, category: 'food', date },
    events: { record_type: 'feeding', description: '删除关联记录验收', date },
    photos: { name: '删除关联照片', url: media.url, type: 'image', source: 'manual',
      storage_key: media.storage_key, size_bytes: media.size_bytes, mime_type: media.mime_type },
  };
  const childIds = [];
  for (const [route, body] of Object.entries(routes)) {
    const row = assertOk(await api(page, `/pets/${pet.id}/${route}`, { method: 'POST', token, body }),
      `seed deletion ${route}`);
    childIds.push(row.id);
  }
  const beforeSurvivor = assertOk(await api(page, `/pets/${survivor.id}`, { token }), 'deletion survivor baseline');
  const before = assertOk(await api(page, '/sync/pull?cursor=0&limit=1000', { token }), 'deletion baseline');
  if (before.has_more) throw new Error('Deletion baseline exceeded its explicit page bound');
  await assertFlutterPetRefresh(flutterPage, flutterToken, survivor.name);
  await flutterPage.getByRole('button', { name: '设置', exact: true }).last().click();
  await flutterPage.locator('flt-semantics[role="button"]', { hasText: /^宠物档案\n/ }).first().click();
  const petChoice = flutterPage.getByRole('checkbox', { name: new RegExp(`${pet.name}$`) });
  await petChoice.click();
  await flutterPage.getByRole('group', { name: new RegExp(`${pet.name}\\s`) })
    .waitFor({ state: 'visible', timeout: 15000 });
  const flutterMarker = await flutterPage.evaluate(() => {
    window.__petDeletionDocumentMarker = `${Date.now()}-${Math.random()}`;
    return window.__petDeletionDocumentMarker;
  });
  await page.goto(`${vueUrl}/settings`, { waitUntil: 'networkidle' });
  const row = page.locator('.pet-item').filter({ hasText: pet.name });
  await row.waitFor({ state: 'visible' });
  await row.locator('.pet-actions button').click();
  const confirmation = page.getByRole('dialog');
  await confirmation.getByText(new RegExp(pet.name)).waitFor();
  await page.screenshot({ path: join(outputDir, 'pet-delete-confirmation.png') });
  await confirmation.getByRole('button', { name: /^取\s*消$/ }).click();
  await confirmation.waitFor({ state: 'hidden' });
  assertOk(await api(page, `/pets/${pet.id}`, { token }), 'cancel preserved pet');
  const cancelled = assertOk(await api(page, `/sync/pull?cursor=${before.cursor}&limit=1000`, { token }),
    'cancel preserved stream');
  if (cancelled.changes.length) throw new Error('Cancelling pet deletion changed the stream');
  await row.locator('.pet-actions button').click();
  const deleted = await waitForActionResponse(page, response =>
    response.request().method() === 'DELETE' && response.url().endsWith(`/pets/${pet.id}`),
  () => confirmation.getByRole('button', { name: /^删\s*除$/ }).click());
  if (!deleted.ok()) throw new Error('Web pet deletion form failed');
  await row.waitFor({ state: 'hidden' });
  await petChoice.waitFor({ state: 'hidden', timeout: 15000 });
  await flutterPage.getByRole('group', { name: new RegExp(`${survivor.name}\\s`) })
    .waitFor({ state: 'visible' });
  if (await flutterPage.evaluate(() => window.__petDeletionDocumentMarker) !== flutterMarker) {
    throw new Error('Pet deletion realtime acceptance unexpectedly reloaded Flutter');
  }
  await page.screenshot({ path: join(outputDir, 'pet-delete-web-result.png') });
  await flutterPage.screenshot({ path: join(outputDir, 'pet-delete-flutter-realtime.png') });
  const changes = assertOk(await api(page, `/sync/pull?cursor=${before.cursor}&limit=1000`, { token }),
    'pet deletion tombstones').changes;
  if (changes.length !== 6 || changes.some(change => change.action !== 'delete')
      || changes.at(-1).entity_id !== pet.id || changes.at(-1).entity_type !== 'pet'
      || changes.slice(0, -1).some(change => change.data?.pet_id !== pet.id)
      || childIds.some(id => !changes.some(change => change.entity_id === id))) {
    throw new Error('Pet deletion did not emit exactly its child-first tombstones');
  }
  for (const client of [[page, token], [flutterPage, flutterToken]]) {
    for (const route of Object.keys(routes)) {
      if ((await api(client[0], `/pets/${pet.id}/${route}`, { token: client[1] })).status !== 404) {
        throw new Error(`Deleted pet still exposes ${route}`);
      }
    }
    const afterSurvivor = assertOk(await api(client[0], `/pets/${survivor.id}`, { token: client[1] }),
      'unrelated survivor readback');
    if (JSON.stringify(afterSurvivor) !== JSON.stringify(beforeSurvivor)) {
      throw new Error('Deleting the disposable pet changed another pet');
    }
  }
  await page.reload({ waitUntil: 'networkidle' });
  await row.waitFor({ state: 'hidden' });
  await assertFlutterPetRefresh(flutterPage, flutterToken, survivor.name);
  return { userId: accountId, deletedPetId: pet.id, childIds, tombstones: changes.length,
    webConfirmationCancelledThenConfirmed: true, flutterActivePetRemovedWithoutReload: true,
    survivorUnchanged: true, reloadReadbackVerified: true,
    scope: 'Web delete UI to Flutter Web realtime and authenticated API, not native offline deletion' };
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

async function assertMemberPasswordJourney(browser, account, petName, outputDir, existing) {
  // Member/account scenarios use desktop navigation, independent of prior audits.
  await existing.vue.page.setViewportSize({ width: 1280, height: 900 });
  const admin = await openVueClient(browser, 'administrator', adminEmail, adminPassword);
  if (!admin) throw new Error('Password UI acceptance requires Vue');
  const page = admin.page;
  await page.goto(`${vueUrl}/settings/members`, { waitUntil: 'networkidle' });
  const token = await page.evaluate(() => localStorage.getItem('access_token'));
  const operator = assertOk(await api(page, '/auth/me', { token }), 'password operator');
  if (!operator.is_admin || operator.id === account.id) throw new Error('Invalid password test operator');

  // Create a run-owned member through the UI; never reset a pre-existing user.
  const otherName = `member_${Date.now()}`;
  const originalPassword = crypto.randomUUID();
  await page.getByRole('button', { name: '添加成员', exact: true }).click();
  await page.getByPlaceholder('输入用户名', { exact: true }).fill(otherName);
  await page.getByPlaceholder('输入邮箱', { exact: true }).fill(`${otherName}@example.com`);
  await page.getByPlaceholder('输入密码', { exact: true }).fill(originalPassword);
  const created = await waitForActionResponse(page, response =>
    response.request().method() === 'POST' && response.url().endsWith('/auth/members'),
  () => page.locator('.dialog-footer .ant-btn-primary').click());
  if (!created.ok()) throw new Error('Member create UI failed');
  const other = await created.json();
  await page.locator('.dialog-overlay').waitFor({ state: 'hidden' });

  const oldWebToken = await existing.vue.page.evaluate(() => localStorage.getItem('access_token'));
  const oldFlutterToken = await persistedFlutterToken(existing.flutter.page);
  if (!oldWebToken || !oldFlutterToken) throw new Error('Existing sessions missing before reset');
  await connectSyncSocket(existing.flutter.page, oldFlutterToken);

  const targetRow = page.locator('.member-row').filter({ hasText: account.username });
  await targetRow.getByTitle('修改密码', { exact: true }).click();
  await page.locator('.dialog-hint').filter({ hasText: account.username }).waitFor();
  const replacementPassword = crypto.randomUUID();
  await page.getByPlaceholder('输入新密码（至少6位）', { exact: true }).fill(replacementPassword);
  await page.getByPlaceholder('再次输入新密码', { exact: true }).fill(replacementPassword);
  const response = await waitForActionResponse(page, response =>
    response.request().method() === 'POST' && response.url().includes('/auth/')
      && response.url().includes('password'),
  () => page.locator('.dialog-footer .ant-btn-primary').click());
  if (!response.ok() || !response.url().endsWith(`/auth/members/${account.id}/password`)) {
    throw new Error('Member password UI did not reset the exact target');
  }
  await page.locator('.dialog-overlay').waitFor({ state: 'hidden' });
  for (const oldToken of [oldWebToken, oldFlutterToken]) {
    const oldSession = await api(page, '/auth/me', { token: oldToken });
    if (oldSession.status !== 401) throw new Error('Existing JWT was not revoked by password reset');
  }
  await existing.flutter.page.waitForFunction(() => window.__haypetSyncCloseCode === 4001,
    null, { timeout: 10000 });

  // Reuse both existing browser contexts. No token injection or storage clearing.
  await existing.vue.page.goto(`${vueUrl}/settings/devices`, { waitUntil: 'domcontentloaded' });
  await existing.vue.page.waitForURL(/\/login(?:\?|$)/, { timeout: 15000 });
  await existing.vue.page.locator('input[type="email"]').fill(account.email);
  await existing.vue.page.locator('#form_item_password').fill(replacementPassword);
  await existing.vue.page.locator('button[type="submit"]').click();
  await existing.vue.page.waitForURL(/\/(home)?$/, { timeout: 15000 });
  const reauthenticatedWebToken = await existing.vue.page.evaluate(() => localStorage.getItem('access_token'));
  const reauthenticatedWebUser = assertOk(await api(page, '/auth/me', {
    token: reauthenticatedWebToken,
  }), 'existing Web reauthentication');
  if (reauthenticatedWebUser.id !== account.id) throw new Error('Web reauthentication changed account');
  await assertVuePetRefresh(existing.vue, petName);
  await existing.vue.page.screenshot({ path: join(outputDir, 'password-reset-existing-web-reauth.png'), animations: 'disabled' });

  const expiredSockets = [];
  const observeExpiredSocket = socket => {
    if (new URL(socket.url()).pathname === '/ws') expiredSockets.push(true);
  };
  existing.flutter.page.on('websocket', observeExpiredSocket);
  await existing.flutter.page.reload({ waitUntil: 'domcontentloaded' });
  const expiredPanel = await openFlutterCloudUi(existing.flutter.page);
  const expiredEntry = existing.flutter.page.locator('flt-semantics[role="button"]', {
    hasText: /^登录状态已失效/,
  }).first();
  await expiredEntry.waitFor({ timeout: 15000 });
  await expiredPanel.locator('flt-semantics', {
    hasText: /^实时同步\s+登录状态已失效，请重新登录\s+需登录$/,
  }).waitFor();
  // A rejected startup account must not enter the reconnect loop at all.
  await existing.flutter.page.waitForTimeout(3500);
  if (expiredSockets.length || await expiredPanel.getByText('连接中').count()) {
    throw new Error('Expired Flutter account still connects or retries realtime');
  }
  existing.flutter.page.off('websocket', observeExpiredSocket);
  const retainedToken = await persistedFlutterToken(existing.flutter.page);
  if (retainedToken !== oldFlutterToken) throw new Error('Flutter silently removed or replaced the expired session');
  await existing.flutter.page.screenshot({ path: join(outputDir, 'password-reset-flutter-expired.png'), animations: 'disabled' });
  await expiredEntry.click();
  const reauthenticatedFlutterToken = await submitFlutterCredentials(
    existing.flutter.page, account.username, replacementPassword, account.id,
  );
  await assertFlutterPetRefresh(existing.flutter.page, reauthenticatedFlutterToken, petName);
  await existing.flutter.page.screenshot({ path: join(outputDir, 'password-reset-existing-flutter-reauth.png'), animations: 'disabled' });

  const rejected = await api(page, '/auth/login', { method: 'POST', body: {
    username: account.username, password: account.password,
  } });
  if (rejected.status !== 401) throw new Error('Old target password still authenticates');
  for (const [username, password, expectedId] of [
    [adminEmail, adminPassword, operator.id], [otherName, originalPassword, other.id],
  ]) {
    const session = assertOk(await api(page, '/auth/login', {
      method: 'POST', body: { username, password },
    }), 'unmodified account login');
    if (session.user.id !== expectedId) throw new Error('Password reset affected another account');
    const wrong = await api(page, '/auth/login', { method: 'POST', body: { username, password: replacementPassword } });
    if (wrong.status !== 401) throw new Error('Replacement password unexpectedly authenticates another account');
  }
  // The operator's row must use the shared self-change dialog, with an old-password field.
  await page.locator('.member-row').filter({ hasText: operator.email }).getByTitle('修改密码', { exact: true }).click();
  await page.getByPlaceholder('输入当前密码', { exact: true }).waitFor();
  await page.locator('.dialog-footer .ant-btn-primary').click();
  await page.locator('.error-text').filter({ hasText: '请输入当前密码' }).waitFor();
  await page.screenshot({ path: join(outputDir, 'member-self-password-required.png'), animations: 'disabled' });
  await page.getByRole('button', { name: '取消', exact: true }).click();
  await page.screenshot({ path: join(outputDir, 'member-password-reset-complete.png'), animations: 'disabled' });

  const reloggedWeb = await openVueClient(browser, account.username, account.email, replacementPassword);
  await assertVuePetRefresh(reloggedWeb, petName);
  const webToken = await reloggedWeb.page.evaluate(() => localStorage.getItem('access_token'));
  const webUser = assertOk(await api(reloggedWeb.page, '/auth/me', { token: webToken }), 'reset Web account');
  if (webUser.id !== account.id) throw new Error('Web relogin selected a different account');
  await reloggedWeb.page.screenshot({ path: join(outputDir, 'password-reset-web-relogin.png') });
  const reloggedFlutter = await openClient(browser, urlB);
  const flutterToken = await loginFlutterUi(reloggedFlutter.page, account.username, replacementPassword, account.id);
  await assertFlutterPetRefresh(reloggedFlutter.page, flutterToken, petName);
  await reloggedFlutter.page.screenshot({ path: join(outputDir, 'password-reset-flutter-relogin.png') });
  await reloggedWeb.context.close();
  await reloggedFlutter.context.close();
  const accountSwitch = await assertAccountPresetSwitch(existing, [
    { ...account, password: replacementPassword, token: reauthenticatedWebToken, petName },
    { ...other, username: otherName, email: `${otherName}@example.com`, password: originalPassword },
  ], outputDir);
  await admin.context.close();
  return { targetUserId: account.id, operatorUserId: operator.id, unrelatedUserId: other.id,
    memberCreateUi: true, exactTargetResetUi: true, oldPasswordRejected: true,
    oldWebAndFlutterJwtRejected: true, existingSocketCloseCode: 4001,
    existingWebRedirectAndReauthUi: true, existingFlutterExpiredAndReauthUi: true,
    flutterExpiredTokenRetained: true, expiredStartupSocketAttempts: expiredSockets.length,
    expiredRealtimeShowsLoginRequired: true, accountSwitch,
    operatorAndUnrelatedUnchanged: true, selfChangeRequiresOldPasswordUi: true,
    webAndFlutterReloginSameAccount: true, petPreservedAfterRelogin: true };
}

async function seedAccountAvatar(page, account, color, name) {
  const token = account.token || assertOk(await api(page, '/auth/login', {
    method: 'POST', body: { username: account.username, password: account.password },
  }), 'preset account login').access_token;
  const response = await page.evaluate(async ({ apiBase, token, color, name }) => {
    const canvas = document.createElement('canvas');
    canvas.width = canvas.height = 50;
    const ctx = canvas.getContext('2d');
    ctx.fillStyle = color;
    ctx.fillRect(0, 0, 50, 50);
    const blob = await new Promise(resolve => canvas.toBlob(resolve, 'image/png'));
    const form = new FormData();
    form.append('name', name);
    form.append('file', blob, 'account-avatar.png');
    const result = await fetch(`${apiBase}/pet-config/me/avatars`, {
      method: 'POST', headers: { authorization: `Bearer ${token}` }, body: form,
    });
    return { ok: result.ok, status: result.status, data: await result.json() };
  }, { apiBase, token, color, name });
  const config = assertOk(response, 'upload account avatar');
  const preset = config.avatar_presets.find(item => item.name === name);
  if (!preset?.asset?.startsWith(`/uploads/defaults/accounts/${account.id}/`)) {
    throw new Error('Uploaded preset is not owned by its authenticated account');
  }
  let pets = assertOk(await api(page, '/pets', { token }), 'preset pets');
  if (!pets.length) {
    pets = [assertOk(await api(page, '/pets', { token, method: 'POST', body: {
      name: `Preset account ${name}`, type: 'cat', avatar_url: preset.asset,
    } }), 'seed isolated account pet')];
  }
  return { ...account, token, preset, color, petName: account.petName || pets[0].name };
}

async function assertDrawnPreset(page, anchor, rgb, outputDir, name, surface = anchor) {
  await anchor.scrollIntoViewIfNeeded();
  let coloredPixels = 0;
  for (let attempt = 0; attempt < 20; attempt++) {
    const screenshot = await surface.screenshot();
    coloredPixels = await page.evaluate(async ({ data, rgb }) => {
      const image = new Image();
      image.src = `data:image/png;base64,${data}`;
      await image.decode();
      const canvas = document.createElement('canvas');
      canvas.width = image.width; canvas.height = image.height;
      const ctx = canvas.getContext('2d');
      ctx.drawImage(image, 0, 0);
      const pixels = ctx.getImageData(0, 0, image.width, image.height).data;
      let count = 0;
      for (let i = 0; i < pixels.length; i += 4) {
        if (rgb.every((value, index) => Math.abs(pixels[i + index] - value) < 5) && pixels[i + 3] > 230) count++;
      }
      return count;
    }, { data: screenshot.toString('base64'), rgb });
    if (coloredPixels >= 1000) break;
    await page.waitForTimeout(100);
  }
  await page.screenshot({ path: join(outputDir, `${name}.png`), animations: 'disabled' });
  if (coloredPixels < 1000) throw new Error(`${name}: uploaded preset was not painted (${coloredPixels} pixels)`);
  return coloredPixels;
}

async function assertProfileMediaJourney(browser, client, account, pet, outputDir) {
  if (!client) return null;
  const page = client.page;
  const runtimeErrors = [];
  const onError = error => runtimeErrors.push(error.message);
  page.on('pageerror', onError);
  const token = await page.evaluate(() => localStorage.getItem('access_token'));
  const identity = assertOk(await api(page, '/auth/me', { token }), 'profile Web identity');
  if (identity.id !== account.id) throw new Error('Profile Web account differs');
  await page.setViewportSize({ width: 390, height: 844 });
  await page.goto(`${vueUrl}/profile`, { waitUntil: 'networkidle' });
  await page.getByRole('heading', { name: pet.name, exact: true }).waitFor();

  const remoteName = `${pet.name} sync`;
  const documentMarker = await page.evaluate(() => {
    window.__catalogDocumentMarker = `${Date.now()}-${Math.random()}`;
    return window.__catalogDocumentMarker;
  });
  const remoteLogin = assertOk(await api(page, '/auth/login', {
    method: 'POST', body: { username: account.username, password: account.password },
  }), 'independent pet editor login');
  if (remoteLogin.user.id !== account.id) throw new Error('Pet editor account differs');
  assertOk(await api(page, `/pets/${pet.id}`, {
    token: remoteLogin.access_token, method: 'PUT', body: { name: remoteName },
  }), 'independent API pet rename');
  await page.getByRole('heading', { name: remoteName, exact: true }).waitFor();
  await page.screenshot({ path: join(outputDir, 'profile-catalog-realtime.png'), animations: 'disabled' });
  assertOk(await api(page, `/pets/${pet.id}`, {
    token: remoteLogin.access_token, method: 'PUT', body: { name: pet.name },
  }), 'restore API pet name');
  await page.getByRole('heading', { name: pet.name, exact: true }).waitFor();
  if (await page.evaluate(() => window.__catalogDocumentMarker) !== documentMarker) {
    throw new Error('Pet realtime check unexpectedly reloaded the document');
  }
  const catalogRealtime = {
    userId: account.id, petId: pet.id, renamed: remoteName, restored: pet.name,
    noDocumentReload: true, source: 'independent API login, not a form edit',
  };

  const fixture = async (color, name) => ({
    name, mimeType: 'image/png',
    buffer: Buffer.from(await page.evaluate(color => {
      const canvas = document.createElement('canvas');
      canvas.width = 640; canvas.height = 480;
      const context = canvas.getContext('2d');
      context.fillStyle = color;
      context.fillRect(0, 0, canvas.width, canvas.height);
      return canvas.toDataURL('image/png').split(',')[1];
    }, color), 'base64'),
  });
  const avatarFile = await fixture('#19b564', 'profile-avatar.png');
  const coverFile = await fixture('#ec3e7b', 'profile-cover.png');
  const mediaRoot = target => page.locator(target === 'avatar'
    ? '.avatar-ring' : '.cover-settings .avatar-upload');
  const saves = [];
  async function cropAndSave(target, file) {
    await mediaRoot(target).locator('input[type="file"]').setInputFiles(file);
    const dialog = page.getByRole('dialog');
    await dialog.locator('.crop-canvas').waitFor();
    await page.waitForFunction(image => image.complete && image.naturalWidth > 0,
      await dialog.locator('.crop-source').elementHandle());
    const response = await waitForActionResponse(page, response =>
      response.request().method() === 'PATCH' && response.url().endsWith(`/pets/${pet.id}`),
    () => dialog.getByRole('button', { name: /^确\s*定$/ }).click());
    const saved = await response.json();
    const url = saved[`${target}_url`];
    if (!response.ok() || !url?.startsWith('/uploads/')) {
      throw new Error(`Profile ${target} did not persist an uploaded URL`);
    }
    await dialog.waitFor({ state: 'hidden' });
    await page.waitForFunction(({ selector, url }) => {
      const image = document.querySelector(selector);
      return image?.complete && image.naturalWidth > 0 &&
        new URL(image.src).pathname === new URL(url, location.href).pathname;
    }, { selector: target === 'avatar' ? '.avatar-ring .avatar-img'
      : '.cover-settings .avatar-img', url });
    saves.push({ target, url });
    return url;
  }
  let avatarUrl = await cropAndSave('avatar', avatarFile);
  const coverUrl = await cropAndSave('cover', coverFile);
  const mediaLayout = await page.evaluate(() => {
    const avatar = document.querySelector('.avatar-ring .avatar-display');
    const settings = document.querySelector('.cover-settings');
    const a = avatar.getBoundingClientRect();
    const b = settings.getBoundingClientRect();
    const target = document.elementFromPoint(a.x + a.width / 2, a.y + a.height / 2);
    return {
      avatarClickable: avatar.contains(target),
      controlsOverlapAvatar: a.left < b.right && a.right > b.left && a.top < b.bottom && a.bottom > b.top,
      horizontalOverflow: document.documentElement.scrollWidth > innerWidth,
    };
  });
  if (!mediaLayout.avatarClickable || mediaLayout.controlsOverlapAvatar || mediaLayout.horizontalOverflow) {
    await page.screenshot({ path: join(outputDir, 'profile-media-layout-failure.png') });
    throw new Error(`Profile media controls obstruct narrow-screen interaction: ${JSON.stringify(mediaLayout)}`);
  }
  await page.screenshot({ path: join(outputDir, 'profile-media-controls.png') });
  // Reopen a durable backend image, not just a newly selected local blob.
  await mediaRoot('avatar').locator('.avatar-display').click();
  const recrop = page.getByRole('dialog');
  await recrop.locator('.crop-canvas').waitFor();
  await page.waitForFunction(image => image.complete && image.naturalWidth > 0,
    await recrop.locator('.crop-source').elementHandle());
  const recropped = await waitForActionResponse(page, response =>
    response.request().method() === 'PATCH' && response.url().endsWith(`/pets/${pet.id}`),
  () => recrop.getByRole('button', { name: /^确\s*定$/ }).click());
  const recroppedPet = await recropped.json();
  if (!recropped.ok() || !recroppedPet.avatar_url?.startsWith('/uploads/')) {
    throw new Error('Durable uploaded avatar could not be recropped');
  }
  avatarUrl = recroppedPet.avatar_url;
  await recrop.waitFor({ state: 'hidden' });

  await page.reload({ waitUntil: 'networkidle' });
  const persisted = assertOk(await api(page, `/pets/${pet.id}`, { token }), 'profile media reload');
  if (persisted.avatar_url !== avatarUrl || persisted.cover_url !== coverUrl) {
    throw new Error('Reload lost profile media');
  }
  await assertDrawnPreset(page, mediaRoot('avatar'), [25, 181, 100], outputDir,
    'profile-web-uploaded-avatar');
  for (const target of ['cover', 'avatar']) {
    await page.locator('.avatar-section').hover();
    const removed = await waitForActionResponse(page, response =>
      response.request().method() === 'PATCH' && response.url().endsWith(`/pets/${pet.id}`),
    () => mediaRoot(target).locator('.remove-btn').click());
    const cleared = await removed.json();
    if (!removed.ok() || cleared[`${target}_url`]) throw new Error(`Profile ${target} was not cleared`);
    await mediaRoot(target).locator('.avatar-img').waitFor({ state: 'hidden' });
  }
  avatarUrl = await cropAndSave('avatar', avatarFile);
  const finalPet = assertOk(await api(page, `/pets/${pet.id}`, { token }), 'profile final readback');
  if (finalPet.avatar_url !== avatarUrl || finalPet.cover_url) throw new Error('Profile final media differs');

  const reloggedWeb = await openVueClient(browser, account.username, account.email, account.password);
  const reloggedFlutter = await openClient(browser, urlB);
  reloggedWeb.page.on('pageerror', onError);
  reloggedFlutter.page.on('pageerror', onError);
  try {
    const webToken = await reloggedWeb.page.evaluate(() => localStorage.getItem('access_token'));
    if (assertOk(await api(reloggedWeb.page, '/auth/me', { token: webToken }), 'profile Web relogin').id !== account.id) {
      throw new Error('Profile Web relogin identity differs');
    }
    await reloggedWeb.page.goto(`${vueUrl}/profile`, { waitUntil: 'networkidle' });
    await assertDrawnPreset(reloggedWeb.page, reloggedWeb.page.locator('.avatar-ring'),
      [25, 181, 100], outputDir, 'profile-web-media-relogin');
    const flutterToken = await loginFlutterUi(reloggedFlutter.page, account.username, account.password, account.id);
    await assertFlutterPetRefresh(reloggedFlutter.page, flutterToken, pet.name);
    const flutterPet = assertOk(await api(reloggedFlutter.page, `/pets/${pet.id}`, { token: flutterToken }),
      'profile Flutter authenticated readback');
    if (flutterPet.avatar_url !== avatarUrl) throw new Error('Profile Flutter media differs');
    // Flutter merges the pet name with neighboring text in its semantics tree.
    // assertFlutterPetRefresh above verifies the pet; pixels verify the renderer.
    await reloggedFlutter.page.screenshot({ path: join(outputDir, 'profile-flutter-relogin-before-paint.png') });
    const pixels = await assertDrawnPreset(reloggedFlutter.page,
      reloggedFlutter.page.locator('flutter-view'),
      [25, 181, 100], outputDir, 'profile-flutter-uploaded-avatar',
      reloggedFlutter.page.locator('flutter-view'));
    if (runtimeErrors.length) throw new Error(`Profile runtime errors: ${runtimeErrors.join('; ')}`);
    return { userId: account.id, petId: pet.id, catalogRealtime, saves, avatarUrl, mediaLayout,
      uploadCropReplaceClearUi: true, durableImageRecropUi: true,
      webRefreshAndRelogin: true, flutterUiLoginAndPaint: true,
      flutterAvatarPixels: pixels, runtimeErrors: 0,
      scope: 'Web profile media UI to Flutter home avatar; not all profile fields or native devices' };
  } finally {
    page.off('pageerror', onError);
    await reloggedWeb.context.close();
    await reloggedFlutter.context.close();
  }
}

// Profile chips expose the pet name through aria-label, while the active
// editable field merges its label and value into one semantics button.
// Inspect both text and accessibility labels so a stale account cannot hide
// in a combined semantic node (or a chip with an empty textContent).
async function flutterSemanticsContains(page, name) {
  return page.locator('flt-semantics').evaluateAll((nodes, text) =>
    nodes.some(node => (node.textContent || '').includes(text) ||
      (node.getAttribute('aria-label') || '').includes(text)), name);
}

function escapeExactRegex(text) {
  return text.replace(/[.*+?^${}()|[\]\\]/g, '\\$&');
}

async function assertAccountPresetSwitch(existing, initialAccounts, outputDir) {
  const web = existing.vue.page;
  const flutter = existing.flutter.page;
  const runtimeErrors = [];
  const onPageError = error => runtimeErrors.push(error.name);
  web.on('pageerror', onPageError);
  flutter.on('pageerror', onPageError);
  const stamp = Date.now();
  const a = await seedAccountAvatar(web, initialAccounts[0], '#164feb', `Account A ${stamp}`);
  const b = await seedAccountAvatar(web, initialAccounts[1], '#ed2675', `Account B ${stamp}`);
  const documentMarker = crypto.randomUUID();
  await web.evaluate(marker => { window.__haypetAccountSwitchDocument = marker; }, documentMarker);
  await flutter.evaluate(marker => { window.__haypetAccountSwitchDocument = marker; }, documentMarker);
  const results = [];
  for (const [account, absent, rgb, phase] of [
    [b, a, [237, 38, 117], 'account-b'], [a, b, [22, 79, 235], 'account-a-restored'],
  ]) {
    await web.locator('.d-settings-btn').click();
    await web.getByRole('button', { name: '退出登录', exact: true }).click();
    await web.waitForURL(/\/login(?:\?|$)/);
    await web.locator('input[type="email"]').fill(account.email);
    await web.locator('#form_item_password').fill(account.password);
    await web.locator('button[type="submit"]').click();
    await web.waitForURL(/\/(home)?$/);
    await web.getByRole('heading', { name: account.petName, exact: true }).waitFor();
    if (await web.getByText(absent.petName, { exact: true }).count()) throw new Error('Web exposes prior-account pet');
    const token = await web.evaluate(() => localStorage.getItem('access_token'));
    if (assertOk(await api(web, '/auth/me', { token }), 'switched Web account').id !== account.id) {
      throw new Error('Web switched to the wrong account');
    }
    await web.locator('.d-settings-btn').click();
    await web.getByRole('button', { name: '添加宠物', exact: true }).click();
    const webPreset = web.locator('.avatar-preset').filter({ hasText: account.preset.name });
    await webPreset.waitFor();
    if (await web.locator('.avatar-preset').filter({ hasText: absent.preset.name }).count()) {
      throw new Error('Web exposes prior-account avatar preset');
    }
    const img = webPreset.locator('img');
    await web.waitForFunction(img => img.complete && img.naturalWidth === 50, await img.elementHandle());
    if (new URL(await img.getAttribute('src'), vueUrl).origin !== new URL(apiBase).origin) {
      throw new Error('Preset image did not use the backend origin');
    }
    const webPixels = await assertDrawnPreset(web, webPreset, rgb, outputDir, `${phase}-web-presets`);
    const titleContrast = await web.locator('.ant-modal-content').evaluate(modal => {
      const luminance = color => {
        const channels = color.match(/[\d.]+/g).slice(0, 3).map(value => {
          const channel = Number(value) / 255;
          return channel <= 0.04045 ? channel / 12.92 : ((channel + 0.055) / 1.055) ** 2.4;
        });
        return channels.reduce((sum, value, index) => sum + value * [0.2126, 0.7152, 0.0722][index], 0);
      };
      const text = luminance(getComputedStyle(modal.querySelector('.create-pet-title')).color);
      const background = luminance(getComputedStyle(modal).backgroundColor);
      return (Math.max(text, background) + 0.05) / (Math.min(text, background) + 0.05);
    });
    if (titleContrast < 4.5) throw new Error(`Pet dialog title has insufficient contrast: ${titleContrast}`);
    await web.getByRole('dialog').getByRole('button', { name: /^取\s*消$/ }).click();
    // Return with app navigation, preserving the same composable/cache instance.
    await web.locator('.d-logo').click();

    const cloudPanel = await openFlutterCloudUi(flutter);
    await flutter.locator('flt-semantics[role="button"]', { hasText: /^账号已连接/ }).first().click();
    await flutter.getByRole('button', { name: '切换账号', exact: true }).click();
    await submitFlutterCredentials(flutter, account.username, account.password, account.id);
    await flutter.locator('flt-semantics[role="button"]', { hasText: /^返回$/ }).click();
    await cloudPanel.waitFor({ state: 'hidden' });
    await flutter.locator('flt-semantics[role="button"]', { hasText: /^云服务\n/ }).first().waitFor();
    const profileEntry = flutter.locator('flt-semantics[role="button"]', { hasText: /^宠物档案\n/ }).first();
    await profileEntry.click();
    // A chip alone proves discovery, not which profile was selected; assert
    // both the exact accessible chip and the exact active profile name field.
    const currentPetChip = flutter.getByRole('checkbox', { name: account.petName, exact: true });
    const currentProfileName = flutter.locator('flt-semantics[role="button"]', {
      hasText: new RegExp(`^名字\\s+${escapeExactRegex(account.petName)}$`),
    });
    await currentPetChip.waitFor({ state: 'visible' });
    await currentProfileName.waitFor({ state: 'visible' });
    if (await flutterSemanticsContains(flutter, absent.petName)) {
      throw new Error('Flutter exposes prior-account pet');
    }
    await flutter.getByRole('checkbox', { name: '添加', exact: true }).first().click();
    const flutterPreset = flutter.getByText(account.preset.name, { exact: true });
    await flutterPreset.waitFor();
    if (await flutterSemanticsContains(flutter, absent.preset.name)) {
      throw new Error('Flutter exposes prior-account avatar preset');
    }
    // Flutter's canvas image is outside the text-only semantics bounds. The
    // open modal dims the old profile, so only the uploaded preset has this RGB.
    const flutterPixels = await assertDrawnPreset(flutter, flutterPreset, rgb, outputDir,
      `${phase}-flutter-presets`, flutter.locator('flutter-view'));
    const cancel = flutter.getByRole('button', { name: '取消', exact: true });
    const viewport = flutter.viewportSize();
    for (let scroll = 0; scroll < 12; scroll++) {
      const bounds = await cancel.count() ? await cancel.boundingBox() : null;
      if (bounds && bounds.y >= 0 && bounds.y + bounds.height < viewport.height) break;
      await flutter.mouse.move(viewport.width / 2, viewport.height * 0.7);
      await flutter.mouse.wheel(0, 500);
      await flutter.waitForTimeout(100);
    }
    await cancel.click();
    await cancel.waitFor({ state: 'hidden' });
    await flutter.locator('flt-semantics[role="button"]', { hasText: /^返回$/ }).click();
    await profileEntry.waitFor();
    // A hovered tooltip can repeat the accessible name across consecutive backs.
    await flutter.locator('flt-semantics[role="button"]', { hasText: /^返回$/ }).click();
    await flutter.getByRole('button', { name: '首页', exact: true }).waitFor();
    for (const page of [web, flutter]) {
      if (await page.evaluate(() => window.__haypetAccountSwitchDocument) !== documentMarker) {
        throw new Error('Account switch was masked by a page reload');
      }
    }
    results.push({ userId: account.id, webPixels, flutterPixels, titleContrast });
  }
  web.off('pageerror', onPageError);
  flutter.off('pageerror', onPageError);
  if (runtimeErrors.length) throw new Error(`Account switch raised ${runtimeErrors.length} runtime errors: ${runtimeErrors.join(', ')}`);
  return { sequence: [a.id, b.id, a.id], noDocumentReload: true,
    petAndPresetIsolation: true, runtimeErrors: 0, decodedAvatarPixels: results };
}

async function assertVuePetRefresh(client, petName) {
  if (!client) return;
  await client.page.goto(`${vueUrl}/home`, { waitUntil: 'networkidle', timeout: 30000 });
  await client.page.getByRole('heading', { name: petName, exact: true }).waitFor({
    state: 'visible',
    timeout: 15000,
  });
}

async function waitForSettings(page, token, expected) {
  return waitForSettingsValues(async () =>
    assertOk(await api(page, '/settings', { token }), 'effective settings readback'), expected);
}

const flutterSettingsButton = (page, name) => page.locator('flt-semantics[role="button"]', { hasText: name }).last();

async function openFlutterPreferences(page) {
  await page.getByRole('button', { name: /^(首页|Home)$/, exact: true }).last().waitFor();
  await flutterSettingsButton(page, /^设置$/).click();
  const entry = flutterSettingsButton(page, /^个性化设置(?:\s|$)/);
  await entry.click();
  await flutterSettingsButton(page, /^外观模式(?:\s|$)/).waitFor();
}

async function leaveFlutterPreferences(page) {
  // The appearance sheet has an explicit close button; the media/record
  // sub-sheets replace it and expose a real modal barrier. Escape can be
  // consumed by a focused Flutter Web control, leaving the sheet open.
  await page.waitForTimeout(350);
  const close = page.getByRole('button', {name:'关闭个性化设置',exact:true});
  const barrier = page.getByRole('button', {name:/^(Dismiss|关闭)$/,exact:true}).last();
  if (await close.isVisible()) {
    await close.click();
    await close.waitFor({state:'hidden'});
  } else if (await barrier.isVisible()) {
    await barrier.click();
    await barrier.waitFor({state:'hidden'});
  }
  const entry = flutterSettingsButton(page, /^个性化设置(?:\s|$)/);
  const viewport = page.viewportSize();
  for (let i=0; i<10 && !(await entry.isVisible()); i++) {
    await page.mouse.move(viewport.width/2, viewport.height*0.65);
    await page.mouse.wheel(0, 380);
    await page.waitForTimeout(200);
  }
  await entry.waitFor({state:'visible'});
  await flutterSettingsButton(page, /^(返回|Back)$/).click();
  await page.getByRole('button', { name: /^(首页|Home)$/, exact: true }).last().waitFor();
}

async function readFlutterSettingsUi(page) {
  await openFlutterPreferences(page);
  const textOf = name => flutterSettingsButton(page, name).innerText();
  const themeText = await textOf(/^外观模式(?:\s|$)/);
  const languageText = await textOf(/^语言(?:\s|$)/);
  const recordText = await textOf(/^记录偏好(?:\s|$)/);
  const theme = themeText.includes('亮色模式') ? 'light' : themeText.includes('暗色模式') ? 'dark'
    : themeText.includes('跟随系统') ? 'system' : null;
  const weight_unit = recordText.match(/\b(kg|lb|g)\b/)?.[1];
  const date_format = recordText.match(/YYYY-MM-DD|DD\/MM\/YYYY|MM\/DD\/YYYY/)?.[0];
  const language = languageText.includes('English') ? 'en' : languageText.includes('简体中文') ? 'zh-CN' : null;
  const show_system_logs = await page.getByRole('switch', { name: /显示系统日志/ }).isChecked();
  await flutterSettingsButton(page, /^媒体与附件(?:\s|$)/).click();
  const avatars = await textOf(/^头像\/封面大小(?:\s|$)/);
  const records = await textOf(/^记录\/相册附件(?:\s|$)/);
  const videos = await textOf(/^视频大小上限(?:\s|$)/);
  const size = (text, expression) => {
    const match = text.match(expression);
    if (!match) throw new Error(`Missing Flutter media size: ${text}`);
    return Number(match[1]);
  };
  const media = { max_avatar_size: size(avatars, /头像\s+(\d+)MB/),
    max_cover_size: size(avatars, /封面\s+(\d+)MB/),
    max_record_photo_size: size(records, /记录\s+(\d+)MB/),
    max_album_size: size(records, /相册\s+(\d+)MB/),
    max_video_size: size(videos, /(\d+)MB/),
    allow_video: await page.getByRole('switch', { name: /允许视频附件/ }).isChecked() };
  await leaveFlutterPreferences(page);
  return { weight_unit, date_format, theme, language, show_system_logs, media };
}

async function setFlutterSettingUi(page, field, value) {
  if (field === 'theme') return themeSettings(page, { flutter: true }).select(value);
  await openFlutterPreferences(page);
  let option;
  if (field === 'weight_unit' || field === 'date_format') {
    await flutterSettingsButton(page, /^记录偏好(?:\s|$)/).click();
    await flutterSettingsButton(page, field === 'weight_unit' ? /^体重单位(?:\s|$)/ : /^日期格式(?:\s|$)/).click();
    option = field === 'weight_unit' ? { g: '克 g', kg: '千克 kg', lb: '磅 lb' }[value] : value;
  } else if (field === 'language') {
    await flutterSettingsButton(page, /^语言(?:\s|$)/).click();
    option = value === 'en' ? 'English' : '简体中文';
  } else if (field === 'show_system_logs') {
    const control = page.getByRole('switch', { name: /显示系统日志/ });
    if (await control.isChecked() !== value) await control.click();
  } else {
    await flutterSettingsButton(page, /^媒体与附件(?:\s|$)/).click();
    if (field === 'media.allow_video') {
      const control = page.getByRole('switch', { name: /允许视频附件/ });
      if (await control.isChecked() !== value) await control.click();
    } else {
      const label = field === 'media.avatar_cover' ? /^头像\/封面大小(?:\s|$)/
        : field === 'media.record_album' ? /^记录\/相册附件(?:\s|$)/ : /^视频大小上限(?:\s|$)/;
      await flutterSettingsButton(page, label).click();
      option = `${value} MB`;
    }
  }
  if (option) {
    const control = page.getByRole('button', { name: option, exact: true }).last();
    await control.click();
    await control.waitFor({ state: 'hidden' });
  }
  await leaveFlutterPreferences(page);
}

async function syncFlutterSettingsUi(page) {
  const panel = await openFlutterCloudUi(page);
  const result = await waitForActionResponse(page, response => response.request().method() === 'GET'
    && response.url().endsWith('/settings'),
  () => panel.getByRole('button', { name: /手动同步/ }).click());
  if (!result.ok()) throw new Error(`Flutter settings refresh failed: ${result.status()}`);
  await panel.getByRole('button', { name: /手动同步/ }).waitFor();
  await flutterSettingsButton(page, /^(返回|Back)$/).click();
  await panel.waitFor({ state: 'hidden' });
  const preferences = flutterSettingsButton(page, /^个性化设置(?:\s|$)/);
  await preferences.waitFor();
  await flutterSettingsButton(page, /^(返回|Back)$/).click();
  await preferences.waitFor({ state: 'hidden' });
  await page.getByRole('button', { name: /^(首页|Home)$/, exact: true }).last().waitFor();
}

async function setWebSettingUi(page, field, value) {
  if (field === 'weight_unit' || field === 'date_format') {
    await page.getByTestId(field === 'weight_unit' ? 'settings-weight-unit' : 'settings-date-format').click();
    const text = field === 'weight_unit' ? new RegExp(`\\(${value}\\)$`) : value;
    await page.locator('.ant-select-dropdown:not(.ant-select-dropdown-hidden) .ant-select-item-option', { hasText: text }).click();
  } else if (field === 'language' || field === 'theme') {
    const labels = field === 'language' ? { en: 'English', 'zh-CN': '简体中文' }
      : { light: /^(浅色|Light)$/, dark: /^(深色|Dark)$/, system: /^(跟随系统|System)$/ };
    await page.getByTestId(`settings-${field}`).locator('.ant-segmented-item', { hasText: labels[value] }).click();
  } else if (typeof value === 'boolean') {
    const control = page.getByTestId(field === 'show_system_logs' ? 'settings-show-system-logs' : 'settings-media-allow_video');
    if ((await control.getAttribute('aria-checked') === 'true') !== value) await control.click();
  } else {
    await page.locator(`input#settings-media-${field.slice(6)}`).fill(String(value));
    await page.locator(`input#settings-media-${field.slice(6)}`).press('Tab');
  }
}

async function readWebSettingsUi(page) {
  const selected = async (name, labels) => {
    const text = (await page.getByTestId(`settings-${name}`).locator('.ant-segmented-item')
      .filter({ has: page.locator('input:checked') }).innerText()).trim();
    const value = Object.entries(labels).find(([, expression]) => expression.test(text))?.[0];
    if (!value) throw new Error(`Unknown selected Web ${name}: ${text}`);
    return value;
  };
  const unit = await page.getByTestId('settings-weight-unit').locator('.ant-select-selection-item').innerText();
  const media = {};
  for (const field of Object.keys(sharedSettingsDefaults.media)) {
    media[field] = field === 'allow_video'
      ? await page.getByTestId('settings-media-allow_video').getAttribute('aria-checked') === 'true'
      : Number(await page.locator(`input#settings-media-${field}`).inputValue());
  }
  return { weight_unit: unit.match(/\((kg|g|lb)\)/)?.[1],
    date_format: await page.getByTestId('settings-date-format').locator('.ant-select-selection-item').innerText(),
    theme: await selected('theme', { light: /^(浅色|Light)$/, dark: /^(深色|Dark)$/, system: /^(跟随系统|System)$/ }),
    language: await selected('language', { 'zh-CN': /^简体中文$/, en: /^English$/ }),
    show_system_logs: await page.getByTestId('settings-show-system-logs').getAttribute('aria-checked') === 'true', media };
}

async function assertSettingsJourney(browser, webClient, flutterClient, account, outputDir) {
  const web = webClient.page, flutter = flutterClient.page;
  let token = await web.evaluate(() => localStorage.getItem('access_token'));
  const flutterToken = await persistedFlutterToken(flutter);
  for (const [page, auth] of [[web, token], [flutter, flutterToken]]) {
    if (assertOk(await api(page, '/auth/me', { token: auth }), 'settings account').id !== account.id) {
      throw new Error('Settings clients do not share an authenticated account');
    }
  }
  const initial = assertOk(await api(web, '/settings', { token }), 'initial settings');
  const writes = [];
  let mediaUploads = 0;
  const runtimeErrors = [];
  const onRuntimeError = error => runtimeErrors.push(error.message);
  web.on('pageerror', onRuntimeError); flutter.on('pageerror', onRuntimeError);
  let complete = false;
  const observe = page => request => {
    if (request.method() === 'POST' && request.url().endsWith('/media/upload')) mediaUploads++;
    if (request.method() !== 'POST' || !request.url().endsWith('/sync/push')) return;
    for (const change of request.postDataJSON()?.changes || []) {
      if (change.entity_type === 'settings') writes.push({ client: page === web ? 'web' : 'flutter',
        field: change.entity_id, data: change.data, updated_at: change.updated_at });
    }
  };
  const webObserver = observe(web), flutterObserver = observe(flutter);
  web.on('request', webObserver); flutter.on('request', flutterObserver);
  const webValues = { weight_unit: 'kg', date_format: 'DD/MM/YYYY', theme: 'light', language: 'en',
    show_system_logs: false, media: { max_avatar_size: 3, max_cover_size: 10,
      max_record_photo_size: 3, max_album_size: 5, max_video_size: 100, allow_video: false } };
  const flatten = flattenSettings;
  assertNonDefaultSettings(webValues);
  try {
    await web.goto(`${vueUrl}/settings`, { waitUntil: 'networkidle' });
    for (const [field, value] of flatten(webValues)) {
      await setWebSettingUi(web, field, value);
      await waitForSettings(web, token, field.startsWith('media.')
        ? { media: { [field.slice(6)]: value } } : { [field]: value });
    }
    await syncFlutterSettingsUi(flutter);
    assertSettingsEqual(await readFlutterSettingsUi(flutter), webValues, 'Web to Flutter UI');
    await assertRenderedTheme(flutter, outputDir, 'settings-web-to-flutter-light', 'light', { flutter: true });
    await web.goto(`${vueUrl}/photos`, { waitUntil: 'networkidle' });
    const uploadsBefore = mediaUploads;
    await web.locator('input[type="file"]').setInputFiles(sampleVideo);
    await web.getByText('Video not supported with current settings', { exact: true }).last().waitFor();
    if (mediaUploads !== uploadsBefore) throw new Error('Disabled Web video was uploaded');
    await flutter.getByRole('button', { name: /^(相册|Photos)$/, exact: true }).last().click();
    await flutter.getByRole('button', { name: /^(添加到相册|上传照片)$/, exact: true }).click();
    await flutterAlbumSource(flutter).waitFor();
    if (await flutter.getByText('从相册选择视频', { exact: true }).count()
        || await flutter.getByText('录制视频', { exact: true }).count()) {
      throw new Error('Flutter album still exposes disabled video actions');
    }
    await flutter.screenshot({ path: join(outputDir, 'settings-flutter-disabled-video.png') });
    await flutter.getByRole('button', { name: /^(Dismiss|关闭)$/, exact: true }).click();
    await flutterAlbumSource(flutter).waitFor({ state: 'hidden' });
    await flutter.getByRole('button', { name: /^(首页|Home)$/, exact: true }).last().click();
    await web.goto(`${vueUrl}/settings`, { waitUntil: 'networkidle' });
    // Every field differs from its default here: fallback cannot fake recovery.
    await web.reload({ waitUntil: 'networkidle' });
    await flutter.reload({ waitUntil: 'domcontentloaded' });
    await enableFlutterSemantics(flutter);
    assertSettingsEqual(await readWebSettingsUi(web), webValues, 'non-default reloaded Web UI');
    assertSettingsEqual(await readFlutterSettingsUi(flutter), webValues, 'non-default reloaded Flutter UI');
    const documentMarker = crypto.randomUUID();
    for (const page of [web, flutter]) {
      await page.evaluate(marker => { window.__haypetSettingsReloginDocument = marker; }, documentMarker);
    }
    await web.getByRole('button', { name: /^(退出登录|Log Out)$/, exact: true }).click();
    await web.waitForURL(/\/login(?:\?|$)/);
    if (await web.evaluate(() => localStorage.getItem('access_token'))) throw new Error('Web logout retained its session');
    await web.locator('input[type="email"]').fill(account.email);
    await web.locator('#form_item_password').fill(account.password);
    await web.locator('button[type="submit"]').click();
    await web.waitForURL(/\/(home)?$/);
    token = await web.evaluate(() => localStorage.getItem('access_token'));
    if (assertOk(await api(web, '/auth/me', { token }), 'Web settings relogin').id !== account.id) {
      throw new Error('Web settings relogin changed accounts');
    }
    await web.locator('.d-settings-btn').click();
    await web.waitForURL(/\/settings$/);
    const panel = await openFlutterCloudUi(flutter);
    const autoSyncBeforeRelogin = await panel.getByRole('switch').isChecked();
    await flutterSettingsButton(flutter, /^账号已连接/).click();
    await flutter.getByRole('button', { name: '退出登录', exact: true }).last().click();
    await flutter.getByText('退出当前账号？', { exact: true }).waitFor();
    await flutter.getByRole('button', { name: '退出登录', exact: true }).last().click();
    // The three-mode contract deliberately returns to offline on logout.
    // First prove credentials are gone and offline controls are visible.
    await flutter.getByText('完整本机备份', {exact:false}).last().waitFor();
    if (await persistedFlutterToken(flutter)) {
      throw new Error('Flutter logout retained its session');
    }
    await flutter.screenshot({path:join(outputDir,'settings-flutter-after-logout-offline.png')});
    // Browse cloud collaboration, explicitly activate it through the same
    // production UI as first login, then authenticate the same account.
    await activateFlutterCloudPanel(flutter);
    const login = flutterSettingsButton(flutter, /^登录或注册/);
    await login.waitFor();
    await login.click();
    await submitFlutterCredentials(flutter, account.username, account.password, account.id);
    // Logout deliberately disables this device's auto-sync. Restore the user's
    // prior toggle via UI so later realtime scenarios keep their precondition.
    if (await panel.getByRole('switch').isChecked() !== autoSyncBeforeRelogin) {
      await panel.getByRole('switch').click();
    }
    await panel.getByRole('switch', { checked: autoSyncBeforeRelogin }).waitFor();
    await flutterSettingsButton(flutter, /^(返回|Back)$/).click();
    await panel.waitFor({ state: 'hidden' });
    const preferences = flutterSettingsButton(flutter, /^个性化设置(?:\s|$)/);
    await preferences.waitFor();
    await flutterSettingsButton(flutter, /^(返回|Back)$/).click();
    await preferences.waitFor({ state: 'hidden' });
    for (const page of [web, flutter]) {
      if (await page.evaluate(() => window.__haypetSettingsReloginDocument) !== documentMarker) {
        throw new Error('Settings logout/login was masked by a document reload');
      }
    }
    assertSettingsEqual(await readWebSettingsUi(web), webValues, 'same-context relogin Web UI');
    assertSettingsEqual(await readFlutterSettingsUi(flutter), webValues, 'same-context relogin Flutter UI');
    await assertRenderedTheme(web, outputDir, 'settings-same-context-relogin-web', webValues.theme);
    await assertRenderedTheme(flutter, outputDir, 'settings-same-context-relogin-flutter', webValues.theme, { flutter: true });
    await waitForSettings(web, token, webValues);
    const flutterValues = { weight_unit: 'lb', date_format: 'MM/DD/YYYY', theme: 'dark', language: 'zh-CN',
      show_system_logs: true, media: { max_avatar_size: 5, max_cover_size: 5,
        max_record_photo_size: 10, max_album_size: 10, max_video_size: 20, allow_video: true } };
    for (const [field, value] of [['weight_unit', 'lb'], ['date_format', 'MM/DD/YYYY'],
      ['theme', 'dark'], ['language', 'zh-CN'], ['show_system_logs', true], ['media.avatar_cover', 5],
      ['media.record_album', 10], ['media.max_video_size', 20], ['media.allow_video', true]]) {
      await setFlutterSettingUi(flutter, field, value);
    }
    await syncFlutterSettingsUi(flutter);
    await waitForSettings(web, token, flutterValues);
    await web.waitForFunction(() => document.querySelector('input#settings-media-max_video_size')?.value === '20');
    assertSettingsEqual(await readWebSettingsUi(web), flutterValues, 'Flutter to Web live UI');
    await assertRenderedTheme(web, outputDir, 'settings-flutter-to-web-dark', 'dark');

    await webClient.context.setOffline(true);
    await setWebSettingUi(web, 'date_format', 'DD/MM/YYYY');
    await setFlutterSettingUi(flutter, 'weight_unit', 'kg');
    await syncFlutterSettingsUi(flutter);
    await webClient.context.setOffline(false);
    const merged = { ...flutterValues, date_format: 'DD/MM/YYYY', weight_unit: 'kg' };
    await waitForSettings(web, token, merged);
    await syncFlutterSettingsUi(flutter);
    assertSettingsEqual(await readFlutterSettingsUi(flutter), merged, 'reconnected Flutter UI');
    assertSettingsEqual(await readWebSettingsUi(web), merged, 'reconnected Web UI');
    await web.reload({ waitUntil: 'networkidle' });
    await flutter.reload({ waitUntil: 'domcontentloaded' });
    await enableFlutterSemantics(flutter);
    assertSettingsEqual(await readFlutterSettingsUi(flutter), merged, 'reloaded Flutter UI');
    assertSettingsEqual(await readWebSettingsUi(web), merged, 'reloaded Web UI');

    const reloggedWeb = await openVueClient(browser, account.username, account.email, account.password);
    const reloggedFlutter = await openClient(browser, urlA);
    try {
      await loginFlutterUi(reloggedFlutter.page, account.username, account.password, account.id);
      await flutterSettingsButton(reloggedFlutter.page, /^(返回|Back)$/).click();
      await flutterSettingsButton(reloggedFlutter.page, /^(返回|Back)$/).click();
      await reloggedWeb.page.goto(`${vueUrl}/settings`, { waitUntil: 'networkidle' });
      assertSettingsEqual(await readWebSettingsUi(reloggedWeb.page), merged, 'relogin Web UI');
      assertSettingsEqual(await readFlutterSettingsUi(reloggedFlutter.page), merged, 'relogin Flutter UI');
      await assertRenderedTheme(reloggedWeb.page, outputDir, 'settings-fresh-login-web', merged.theme);
      await assertRenderedTheme(reloggedFlutter.page, outputDir, 'settings-fresh-login-flutter', merged.theme, { flutter: true });
    } finally {
      await reloggedWeb.context.close(); await reloggedFlutter.context.close();
    }
    const final = assertOk(await api(web, '/settings', { token }), 'settings final readback');
    assertSettingsEqual(final.settings, merged, 'settings final API');
    if (Object.keys(final.field_versions).length !== 11) throw new Error('Missing shared settings field revisions');
    for (const change of writes) {
      const leaves = flatten(change.data.settings);
      if (change.data.protocol_version !== 2 || leaves.length !== 1 || leaves[0][0] !== change.field) {
        throw new Error(`Non-leaf settings write from ${change.client}: ${change.field}`);
      }
    }
    for (const client of ['web', 'flutter']) {
      if (new Set(writes.filter(row => row.client === client).map(row => row.field)).size !== 11) {
        throw new Error(`Not all settings fields were edited through ${client} UI`);
      }
    }
    if (runtimeErrors.length) throw new Error(`Settings UI runtime errors: ${runtimeErrors.join('; ')}`);
    complete = true;
    return { userId: account.id, fields: Object.keys(final.field_versions), writes,
      initial: initial.settings, final, webToFlutter: true, flutterToWebWithoutReload: true,
      videoDisablingUi: true,
      offlineDifferentFieldMerge: true, refreshedAndRelogged: true,
      sameContextLogoutLogin: true, freshClientLogin: true,
      autoSyncRestoredThroughUi: true,
      nonDefaultPersistenceFields: flatten(webValues).map(([field]) => field),
      scope: 'Web and Flutter Web settings controls with authenticated API; not native offline/device UI' };
  } catch (error) {
    await web.screenshot({ path: join(outputDir, 'settings-failure-web.png') }).catch(() => {});
    await flutter.screenshot({ path: join(outputDir, 'settings-failure-flutter.png') }).catch(() => {});
    await writeFile(join(outputDir, 'settings-failure.json'), JSON.stringify({
      message: error.message, writes, runtimeErrors,
    }, null, 2));
    throw error;
  } finally {
    await webClient.context.setOffline(false);
    web.off('request', webObserver); flutter.off('request', flutterObserver);
    web.off('pageerror', onRuntimeError); flutter.off('pageerror', onRuntimeError);
    if (complete) {
      // The rest of the shared journey expects Chinese labels and grams.
      await web.goto(`${vueUrl}/settings`, { waitUntil: 'networkidle' });
      for (const [field, value] of flatten(initial.settings)) await setWebSettingUi(web, field, value);
      await waitForSettings(web, token, initial.settings);
      await syncFlutterSettingsUi(flutter);
    }
  }
}

async function assertVueReports(client, petName) {
  if (!client) return false;
  const errors = [];
  client.page.on('pageerror', (error) => errors.push({
    url: client.page.url(), message: error.message, stack: error.stack,
  }));
  const reports = [
    [`/reports/weight?scope=year&year=${reportYear}`, ['43', '品种基准']],
    [`/reports/expense?scope=year&year=${reportYear}`, ['98', '财务报告']],
    [`/reports/event?scope=year&year=${reportYear}`, ['网课真实验收', '事件']],
    [`/annual-report?year=${reportYear}`, [petName, String(reportYear)]],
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
  if (errors.length) {
    throw new Error(`Report page errors: ${JSON.stringify(errors)}`);
  }
  return true;
}

async function connectSyncSocket(page, token) {
  await page.evaluate(
    ({ wsBase, token }) => {
      window.__haypetSyncSocket?.close();
      window.__haypetSyncEvents = [];
      window.__haypetSyncCloseCode = null;
      const socket = new WebSocket(`${wsBase}?token=${encodeURIComponent(token)}`);
      window.__haypetSyncSocket = socket;
      socket.addEventListener('close', (event) => {
        if (window.__haypetSyncSocket === socket) window.__haypetSyncCloseCode = event.code;
      });
      socket.addEventListener('message', (event) => {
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
const runArtifactDir = process.env.HAYPET_UI_AUDIT_DIR || join('output', 'playwright', `journey-${Date.now()}`);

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
  let tokenA = register.access_token;
  const versionSeedDevice=assertOk(await api(clientA.page,'/devices',{
    method:'POST',token:tokenA,body:{name:'Flutter Web 预览',platform:'web',app_version:'flutter-preview',os_version:'QA legacy',device_model:'Web preview'}
  }),'seed obsolete Flutter Web device version');
  const vueClient = await openVueClient(
    browser,
    username,
    `${username}@example.com`,
    password,
  );

  let tokenB = await loginFlutterUi(clientB.page, username, password, register.user.id);
  await assertFlutterBuildIdentity(clientB.page,urlB,tokenB,versionSeedDevice,runArtifactDir);
  const vueUser = assertOk(await api(vueClient.page, '/auth/me', {
    token: await vueClient.page.evaluate(() => localStorage.getItem('access_token')),
  }), 'Vue authenticated account');
  if (vueUser.id !== register.user.id) throw new Error('Vue and Flutter account IDs differ');
  await connectSyncSocket(clientB.page, tokenB);

  tokenA = await loginFlutterUi(clientA.page, username, password, register.user.id);
  await assertFlutterAccountUi(clientA.page, tokenA);

  const pet = assertOk(
    await api(clientA.page, '/pets', {
      method: 'POST', token: tokenA,
      body: {
        name: '同步鸟', type: 'parrot', species: 'budgerigar',
        birth_date: '2024-04-12', contract_date: '2024-06-01', gender: 'male',
        personality_tags: ['聪明'], habit_tags: ['爱唱歌'],
        avatar_url: '/defaults/bird-avatar-green.svg',
      },
    }),
    'create real-account pet',
  );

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
              pet_id: pet.id,
              weight: 43,
              unit: 'g',
              date: now.toISOString(),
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
  const firstRecord = assertOk(await api(clientB.page, `/pets/${pet.id}/weights/browser-weight-1`, {
    token: tokenB,
  }), 'device B REST readback of pushed weight');
  if (firstRecord.weight !== 43 || firstRecord.pet_id !== pet.id) {
    throw new Error('Accepted push did not persist its business record');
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
              pet_id: pet.id,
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
  const editedRecord = assertOk(await api(vueClient.page, `/pets/${pet.id}/weights/browser-weight-1`, {
    token: await vueClient.page.evaluate(() => localStorage.getItem('access_token')),
  }), 'Vue-origin REST readback of pushed update');
  if (editedRecord.weight !== 44 || editedRecord.date !== firstRecord.date) {
    throw new Error('Pushed partial update lost the existing record fields');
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
  const deletedPush = assertOk(await api(clientB.page, '/sync/push', {
    method: 'POST', token: tokenB,
    body: { changes: [{ entity_type: 'weight', entity_id: 'browser-weight-1',
      action: 'delete', data: null, device_id: 'browser-b',
      updated_at: new Date(secondTime.getTime() + 500).toISOString() }] },
  }), 'delete protocol weight');
  if (deletedPush.results?.[0]?.status !== 'accepted') throw new Error('Pushed delete was not accepted');
  const deletedReadback = await api(clientA.page, `/pets/${pet.id}/weights/browser-weight-1`, { token: tokenA });
  if (deletedReadback.status !== 404) throw new Error('Pushed delete left a readable record');

  const protocolUploadResponse = await clientA.page.request.post(`${apiBase}/pets/${pet.id}/media/upload`, {
    headers: { authorization: `Bearer ${tokenA}` },
    multipart: { file: samplePng },
  });
  if (!protocolUploadResponse.ok()) throw new Error('Protocol photo fixture upload failed');
  const protocolMedia = await protocolUploadResponse.json();
  const payloadPush = assertOk(await api(clientA.page, '/sync/push', {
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
            pet_id: pet.id,
            name: '浏览器照片',
            url: protocolMedia.url,
            storage_key: protocolMedia.storage_key,
            metadata: {
              thumbnail_storage_key: protocolMedia.thumbnail_storage_key,
              thumbnail_url: protocolMedia.thumbnail_url,
            },
            size_bytes: protocolMedia.size_bytes,
            mime_type: protocolMedia.mime_type,
            type: 'image',
            tags: ['体重记录'],
          },
          device_id: 'browser-a',
          updated_at: new Date(secondTime.getTime() + 2000).toISOString(),
        },
      ],
    },
  }), 'settings/photo payload push');
  if (payloadPush.results.some(result => result.status !== 'accepted')) {
    throw new Error(`Payload projection was not accepted: ${JSON.stringify(payloadPush)}`);
  }
  const projectedPhoto = assertOk(await api(clientB.page, `/pets/${pet.id}/photos/browser-photo-1`, { token: tokenB }),
    'photo business-table readback');
  if (projectedPhoto.url !== protocolMedia.url || projectedPhoto.size_bytes !== protocolMedia.size_bytes) {
    throw new Error('Photo receipt did not match the persisted media catalog');
  }

  const payloadPull = assertOk(
    await api(clientB.page, `/sync/pull?cursor=${pullA.cursor}`, { token: tokenB }),
    'payload pull',
  );
  const types = payloadPull.changes.map((change) => change.entity_type);
  if (!types.includes('settings') || !types.includes('photo')) {
    throw new Error(`Payload pull missing settings/photo: ${JSON.stringify(payloadPull)}`);
  }
  assertOk(await api(clientA.page, `/pets/${pet.id}/photos/browser-photo-1`, {
    method: 'DELETE', token: tokenA,
  }), 'remove the protocol-only photo before storage accounting');

  const monthStart = `${reportYear}-${String(new Date().getMonth() + 1).padStart(2, '0')}-01`;
  for (const [weight, date] of [[42, `${monthStart}T08:00:00`], [42.5, `${monthStart}T08:01:00`], [43, `${monthStart}T08:02:00`]]) {
    assertOk(
      await api(clientA.page, `/pets/${pet.id}/weights`, {
        method: 'POST', token: tokenA, body: { weight, unit: 'g', date },
      }),
      'create report weight',
    );
  }
  for (const [amount, category, date] of [[98, 'food', monthStart], [128, 'medical', monthStart]]) {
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
      body: { record_type: 'checkin', description: '网课真实验收', date: `${monthStart}T08:00:00Z` },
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

  let browserPlaybackVerified = false;
  if (vueClient) {
    await vueClient.page.goto(`${vueUrl}/online-lessons`, { waitUntil: 'networkidle' });
    await vueClient.page.locator('.audio-card').filter({ hasText: media.name }).click();
    await vueClient.page.getByLabel('循环次数', { exact: true }).fill('1');
    await vueClient.page.waitForFunction(() => {
      const audio = document.querySelector('audio');
      return audio instanceof HTMLAudioElement && audio.readyState >= HTMLMediaElement.HAVE_METADATA;
    }, { timeout: 30000 });
    const audioSource = await vueClient.page.locator('audio').getAttribute('src');
    if (!audioSource || !audioSource.includes('/uploads/')) {
      throw new Error(`Audio source was not resolved to backend media: ${audioSource}`);
    }
    const response = await waitForActionResponse(vueClient.page, response =>
      response.request().method() === 'POST' && response.url().endsWith(`/pets/${pet.id}/events`),
    () => vueClient.page.getByRole('button', { name: '开始播放', exact: true }).click());
    const event = await response.json();
    const metadata = typeof event.metadata === 'string' ? JSON.parse(event.metadata) : event.metadata;
    if (!response.ok() || metadata?.completed !== true || metadata?.loop_count !== 1) {
      throw new Error(`Audio playback did not persist completion: ${JSON.stringify(event)}`);
    }
    browserPlaybackVerified = true;
  }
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
  // The protocol photo and its thumbnail were deleted. Only the audio remains.
  const expectedMediaBytes = uploaded.size_bytes;
  if (petStorage.media_bytes !== expectedMediaBytes || petStorage.media_file_count !== 1
      || petStorage.media_count !== 1 || !petStorage.measurement_complete || petStorage.record_count < 1) {
    throw new Error(`Pet storage mismatch: ${JSON.stringify(petStorage)}`);
  }
  const accountStorage = assertOk(
    await api(clientB.page, '/storage/me', { token: tokenB }),
    'account storage stats',
  );
  if (accountStorage.pet_count !== 1 || accountStorage.media_bytes !== expectedMediaBytes || accountStorage.media_file_count !== 1
      || !accountStorage.measurement_complete || accountStorage.total_bytes < expectedMediaBytes) {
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
  if (!adminRow || adminRow.media_bytes !== expectedMediaBytes) {
    throw new Error(`Admin storage missing account: ${JSON.stringify(adminStorage)}`);
  }
  const reportUiVerified = await assertVueReports(vueClient, pet.name);
  const auditDir = process.env.HAYPET_UI_AUDIT_DIR || join('output', 'playwright', username);
  const formJourney = await assertRecordForms(vueClient, clientB.page, tokenB, pet, auditDir);
  await writeFile(join(auditDir, 'form-journey.json'), JSON.stringify({
    recordedAt: new Date().toISOString(), backendOrigin: new URL(apiBase).origin,
    accountClass: 'ephemeral-real', userId: register.user.id, ...formJourney,
  }, null, 2));
  const settingsJourney = await assertSettingsJourney(browser, vueClient, clientB, {
    id: register.user.id, username, email: register.user.email, password,
  }, auditDir);
  // The settings journey now logs out and authenticates this same client again.
  tokenB = await persistedFlutterToken(clientB.page);
  await writeFile(join(auditDir, 'settings-journey.json'), JSON.stringify({
    recordedAt: new Date().toISOString(), backendOrigin: new URL(apiBase).origin,
    accountClass: 'ephemeral-real', ...settingsJourney,
  }, null, 2));
  const profileMediaJourney = await assertProfileMediaJourney(browser, vueClient, {
    id: register.user.id, username, email: register.user.email, password,
  }, pet, auditDir);
  await writeFile(join(auditDir, 'profile-media-journey.json'), JSON.stringify({
    recordedAt: new Date().toISOString(), backendOrigin: new URL(apiBase).origin,
    accountClass: 'ephemeral-real', ...profileMediaJourney,
  }, null, 2));
  const petDeletionJourney = await assertPetDeletionJourney(
    vueClient, clientB.page, tokenB, register.user.id, pet, auditDir,
  );
  await writeFile(join(auditDir, 'pet-deletion-journey.json'), JSON.stringify({
    recordedAt: new Date().toISOString(), backendOrigin: new URL(apiBase).origin,
    accountClass: 'ephemeral-real', ...petDeletionJourney,
  }, null, 2));
  const flutterTabAudit = await (await import('./audit-web-pages.mjs')).auditFlutterTabs(
    clientB.page, auditDir, enableFlutterSemantics, '46.1 g',
  );
  const pageAudit = vueClient
    ? await (await import('./audit-web-pages.mjs')).auditWebPages(
        vueClient, vueUrl, auditDir, register.user,
      )
    : null;
  const memberPasswordJourney = await assertMemberPasswordJourney(browser, {
    id: register.user.id, username, email: register.user.email, password,
  }, pet.name, auditDir, { vue: vueClient, flutter: clientB });
  await writeFile(join(auditDir, 'member-password-journey.json'), JSON.stringify({
    recordedAt: new Date().toISOString(), backendOrigin: new URL(apiBase).origin,
    accountClass: 'ephemeral-real', ...memberPasswordJourney,
  }, null, 2));

  const summary = {
        ok: true,
        recordedAt: new Date().toISOString(),
        backendOrigin: new URL(apiBase).origin,
        accountClass: 'ephemeral-real',
        userId: register.user.id,
        flutterLoginUiVerified: true,
        formJourney,
        settingsJourney,
        profileMediaJourney,
        petDeletionJourney,
        memberPasswordJourney,
        username,
        firstCursor: pullB.cursor,
        secondCursor: pullA.cursor,
        websocketEvents: websocketEventCount,
        payloadTypes: types,
        recordProjectionProtocol: {
          entityType: 'weight', petId: pet.id, createReadback: firstRecord.weight,
          updateReadback: editedRecord.weight, deleteStatus: deletedReadback.status,
          scope: 'authenticated push/pull plus REST readback, not native offline UI',
        },
        onlineLessonEvents: eventsOnB.length,
        mediaBytes: petStorage.media_bytes,
        accountBytes: accountStorage.total_bytes,
        vueUiVerified: Boolean(vueClient),
        reportUiVerified,
        browserPlaybackVerified,
        pageAudit,
        flutterTabAudit,
        aiStreamMode: aiMeta?.mode,
        notCovered: ['native devices', 'external AI', 'all CRUD/relogin/permission/animation states'],
      };
  await writeFile(join(auditDir, 'journey-summary.json'), JSON.stringify(summary, null, 2));
  console.log(JSON.stringify(summary, null, 2));

  await clientA.context.close();
  await clientB.context.close();
  await vueClient?.context.close();
} catch (error) {
  console.error('[journey] failed:', error.message);
  await mkdir(runArtifactDir, { recursive: true });
  const pages = browser.contexts().flatMap(context => context.pages());
  const snapshots = [];
  for (const [index, page] of pages.entries()) {
    const snapshot = await page.evaluate(() => ({
      url: location.origin + location.pathname,
      text: document.body.innerText.slice(0, 10000),
      labels: [...document.querySelectorAll('flt-semantics')].map(node =>
        ({ role: node.getAttribute('role'), label: node.getAttribute('aria-label'), text: node.textContent?.slice(0, 200) })),
    })).catch(() => ({ unavailable: true }));
    snapshots.push(snapshot);
    await page.screenshot({ path: join(runArtifactDir, `failure-${index}.png`) }).catch(() => {});
  }
  await writeFile(join(runArtifactDir, 'failure.json'), JSON.stringify({
    recordedAt: new Date().toISOString(), message: error.message, snapshots,
  }, null, 2)).catch(cause => console.error('[journey] failure evidence could not be saved:', cause.code));
  throw error;
} finally {
  await browser.close();
}
