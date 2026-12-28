// Script-owner regression for audit-web-pages.mjs. Node only: no SDK, server,
// backend account or browser. These doubles do not prove real UI/PNG decoding.
import assert from 'node:assert/strict';
import { test } from 'node:test';
import { mkdtemp, readFile, rm, writeFile } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join } from 'node:path';
import { runInNewContext } from 'node:vm';
import { auditFlutterTabs, auditWebPages, themeSettings, assertRenderedTheme,
  measureThemeScreenshot, assertThemePixels } from '../audit-web-pages.mjs';

const labels = { light: '亮色模式', dark: '暗色模式', system: '跟随系统' };
const webLabels = { light: '浅色', dark: '深色', system: '跟随系统' };

function decodePixels(fn, input) {
  // Exercise the production decoder's region and RGBA loop. Image/canvas are
  // explicit in-memory doubles; the real browser must verify PNG decoding.
  let decoded;
  class Image {
    async decode() {
      decoded = JSON.parse(Buffer.from(this.src.split(',')[1], 'base64'));
      if (decoded.decodeError) throw new Error('PNG decode failed');
      this.width = decoded.width; this.height = decoded.height;
    }
  }
  const context = {
    drawImage() {},
    getImageData(x, y, width, height) {
      const pixels = new Uint8ClampedArray(width * height * 4);
      for (let i = 0; i < width * height; i++) {
        const contrast = !decoded.blank && (i + x + y) % 10 === 0;
        const light = decoded.theme === 'light';
        const color = light ? (contrast ? [45, 45, 45] : [255, 253, 251])
          : (contrast ? [240, 237, 230] : [29, 24, 20]);
        pixels.set([...color, decoded.transparent ? 0 : 255], i * 4);
      }
      return { data: pixels };
    },
  };
  return runInNewContext(`(${fn})(input)`, {
    input, Image, document: { createElement: () => ({ getContext: () => context }) },
  });
}

function matches(node, selector) {
  if (selector === 'flt-semantics[role="button"]') return node.role === 'button';
  if (selector === 'flt-semantics') return node.tag === 'flt-semantics';
  if (selector === 'input[type="radio"]') return node.tag === 'input';
  if (selector === 'input[type="radio"]:checked') return node.tag === 'input' && node.checked;
  if (selector.startsWith('.')) return node.classes?.includes(selector.slice(1));
  return node.tag === selector;
}

class Locator {
  constructor(page, resolve) { this.page = page; this.resolve = resolve; }
  first() { return new Locator(this.page, () => this.resolve().slice(0, 1)); }
  last() { return new Locator(this.page, () => this.resolve().slice(-1)); }
  filter({ hasText, has } = {}) {
    return new Locator(this.page, () => this.resolve().filter(node =>
      (!hasText || hasText.test(node.text)) && (!has || has.resolve().length)));
  }
  locator(selector) {
    return new Locator(this.page, () => this.resolve().flatMap(node => node.children || [])
      .filter(node => matches(node, selector)));
  }
  one() {
    const nodes = this.resolve();
    assert.equal(nodes.length, 1, 'real control must resolve uniquely');
    return nodes[0];
  }
  async click() { this.page.trace.push(['click', this.one().text]); this.one().click(); }
  async waitFor({ state = 'visible' } = {}) {
    assert.equal(this.resolve().length > 0, state !== 'hidden', `control ${state}`);
  }
  async count() { return this.resolve().length; }
  async isVisible() { return this.resolve().length > 0; }
  async textContent() {
    const node = this.one();
    if (node.text.startsWith('外观模式')) this.page.trace.push(['selection', this.page.mode, this.page.viewport.width]);
    return node.text;
  }
  async isChecked() {
    const node = this.one();
    this.page.trace.push(['radio', node.mode, node.checked, this.page.viewport.width]);
    return node.checked;
  }
  async boundingBox() { return this.one().bounds; }
}

class Page {
  constructor({ flutter = true, original = 'system', ignoreSave, reloadTheme, paintTheme,
    screenshotError, bootError, restoreError, tabLanguage = 'zh' } = {}) {
    Object.assign(this, { flutter, mode: original, saved: original, ignoreSave, reloadTheme,
      paintTheme, screenshotError, bootError, restoreError, tabLanguage });
    this.original = original;
    this.viewport = { width: 626, height: 882 };
    this.location = 'http://audit.test/home';
    this.screen = 'tabs';
    this.trace = [];
    this.events = new Map();
    this.account = Object.freeze({ userId: 'isolated-script-test', token: 'not-a-real-token' });
    this.nonThemeSettings = Object.freeze({ language: 'zh-CN', weightUnit: 'g', showSystemLogs: true,
      media: Object.freeze({ maxVideoSize: 100 }) });
    this.keyboard = { press: async key => {
      assert.equal(key, 'Escape');
      assert.equal(this.screen, 'appearance');
      this.trace.push(['dismiss']); this.screen = 'settings';
    } };
  }
  on(name, callback) { this.events.set(name, callback); }
  off(name) { this.events.delete(name); }
  url() { return this.location; }
  viewportSize() { return { ...this.viewport }; }
  async setViewportSize(viewport) { this.viewport = { ...viewport }; }
  async waitForTimeout() {}
  async waitForSelector() { if (this.bootError) throw new Error('Flutter boot unavailable'); }
  async emulateMedia() { throw new Error('Theme must not use media emulation'); }
  async reload() {
    this.screen = 'tabs';
    this.mode = this.reloadTheme?.(this) || this.saved;
    this.trace.push(['reload', this.mode, this.viewport.width]);
    this.onReload?.(this);
  }
  async goto(url) {
    this.location = url.endsWith('/settings/members') ? 'http://audit.test/settings' : url;
    this.mode = this.reloadTheme?.(this) || this.saved;
    this.screen = this.location.endsWith('/settings') ? 'settings' : 'tabs';
    this.trace.push(['goto', new URL(this.location).pathname, this.mode, this.viewport.width]);
  }
  choose(mode) {
    if (this.restoreError && mode === this.original && this.trace.some(item => item[1] === labels.dark)) {
      throw new Error('Original theme restore refused');
    }
    if (!this.ignoreSave?.(mode, this)) this.mode = this.saved = mode;
    this.screen = 'settings';
  }
  nodes() {
    const button = (text, click, bounds) => ({ text, click, bounds, role: 'button', tag: 'flt-semantics' });
    if (this.flutter) {
      if (this.screen === 'settings') return [
        button(`个性化设置\n${labels[this.mode]} · 克 · 照片 10MB`, () => { this.screen = 'appearance'; }),
        button('返回', () => { this.screen = 'tabs'; }),
      ];
      if (this.screen === 'appearance') return [
        button(`外观模式\n${labels[this.mode]}`, () => { this.screen = 'options'; }),
        button('关闭个性化设置', () => { this.trace.push(['dismiss']); this.screen = 'settings'; }),
        button('显示系统日志', () => { throw new Error('Non-theme field must not be touched'); }),
      ];
      if (this.screen === 'options') return Object.entries(labels).map(([mode, text]) =>
        button(text, () => this.choose(mode)));
      return [button('设置', () => { this.screen = 'settings'; }),
        ...(this.tabLanguage === 'en' ? ['Home', 'Details', 'Insights', 'Photos']
          : ['首页', '明细', '洞察', '相册']).map((text, index) => button(text, () => {}, {
          x: 16 + index * (this.viewport.width - 32) / 5, y: this.viewport.height - 76,
          width: (this.viewport.width - 32) / 5, height: 68,
        })),
        ...(this.tabLanguage === 'en' ? [] : [button('语音训练 / 网课', () => {})]),
        { text: '46.1 g 最新', tag: 'flt-semantics' }];
    }
    const options = Object.entries(webLabels).map(([mode, text]) => ({
      text, classes: ['ant-segmented-item'], click: () => this.choose(mode),
      children: [{ tag: 'input', mode, checked: mode === this.mode }],
    }));
    return [{ tag: 'main', text: 'Test page' },
      { text: '', classes: ['app-header'], bounds: { x: 0, y: 0, width: this.viewport.width, height: 60 } },
      ...(this.screen === 'settings' ? [{ text: '主题', classes: ['appearance-item'], children: options }] : [])];
  }
  locator(selector, options) {
    return new Locator(this, () => this.nodes().filter(node => matches(node, selector))).filter(options);
  }
  getByRole(role, { name, exact }) {
    assert.equal(exact, true);
    return new Locator(this, () => this.nodes().filter(node => node.role === role
      && (name instanceof RegExp ? name.test(node.text) : node.text === name)));
  }
  getByText(pattern) {
    return new Locator(this, () => this.nodes().filter(node => pattern.test(node.text)));
  }
  async screenshot({ path }) {
    if (this.screenshotError?.(path)) throw new Error('Screenshot unavailable');
    const bytes = Buffer.from(JSON.stringify({ ...this.viewport,
      theme: this.paintTheme?.(this) || (this.mode === 'system' ? 'dark' : this.mode) }));
    await writeFile(path, bytes);
    return bytes;
  }
  async evaluate(fn, input) {
    if (fn === measureThemeScreenshot) return decodePixels(fn, input);
    const page = this;
    return runInNewContext(`(${fn})(input)`, {
      input, matchMedia: () => ({ matches: true }),
      localStorage: new Proxy({}, { get() { throw new Error('No storage access in theme UI'); } }),
      location: { pathname: new URL(page.location).pathname },
      document: {
        documentElement: { scrollWidth: page.viewport.width, clientWidth: page.viewport.width,
          classList: { contains: () => page.mode !== 'light' } },
        body: { innerText: 'Test page content' },
        querySelector: () => ({ innerText: 'Test page content' }), querySelectorAll: () => [],
      },
    });
  }
}

async function output(t) {
  const path = await mkdtemp(join(tmpdir(), 'haypet-theme-audit-'));
  t.after(() => rm(path, { recursive: true, force: true }));
  return path;
}
const json = async (path, name) => JSON.parse(await readFile(join(path, name), 'utf8'));

test('Flutter theme navigation and render region support English tab labels', async t => {
  const page = new Page({ tabLanguage: 'en' });
  const settings = themeSettings(page, { flutter: true });
  assert.equal((await settings.select('light')).mode, 'light');
  await assertRenderedTheme(page, await output(t), 'english-light', 'light', { flutter: true });
});

test('Flutter controls click real options, reopen selected value, preserve other fields and support system', async () => {
  const page = new Page();
  const settings = themeSettings(page, { flutter: true });
  const before = JSON.stringify([page.account, page.nonThemeSettings]);
  assert.equal((await settings.read()).mode, 'system');
  for (const mode of ['light', 'dark', 'system']) {
    assert.equal((await settings.select(mode)).mode, mode);
    assert.equal((await settings.assert(mode)).mode, mode);
    assert.ok(page.trace.some(item => item[0] === 'click' && item[1] === labels[mode]));
  }
  assert.equal(JSON.stringify([page.account, page.nonThemeSettings]), before);
  assert.equal(page.screen, 'tabs');
  page.screen = 'settings';
  assert.equal((await settings.read()).mode, 'system');
});

test('selection assertions reject a Flutter save that did not take effect', async () => {
  const page = new Page({ original: 'dark', ignoreSave: () => true });
  await assert.rejects(themeSettings(page, { flutter: true }).select('light'), /Selected theme is dark/);
  assert.equal(page.saved, 'dark');
});

test('Web shares the settings control helper and checks the selected radio without storage', async () => {
  const page = new Page({ flutter: false });
  const settings = themeSettings(page, { baseUrl: 'http://audit.test' });
  for (const mode of ['light', 'dark', 'system']) assert.equal((await settings.select(mode)).mode, mode);
  page.ignoreSave = () => true;
  await assert.rejects(settings.select('light'), /control attached/);
  assert.equal(page.nonThemeSettings.weightUnit, 'g');
});

test('pixel decoder and fixed brightness gate run at every Flutter viewport', async () => {
  for (const width of [375, 390, 626]) {
    for (const theme of ['light', 'dark']) {
      const viewport = { width, height: 882 };
      const pixels = await decodePixels(measureThemeScreenshot, {
        viewport, data: Buffer.from(JSON.stringify({ ...viewport, theme })).toString('base64'),
        region: { x: 16, y: 806, width: width - 32, height: 68 },
      });
      assertThemePixels(pixels, theme);
      assert.throws(() => assertThemePixels(pixels, theme === 'light' ? 'dark' : 'light'), /Rendered theme/);
    }
  }
});

test('blank, transparent, undersized, ambiguous and clipped pixel evidence fails closed', async () => {
  const viewport = { width: 375, height: 882 };
  const input = { viewport, region: { x: 16, y: 806, width: 343, height: 68 } };
  for (const variant of [{ blank: true }, { transparent: true }]) {
    const pixels = await decodePixels(measureThemeScreenshot, { ...input,
      data: Buffer.from(JSON.stringify({ ...viewport, theme: 'dark', ...variant })).toString('base64') });
    assert.throws(() => assertThemePixels(pixels, 'dark'), /Rendered theme/);
  }
  for (const variant of [{ total: 999 }, { total: NaN }, { darkRatio: 0.64 }, { lightRatio: 0.16 }, { opaqueRatio: NaN }]) {
    assert.throws(() => assertThemePixels({ total: 2000, opaqueRatio: 1, darkRatio: 0.9,
      lightRatio: 0.1, ...variant }, 'dark'), /Rendered theme/);
  }
  await assert.rejects(decodePixels(measureThemeScreenshot, { ...input,
    region: { x: 0, y: 900, width: 20, height: 20 },
    data: Buffer.from(JSON.stringify({ ...viewport, theme: 'dark' })).toString('base64') }), /clipped/);
});

test('Flutter audit validates all 30 tab states and reloads, restoring original system through UI', async t => {
  const dir = await output(t);
  const page = new Page();
  const before = JSON.stringify([page.account, page.nonThemeSettings]);
  const result = await auditFlutterTabs(page, dir, async () => {}, '46.1 g');
  assert.equal(result.pageStates, 30);
  const states = await json(dir, 'flutter-results.json');
  assert.ok(states.every(state => state.render.expectedTheme === state.theme && !state.errors.length && state.screenshot));
  const { themeChecks } = await json(dir, 'flutter-theme-results.json');
  assert.equal(themeChecks.filter(step => step.step.endsWith('-reload')).length, 6);
  assert.equal(themeChecks.at(-1).selection.mode, 'system');
  assert.equal(themeChecks.at(-1).render.expectedTheme, 'dark');
  assert.equal(page.saved, 'system');
  assert.equal(JSON.stringify([page.account, page.nonThemeSettings]), before);
  assert.equal(page.events.size, 0);
});

test('reload regression invalidates all tabs at that viewport without silently reselecting', async t => {
  const dir = await output(t);
  const page = new Page({ original: 'dark', reloadTheme: p => p.saved === 'light' && p.viewport.width === 390 ? 'dark' : null });
  await assert.rejects(auditFlutterTabs(page, dir, async () => {}), /Selected theme is dark/);
  const states = await json(dir, 'flutter-results.json');
  assert.equal(states.length, 30);
  assert.ok(states.filter(state => state.theme === 'light' && state.width === 390)
    .every(state => state.errors.some(error => /Selected theme/.test(error)) && state.screenshot));
  assert.equal(page.trace.filter(item => item[0] === 'click' && item[1] === labels.light).length, 1);
  assert.equal(page.saved, 'dark');
});

test('selected light with dark paint fails at 375/390/626 and retains screenshot metrics', async t => {
  const dir = await output(t);
  const page = new Page({ original: 'dark', paintTheme: () => 'dark' });
  await assert.rejects(auditFlutterTabs(page, dir, async () => {}), /Rendered theme is not light/);
  const states = await json(dir, 'flutter-results.json');
  for (const width of [375, 390, 626]) {
    const light = states.filter(state => state.theme === 'light' && state.width === width);
    assert.equal(light.length, 5);
    assert.ok(light.every(state => state.render.darkRatio > 0.8 && state.errors.length && state.screenshot));
  }
  assert.equal(page.saved, 'dark');
});

test('bootstrap failure saves evidence and does not mutate unknown original theme', async t => {
  const dir = await output(t);
  const page = new Page({ bootError: true });
  await assert.rejects(auditFlutterTabs(page, dir, async () => {}), /Flutter boot unavailable/);
  const report = await json(dir, 'flutter-theme-results.json');
  assert.equal(report.themeChecks[0].screenshot, 'flutter-audit-setup.png');
  assert.equal(page.saved, 'system');
});

test('runtime failures during setup cannot disappear when per-tab errors are reset', async t => {
  const dir = await output(t);
  const page = new Page();
  page.onReload = p => {
    if (p.trace.filter(item => item[0] === 'reload').length === 1) {
      p.events.get('pageerror')(new Error('Runtime failure during initial reload'));
    }
  };
  await assert.rejects(auditFlutterTabs(page, dir, async () => {}), /Runtime failure during initial reload/);
  const report = await json(dir, 'flutter-theme-results.json');
  assert.deepEqual(report.runtimeErrors, ['Runtime failure during initial reload']);
  assert.equal(page.saved, 'system');
});

test('screenshot and restore failures remain explicit failures with JSON evidence', async t => {
  const dir = await output(t);
  const page = new Page({ screenshotError: path => path.endsWith('flutter-light-375-0.png'), restoreError: true });
  await assert.rejects(auditFlutterTabs(page, dir, async () => {}), /Screenshot unavailable/);
  const report = await json(dir, 'flutter-theme-results.json');
  assert.ok(report.themeChecks.at(-1).errors.some(error => /restore refused/.test(error)));
  assert.ok(report.themeChecks.at(-1).screenshot);
});

test('Web audit covers all routes, including 626, then restores original UI option and location', async t => {
  const dir = await output(t);
  const page = new Page({ flutter: false });
  const result = await auditWebPages({ page }, 'http://audit.test', dir, { is_admin: false });
  assert.equal(result.pageStates, 128);
  assert.equal(result.permissionRedirectStates, 8);
  const states = await json(dir, 'results.json');
  assert.equal(states.filter(state => state.width === 626).length, 32);
  assert.ok(states.every(state => state.themeEvidence.render.expectedTheme === state.theme && !state.errors.length));
  assert.equal(page.saved, 'system');
  assert.equal(page.url(), 'http://audit.test/home');
});

test('Web DOM theme class cannot mask opposite rendered pixels after route reload', async t => {
  const dir = await output(t);
  const page = new Page({ flutter: false, original: 'dark', paintTheme: p => p.location.endsWith('/photos') ? 'dark' : null });
  await assert.rejects(auditWebPages({ page }, 'http://audit.test', dir, { is_admin: false }), /Rendered theme is not light/);
  const states = await json(dir, 'results.json');
  assert.ok(states.filter(state => state.theme === 'light' && state.route === 'photos')
    .every(state => state.layout.theme === 'light' && state.themeEvidence.render.darkRatio > 0.8 && state.errors.length));
});

test('journey render helper supports system and persists mismatch evidence before throwing', async t => {
  const dir = await output(t);
  const page = new Page();
  assert.equal((await assertRenderedTheme(page, dir, 'system', 'system', { flutter: true })).render.expectedTheme, 'dark');
  await assert.rejects(assertRenderedTheme(page, dir, 'mismatch', 'light', { flutter: true }), error => {
    assert.ok(error.evidence.render.darkRatio > 0.8);
    return /Theme render assertion failed/.test(error.message);
  });
  assert.ok((await json(dir, 'mismatch.json')).errors.length);
  await assert.rejects(assertRenderedTheme(page, dir, 'invalid', undefined), /Unsupported theme/);
});
