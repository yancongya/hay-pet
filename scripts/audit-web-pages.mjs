import { mkdir, writeFile } from 'node:fs/promises';
import { join } from 'node:path';

const flutterThemeLabels = { light: '亮色模式', dark: '暗色模式', system: '跟随系统' };
const webThemeLabels = { light: /^(浅色|Light)$/, dark: /^(深色|Dark)$/, system: /^(跟随系统|System)$/ };
const flutterButton = (page, name) => page.locator('flt-semantics[role="button"]', { hasText: name }).last();

async function readyFlutter(page, enableSemantics) {
  await page.reload({ waitUntil: 'domcontentloaded' });
  await page.waitForSelector('flutter-view', { state: 'attached', timeout: 120000 });
  await enableSemantics(page);
  await page.getByRole('button', { name: /^(首页|Home)$/, exact: true }).last().waitFor({
    state: 'visible', timeout: 120000,
  });
}

function requireTheme(actual, expected) {
  if (actual !== expected) throw new Error(`Selected theme is ${actual}; expected ${expected}`);
}

// Only settings controls mutate theme. No storage/API writes, auth reseeding,
// media emulation, or replacement of the account's other settings.
export function themeSettings(page, { flutter = false, baseUrl } = {}) {
  async function flutterSelection(target) {
    const preferences = flutterButton(page, /^个性化设置(?:\s|$)/);
    if (!(await preferences.isVisible())) await flutterButton(page, /^设置$/).click();
    await preferences.click();
    const appearance = flutterButton(page, /^外观模式(?:\s|$)/);
    await appearance.waitFor({ state: 'visible' });
    if (target !== undefined) {
      await appearance.click();
      const option = flutterButton(page, new RegExp(`^${flutterThemeLabels[target]}$`));
      await option.click();
      await option.waitFor({ state: 'hidden' });
      // Reopen: the sheet's initial value cannot prove that the save succeeded.
      await preferences.click();
      await appearance.waitFor({ state: 'visible' });
    }
    const text = (await appearance.textContent()).trim();
    const selected = Object.entries(flutterThemeLabels).filter(([, label]) =>
      new RegExp(`^外观模式\\s+${label}$`).test(text));
    if (selected.length !== 1) throw new Error(`Unknown Flutter theme selection: ${text}`);
    const mode = selected[0][0];
    if (target !== undefined) requireTheme(mode, target);
    // Use the visible close control; Escape can leave a focused Web sheet open.
    await page.getByRole('button', { name: '关闭个性化设置', exact: true }).click();
    await appearance.waitFor({ state: 'hidden' });
    await flutterButton(page, /^(返回|Back)$/).click();
    await page.getByRole('button', { name: /^(首页|Home)$/, exact: true }).last().waitFor({ state: 'visible' });
    return { mode, source: 'reopened-appearance-current-option', text };
  }

  async function webSelection(target) {
    await page.goto(`${baseUrl}/settings`, { waitUntil: 'networkidle' });
    const options = page.locator('.appearance-item').filter({
      has: page.getByText(/^(主题|Theme)$/, { exact: true }),
    }).locator('.ant-segmented-item');
    await options.first().waitFor({ state: 'visible' });
    if (target !== undefined) {
      const option = options.filter({ hasText: webThemeLabels[target] });
      await option.click();
      await option.locator('input[type="radio"]:checked').waitFor({ state: 'attached' });
    }
    const selected = [];
    for (const [mode, label] of Object.entries(webThemeLabels)) {
      const option = options.filter({ hasText: label });
      if (await option.locator('input[type="radio"]').isChecked()) selected.push(mode);
    }
    if (selected.length !== 1) throw new Error(`Ambiguous Web theme selection: ${selected.join(',')}`);
    const mode = selected[0];
    if (target !== undefined) requireTheme(mode, target);
    return { mode, source: 'settings-checked-radio' };
  }

  const selection = flutter ? flutterSelection : webSelection;
  return {
    read: () => selection(),
    select: mode => {
      if (!Object.hasOwn(flutterThemeLabels, mode)) throw new Error(`Unsupported theme ${mode}`);
      return selection(mode);
    },
    assert: async mode => {
      const selected = await selection();
      requireTheme(selected.mode, mode);
      return selected;
    },
  };
}

// Executed in the browser against PNG bytes, not DOM theme names or storage.
// Exported for the script's executable pixel-decoder regression tests.
export async function openFlutterLesson(page) {
  await page.getByRole('button', { name: '首页', exact: true }).last().click();
  await page.getByRole('button', { name: /^语音训练 \/ 网课/, exact: true }).first().click();
}

export async function measureThemeScreenshot({ data, region, viewport }) {
  const image = new Image();
  image.src = `data:image/png;base64,${data}`;
  await image.decode();
  if (image.width !== viewport.width || image.height !== viewport.height) {
    throw new Error(`Unexpected screenshot size ${image.width}x${image.height}`);
  }
  if (!region || !['x', 'y', 'width', 'height'].every(key => Number.isFinite(region[key]))
      || region.x < 0 || region.y < 0 || region.width < 1 || region.height < 1
      || region.x + region.width > image.width + 1 || region.y + region.height > image.height + 1) {
    throw new Error('Missing or clipped theme render region');
  }
  const canvas = document.createElement('canvas');
  canvas.width = image.width; canvas.height = image.height;
  const ctx = canvas.getContext('2d');
  ctx.drawImage(image, 0, 0);
  const x = Math.ceil(region.x), y = Math.ceil(region.y);
  const width = Math.floor(region.x + region.width) - x;
  const height = Math.floor(region.y + region.height) - y;
  const pixels = ctx.getImageData(x, y, width, height).data;
  let opaque = 0, light = 0, dark = 0, totalLuma = 0;
  for (let i = 0; i < pixels.length; i += 4) {
    if (pixels[i + 3] < 250) continue;
    opaque++;
    const luma = 0.2126 * pixels[i] + 0.7152 * pixels[i + 1] + 0.0722 * pixels[i + 2];
    totalLuma += luma;
    if (luma >= 200) light++;
    if (luma <= 70) dark++;
  }
  const total = pixels.length / 4;
  return { region, total, opaqueRatio: opaque / total, lightRatio: light / total,
    darkRatio: dark / total, meanLuma: opaque ? totalLuma / opaque : null };
}

export function assertThemePixels(pixels, theme) {
  const expected = pixels[`${theme}Ratio`];
  const opposite = pixels[`${theme === 'light' ? 'dark' : 'light'}Ratio`];
  // Stable app chrome must be predominantly the requested brightness, while
  // retaining visible text/icons. Solid white/black (blank) frames must fail.
  if (!['light', 'dark'].includes(theme) || !Number.isFinite(expected)
      || !Number.isFinite(opposite) || !Number.isFinite(pixels.opaqueRatio)
      || !Number.isFinite(pixels.total) || pixels.total < 1000 || pixels.opaqueRatio < 0.98
      || expected < 0.65 || opposite > 0.15 || expected > 0.995) {
    throw new Error(`Rendered theme is not ${theme}: ${JSON.stringify(pixels)}`);
  }
}

async function themeRenderRegion(page, flutter) {
  if (!flutter) return page.locator('.app-header').boundingBox();
  const first = await flutterButton(page, /^(首页|Home)$/).boundingBox();
  const last = await flutterButton(page, /^(相册|Photos)$/).boundingBox();
  if (!first || !last) throw new Error('Flutter navigation chrome is not visible');
  return { x: first.x, y: Math.min(first.y, last.y),
    width: last.x + last.width - first.x,
    height: Math.max(first.y + first.height, last.y + last.height) - Math.min(first.y, last.y) };
}

async function saveThemeEvidence(page, outputDir, name, theme, flutter, result) {
  try {
    // Save first, including when navigation, selection, decoding or paint fails.
    await page.waitForTimeout(500);
    const screenshot = `${name}.png`;
    const bytes = await page.screenshot({ path: join(outputDir, screenshot), scale: 'css', animations: 'disabled' });
    result.screenshot = screenshot;
    if (theme) {
      const renderedTheme = theme === 'system'
        ? await page.evaluate(() => matchMedia('(prefers-color-scheme: dark)').matches ? 'dark' : 'light') : theme;
      result.render = await page.evaluate(measureThemeScreenshot, {
        data: bytes.toString('base64'), region: await themeRenderRegion(page, flutter), viewport: page.viewportSize(),
      });
      result.render.expectedTheme = renderedTheme;
      assertThemePixels(result.render, renderedTheme);
    }
  } catch (error) { result.errors.push(error.message); }
}

// Shared with the authenticated journey; persists failure evidence before throw.
export async function assertRenderedTheme(page, outputDir, name, theme, { flutter = false } = {}) {
  await mkdir(outputDir, { recursive: true });
  const result = { theme, width: page.viewportSize()?.width, errors: [] };
  if (!Object.hasOwn(flutterThemeLabels, theme)) result.errors.push(`Unsupported theme ${theme}`);
  await saveThemeEvidence(page, outputDir, name, theme, flutter, result);
  await writeFile(join(outputDir, `${name}.json`), JSON.stringify(result, null, 2));
  if (result.errors.length) {
    const error = new Error(`Theme render assertion failed: ${result.errors.join('; ')}`);
    error.evidence = result;
    throw error;
  }
  return result;
}

async function checkThemeStep(page, outputDir, name, theme, flutter, checks, action) {
  const result = { step: name, theme, width: page.viewportSize()?.width, errors: [] };
  try { result.selection = await action(); }
  catch (error) { result.errors.push(error.message); }
  await saveThemeEvidence(page, outputDir, name, theme, flutter, result);
  checks.push(result);
  return result;
}

// Reuse the authenticated journey's account, backend and seeded records.
export async function auditWebPages(client, baseUrl, outputDir, account) {
  if (!client) throw new Error('UI audit requires an authenticated Vue client');
  if (typeof account?.is_admin !== 'boolean') {
    throw new Error('UI audit requires the verified account role');
  }
  await mkdir(outputDir, { recursive: true });
  const page = client.page;
  const routes = ['home', 'profile', 'details', 'insights', 'photos',
    'online-lessons', 'ai', 'settings', 'settings/data', 'settings/backup',
    'settings/ai', 'settings/pet-config', 'settings/devices', 'settings/logs',
    'settings/members', 'settings/developer'];
  const results = [];
  const themeChecks = [];
  const settings = themeSettings(page, { baseUrl });
  const originalViewport = page.viewportSize();
  const originalUrl = page.url();
  let originalTheme;
  let errors = [];
  const runtimeErrors = [];
  const onError = error => {
    const detail = { url: page.url(), message: error.message, stack: error.stack };
    errors.push(detail); runtimeErrors.push(detail);
  };
  const onConsole = message => {
    if (/\[Vue warn\][\s\S]*(Unhandled error|Failed to resolve component|Invalid vnode type)/i.test(message.text())) {
      errors.push(message.text()); runtimeErrors.push(message.text());
    }
  };
  page.on('pageerror', onError);
  page.on('console', onConsole);
  try {
    originalTheme = (await settings.read()).mode;
    for (const theme of ['light', 'dark']) {
      await checkThemeStep(page, outputDir, `web-${theme}-select`, theme, false, themeChecks,
        () => settings.select(theme));
      for (const width of [375, 390, 626, 1280]) {
        await page.setViewportSize({ width, height: 900 });
        const reloaded = await checkThemeStep(page, outputDir, `web-${theme}-${width}-reload`,
          theme, false, themeChecks, () => settings.assert(theme));
        for (const route of routes) {
          errors = [...reloaded.errors];
          const denied = route === 'settings/members' && !account.is_admin;
          const expectedRoute = denied ? '/settings' : `/${route}`;
          const result = { route, theme, width, expectedRoute,
            scenario: denied ? 'permission-redirect' : 'route-render', errors: [] };
          try {
            await page.goto(`${baseUrl}/${route}`, { waitUntil: 'networkidle' });
            await page.locator('main').first().waitFor({ state: 'visible' });
            result.layout = await page.evaluate(() => ({
              width: document.documentElement.scrollWidth,
              viewport: document.documentElement.clientWidth,
              text: document.querySelector('main')?.innerText.trim().length || 0,
              invalidDate: document.body.innerText.includes('Invalid Date'),
              route: location.pathname,
              theme: document.documentElement.classList.contains('dark') ? 'dark' : 'light',
              invisibleBadges: [...document.querySelectorAll('.stats-change')].filter(badge => {
                const style = getComputedStyle(badge);
                return badge.textContent.trim() && style.color === style.backgroundColor;
              }).map(badge => badge.textContent.trim()),
              brokenImages: [...document.querySelectorAll('img')].filter(image =>
                image.getBoundingClientRect().width > 0 && image.complete && image.naturalWidth === 0,
              ).map(image => image.getAttribute('src')),
              shortPetNames: [...document.querySelectorAll('.pet-item .pet-name')]
                .filter(node => [...node.textContent.trim()].length <= 4).map(node => {
                  const range = document.createRange();
                  range.selectNodeContents(node);
                  return { text: node.textContent.trim(),
                    lines: new Set([...range.getClientRects()].map(rect => Math.round(rect.top))).size };
                }),
              configMetadataOverflow: [...document.querySelectorAll('.summary-card small')].filter(node => {
                const range = document.createRange();
                range.selectNodeContents(node);
                const card = node.closest('.summary-card').getBoundingClientRect();
                return [...range.getClientRects()].some(rect =>
                  rect.right > card.right + 1 || rect.left < card.left - 1 || rect.bottom > card.bottom + 1,
                );
              }).map(node => node.textContent.trim()),
              wrappedActionLabels: [...document.querySelectorAll('.header-actions .btn-action')].filter(button =>
                [...button.childNodes].some(node => {
                  if (node.nodeType !== Node.TEXT_NODE || !node.textContent.trim()) return false;
                  const range = document.createRange();
                  range.selectNodeContents(node);
                  return new Set([...range.getClientRects()].map(rect => Math.round(rect.top))).size > 1;
                }),
              ).map(node => node.textContent.trim()),
            }));
            if (result.layout.route !== expectedRoute) errors.push(`Unexpected route ${result.layout.route}`);
            if (denied && await page.locator('.member-list').count()) errors.push('Member list exposed to non-admin');
            if (result.layout.theme !== theme) errors.push('Theme did not apply');
            if (result.layout.invisibleBadges.length) errors.push('Stats badge text matches its background');
            if (result.layout.brokenImages.length) errors.push(`Broken images: ${JSON.stringify(result.layout.brokenImages)}`);
            if (result.layout.shortPetNames.some(name => name.lines > 1)) errors.push('Short pet name wraps across lines');
            if (result.layout.configMetadataOverflow.length) errors.push('Configuration metadata overflows its card');
            if (result.layout.wrappedActionLabels.length) errors.push('Short configuration action labels wrap');
            if (result.layout.width > result.layout.viewport + 2) errors.push('Horizontal overflow');
            if (result.layout.text < 5) errors.push('Empty page');
            if (result.layout.invalidDate) errors.push('Invalid Date displayed');
            result.screenshot = `${theme}-${width}-${route.replaceAll('/', '-')}.png`;
            await page.screenshot({ path: join(outputDir, result.screenshot), fullPage: true });
          } catch (error) { errors.push(error.message); }
          result.themeEvidence = { errors: [] };
          await saveThemeEvidence(page, outputDir, `${theme}-${width}-${route.replaceAll('/', '-')}-theme`,
            theme, false, result.themeEvidence);
          errors.push(...result.themeEvidence.errors);
          result.errors = [...errors];
          results.push(result);
        }
      }
    }
  } catch (error) {
    const failure = { step: 'web-audit-setup', errors: [error.message] };
    await saveThemeEvidence(page, outputDir, failure.step, null, false, failure);
    themeChecks.push(failure);
  } finally {
    if (originalTheme !== undefined) {
      await checkThemeStep(page, outputDir, 'web-theme-restore', originalTheme, false, themeChecks, async () => {
        await page.setViewportSize(originalViewport);
        await settings.select(originalTheme);
        const selected = await settings.assert(originalTheme);
        await page.goto(originalUrl, { waitUntil: 'networkidle' });
        return selected;
      });
    }
    page.off('pageerror', onError);
    page.off('console', onConsole);
    await writeFile(join(outputDir, 'results.json'), JSON.stringify(results, null, 2));
    await writeFile(join(outputDir, 'web-theme-results.json'), JSON.stringify({
      originalTheme, themeChecks, runtimeErrors,
    }, null, 2));
  }
  const failed = [...results, ...themeChecks].filter(result => result.errors.length);
  if (failed.length || runtimeErrors.length) throw new Error(`UI audit failed: ${JSON.stringify({ failed, runtimeErrors })}`);
  return { pageStates: results.length,
    renderedStates: results.filter(result => result.scenario === 'route-render').length,
    permissionRedirectStates: results.filter(result => result.scenario === 'permission-redirect').length,
    outputDir, coverage: 'first-viewport rendering/layout, selected theme and rendered header pixels after navigation, non-admin redirect; not all scroll content or actions' };
}

export async function auditFlutterTabs(page, outputDir, enableSemantics, expectedLatestWeight) {
  await mkdir(outputDir, { recursive: true });
  const results = [];
  const themeChecks = [];
  const settings = themeSettings(page, { flutter: true });
  const originalViewport = page.viewportSize();
  let originalTheme;
  let errors = [];
  const runtimeErrors = [];
  const onError = error => { errors.push(error.message); runtimeErrors.push(error.message); };
  const onConsole = message => {
    if (/overflowed by|unhandled exception|assertion failed|exception caught by|another exception was thrown|DartError/i.test(message.text())) {
      errors.push(message.text()); runtimeErrors.push(message.text());
    }
  };
  page.on('pageerror', onError);
  page.on('console', onConsole);
  try {
    await readyFlutter(page, enableSemantics);
    originalTheme = (await settings.read()).mode;
    for (const theme of ['light', 'dark']) {
      await checkThemeStep(page, outputDir, `flutter-${theme}-select`, theme, true, themeChecks,
        () => settings.select(theme));
      for (const width of [375, 390, 626]) {
        errors = [];
        await page.setViewportSize({ width, height: 882 });
        const reloaded = await checkThemeStep(page, outputDir, `flutter-${theme}-${width}-reload`,
          theme, true, themeChecks, async () => {
            await readyFlutter(page, enableSemantics);
            return settings.assert(theme);
          });
        const bootErrors = [...errors, ...reloaded.errors];
        for (const [index, label] of ['首页', '明细', '洞察', '网课', '相册'].entries()) {
          // A reload/selection failure invalidates every tab at this viewport.
          errors = [...bootErrors];
          let latestWeightText;
          try {
            if (label === '网课') await openFlutterLesson(page);
            else await page.getByRole('button', { name: label, exact: true }).last().click();
            await page.waitForTimeout(500);
            if (label === '洞察' && expectedLatestWeight) {
              const escaped = expectedLatestWeight.replace(/[.*+?^${}()|[\]\\]/g, '\\$&').replace(/\s+/g, '\\s*');
              const metric = page.locator('flt-semantics', { hasText: new RegExp(`${escaped}\\s*最新`) }).last();
              await metric.waitFor({ timeout: 10000 });
              latestWeightText = await metric.textContent();
            }
          } catch (error) { errors.push(error.message); }
          const result = { label, theme, width, latestWeightText, errors: [] };
          await saveThemeEvidence(page, outputDir, `flutter-${theme}-${width}-${index}`, theme, true, result);
          result.errors.push(...errors);
          results.push(result);
        }
      }
    }
  } catch (error) {
    const failure = { step: 'flutter-audit-setup', errors: [error.message] };
    await saveThemeEvidence(page, outputDir, failure.step, null, true, failure);
    themeChecks.push(failure);
  } finally {
    if (originalTheme !== undefined) {
      await checkThemeStep(page, outputDir, 'flutter-theme-restore', originalTheme, true, themeChecks, async () => {
        await page.setViewportSize(originalViewport);
        await readyFlutter(page, enableSemantics);
        await settings.select(originalTheme);
        await readyFlutter(page, enableSemantics);
        return settings.assert(originalTheme);
      });
    }
    page.off('pageerror', onError);
    page.off('console', onConsole);
    await writeFile(join(outputDir, 'flutter-results.json'), JSON.stringify(results, null, 2));
    await writeFile(join(outputDir, 'flutter-theme-results.json'), JSON.stringify({
      originalTheme, themeChecks, runtimeErrors,
    }, null, 2));
  }
  const failed = [...results, ...themeChecks].filter(result => result.errors.length);
  if (failed.length || runtimeErrors.length) throw new Error(`Flutter tab audit failed: ${JSON.stringify({ failed, runtimeErrors })}`);
  return { pageStates: results.length,
    coverage: 'Flutter Web tabs, selected theme and rendered navigation pixels after every reload; not native device acceptance' };
}
