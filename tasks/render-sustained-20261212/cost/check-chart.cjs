const {chromium}=require('playwright');
const assert=require('node:assert/strict');
const {pathToFileURL}=require('node:url');
const path=require('node:path');
(async()=>{
 const browser=await chromium.launch({channel:'chrome',headless:true});
 try {
  const page=await browser.newPage();
  await page.goto(pathToFileURL(path.join(__dirname,'index.html')).href);
  const totals=Object.values(require('./cost.json')).map(t=>t.base.toFixed(3));
  for(const width of [390,1100]){
   await page.setViewportSize({width,height:900});
   assert.deepEqual(await page.locator('.row b').allTextContents(),totals);
   for(const i of [4,0,1,2,3]){
    await page.locator('label').nth(i).click();
    const view=page.locator('.grid:visible');
    assert.equal(await view.count(),1);
    assert.equal(await view.getAttribute('class'),'grid g'+i);
    assert.equal(await view.locator('svg path').count(),3);
    assert.equal(await view.locator('table tr').count(),12);
    assert.equal(await page.locator('html').evaluate(el=>el.scrollWidth),width);
   }
   console.log('PASS',width,totals);
  }
 } finally {await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1});
