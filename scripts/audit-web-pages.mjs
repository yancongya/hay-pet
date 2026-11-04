import { mkdir, writeFile } from 'node:fs/promises';
import { join } from 'node:path';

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
  let errors = [];
  const onError = error => errors.push({ url: page.url(), message: error.message, stack: error.stack });
  const onConsole = message => {
    if (/\[Vue warn\][\s\S]*(Unhandled error|Failed to resolve component|Invalid vnode type)/i.test(message.text())) {
      errors.push(message.text());
    }
  };
  page.on('pageerror', onError);
  page.on('console', onConsole);
  try {
    for (const theme of ['light', 'dark']) {
      await page.evaluate(value => localStorage.setItem('theme', value), theme);
      for (const width of [375, 390, 1280]) {
        await page.setViewportSize({ width, height: 900 });
        for (const route of routes) {
          errors = [];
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
          result.errors = [...errors];
          results.push(result);
        }
      }
    }
  } finally {
    page.off('pageerror', onError);
    page.off('console', onConsole);
    await writeFile(join(outputDir, 'results.json'), JSON.stringify(results, null, 2));
  }
  const failed = results.filter(result => result.errors.length);
  if (failed.length) throw new Error(`UI audit failed: ${JSON.stringify(failed)}`);
  return { pageStates: results.length,
    renderedStates: results.filter(result => result.scenario === 'route-render').length,
    permissionRedirectStates: results.filter(result => result.scenario === 'permission-redirect').length,
    outputDir, coverage: 'first-viewport rendering/layout and non-admin redirect; not all scroll content or actions' };
}

export async function auditFlutterTabs(page, outputDir, enableSemantics, expectedLatestWeight) {
  await mkdir(outputDir, { recursive: true });
  const results = [];
  let errors = [];
  const onError = error => errors.push(error.message);
  const onConsole = message => {
    if (/overflowed by|unhandled exception|assertion failed|exception caught by|another exception was thrown|DartError/i.test(message.text())) {
      errors.push(message.text());
    }
  };
  page.on('pageerror', onError);
  page.on('console', onConsole);
  try {
    for (const theme of ['light', 'dark']) {
      await page.evaluate(() => localStorage.setItem('flutter.theme', JSON.stringify('system')));
      await page.emulateMedia({ colorScheme: theme });
      for (const width of [375, 390, 626]) {
        errors = [];
        await page.setViewportSize({ width, height: 882 });
        await page.reload({ waitUntil: 'domcontentloaded' });
        await page.waitForSelector('flutter-view', { state: 'attached', timeout: 120000 });
        await enableSemantics(page);
        await page.getByRole('button', { name: '首页', exact: true }).last().waitFor({
          state: 'visible',
          timeout: 120000,
        });
        for (const [index, label] of ['首页', '明细', '洞察', '网课', '相册'].entries()) {
          // Keep boot/resize failures on the first tab instead of discarding them.
          if (index > 0) errors = [];
          let latestWeightText;
          try {
            await page.getByRole('button', { name: label, exact: true }).last().click();
            await page.waitForTimeout(500);
            if (label === '洞察' && expectedLatestWeight) {
              const escaped = expectedLatestWeight.replace(/[.*+?^${}()|[\]\\]/g, '\\$&').replace(/\s+/g, '\\s*');
              const metric = page.locator('flt-semantics', { hasText: new RegExp(`${escaped}\\s*最新`) }).last();
              await metric.waitFor({ timeout: 10000 });
              latestWeightText = await metric.textContent();
            }
          } catch (error) { errors.push(error.message); }
          await page.screenshot({ path: join(outputDir, `flutter-${theme}-${width}-${index}.png`) });
          results.push({ label, theme, width, latestWeightText, errors: [...errors] });
        }
      }
    }
  } finally {
    page.off('pageerror', onError);
    page.off('console', onConsole);
    await writeFile(join(outputDir, 'flutter-results.json'), JSON.stringify(results, null, 2));
  }
  const failed = results.filter(result => result.errors.length);
  if (failed.length) throw new Error(`Flutter tab audit failed: ${JSON.stringify(failed)}`);
  return { pageStates: results.length, coverage: 'Flutter Web tabs; not native device acceptance' };
}
