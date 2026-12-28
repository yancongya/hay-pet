import { pathToFileURL } from 'node:url';
import { writeFileSync } from 'node:fs';
import { join } from 'node:path';
const {chromium}=await import(process.env.HEYPET_QA_PLAYWRIGHT?pathToFileURL(process.env.HEYPET_QA_PLAYWRIGHT).href:'playwright-core');
const url=process.env.HEYPET_R4_WEB_A, dir=process.env.HEYPET_QA_OUTPUT;
if(!url||!dir)throw Error('Isolated QA context required');
const browser=await chromium.launch({headless:true,...(process.env.HEYPET_QA_CHROME?{executablePath:process.env.HEYPET_QA_CHROME}:{channel:'chrome'})});
let ok=false;const errors=[];let page;let stage="login";
try {
  const ctx=await browser.newContext({viewport:{width:390,height:844},locale:'zh-CN'});
  page=await ctx.newPage();page.setDefaultTimeout(90000);page.setDefaultNavigationTimeout(120000);
  page.on('pageerror',e=>errors.push(e.message));
  async function goto(path) {
    for(let attempt=0;attempt<3;attempt++){
      try {await page.goto(url+path,{waitUntil:'commit'});return;}
      catch(error){if(!String(error).includes('ERR_ABORTED')||attempt===2)throw error;await page.waitForTimeout(500);}
    }
  }
  await goto('/login');
  await page.locator('input[type=email]').fill(process.env.HEYPET_R4_WEB_ADMIN);
  await page.locator('input[autocomplete=current-password]').fill(process.env.HEYPET_R4_WEB_PASSWORD);
  await page.locator('button[type=submit]:visible').click();
  await page.waitForURL(u=>!u.pathname.endsWith('/login'));
  await goto('/home');
  const select=async(name)=>{
    await page.locator('.m-left:visible').click();
    await page.locator('.m-pet-item').filter({hasText:name}).click();
    await page.waitForURL(u=>u.pathname.endsWith('/profile'));
  };
  stage='parrot-selection';await select('QA Parrot');
  await page.locator('.bottom-nav .tab-item').first().click();
  const shortcut=page.getByTestId('pet-lesson-open');
  await shortcut.waitFor();
  await page.waitForTimeout(350);
  const buttons=page.locator('.bottom-nav button.tab-item');
  if(await buttons.count()!==5)throw Error('Expected five tabs');
  const center=await buttons.nth(2).boundingBox();
  if(!center||Math.abs(center.x+center.width/2-195)>1)throw Error('Record action is not centred');
  await page.screenshot({path:join(dir,'pet-tools-parrot-mobile.png'),fullPage:true});
  stage='lesson-route';await shortcut.click();
  await page.waitForURL(u=>u.pathname.endsWith('/online-lessons'));
  await page.locator('.online-lessons-page').waitFor();await page.waitForTimeout(350);
  await page.screenshot({path:join(dir,'pet-tools-lesson-mobile.png'),fullPage:true});
  stage='cat-selection';await select('QA Cat');
  const enabled=page.getByTestId('pet-lesson-toggle').getByRole('switch');
  stage='cat-profile-switch';await enabled.waitFor();
  if(await enabled.getAttribute('aria-checked')!=='false')throw Error('Cat must default hidden');
  await page.locator('.bottom-nav .tab-item').first().click();
  await page.waitForURL(u=>u.pathname.endsWith('/home'));
  await page.locator('.profile-card').getByText('QA Cat',{exact:true}).waitFor();await page.waitForTimeout(350);
  if(await shortcut.count())throw Error('Cat shortcut is visible before enabling');
  await page.screenshot({path:join(dir,'pet-tools-cat-hidden.png'),fullPage:true});
  stage='cat-enable';await select('QA Cat');
  await enabled.click();
  await page.waitForFunction(()=>document.querySelector('[data-testid=pet-lesson-toggle] [role=switch]')?.getAttribute('aria-checked')==='true');
  await page.locator('.bottom-nav .tab-item').first().click();
  await shortcut.waitFor();
  await page.reload({waitUntil:'commit'});await shortcut.waitFor();await page.waitForTimeout(350);
  await page.screenshot({path:join(dir,'pet-tools-cat-enabled.png'),fullPage:true});
  await page.setViewportSize({width:1280,height:900});await page.waitForTimeout(300);
  await page.screenshot({path:join(dir,'pet-tools-desktop.png'),fullPage:true});
  if(errors.length)throw Error('Browser page errors');
  ok=true;
  await ctx.close();
}catch(error){
 if(page)try{await page.screenshot({path:join(dir,'pet-tools-failure.png'),fullPage:true})}catch{}
 throw error;
}finally{
 await browser.close();
 writeFileSync(join(dir,'pet-tools-result.json'),JSON.stringify({ok,stage,errors,scope:'Actual private Docker Web; five centred items; parrot default and cat opt-in retained after reload'},null,2));
}
