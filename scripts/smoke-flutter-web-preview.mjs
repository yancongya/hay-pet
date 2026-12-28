import { createRequire } from 'node:module';

const require = createRequire(import.meta.url);
const { chromium } = require('playwright');

const urls = (process.env.HAYPET_WEB_URLS || 'http://localhost:5190,http://localhost:5191')
  .split(',')
  .map((url) => url.trim())
  .filter(Boolean);

async function launchBrowser() {
  if (process.env.PW_EXECUTABLE_PATH) {
    return chromium.launch({executablePath:process.env.PW_EXECUTABLE_PATH,headless:true});
  }
  try {
    return await chromium.launch({
      channel: process.env.PW_CHANNEL || 'chrome',
      headless: true,
    });
  } catch (error) {
    return chromium.launch({ headless: true });
  }
}

const browser = await launchBrowser();
const results = [];

try {
  for (const url of urls) {
    const page = await browser.newPage({
      viewport: { width: 428, height: 882 },
    });
    const consoleMessages = [];
    page.on('console', (message) => {
      const text = message.text();
      if (!text.includes('Injecting <script> tag')) {
        consoleMessages.push({ type: message.type(), text });
      }
    });
    page.on('pageerror', (error) => {
      consoleMessages.push({ type: 'pageerror', text: error.message });
    });

    await page.goto(`${url}/?smoke=${Date.now()}`, {
      // Flutter Web keeps runtime requests open; networkidle is not a stable
      // readiness signal for this client.
      waitUntil: 'domcontentloaded',
      timeout: 30000,
    });
    await page.waitForSelector('flutter-view', { state: 'attached', timeout: 120000 });
    await page.waitForTimeout(2000);

    const state = await page.evaluate(() => {
      const flutterView = document.querySelector('flutter-view');
      const rect = flutterView?.getBoundingClientRect();
      const text = document.body?.innerText || '';
      return {
        hasFlutterView: Boolean(flutterView),
        width: Math.round(rect?.width || 0),
        height: Math.round(rect?.height || 0),
        textLength: text.trim().length,
      };
    });

    results.push({ url, ...state, consoleMessages });
    await page.close();
  }
} finally {
  await browser.close();
}

const failed = results.filter(
  (result) => !result.hasFlutterView || result.width <= 0 || result.height <= 0,
);

console.log(JSON.stringify({ results }, null, 2));

if (failed.length > 0) {
  process.exit(1);
}
