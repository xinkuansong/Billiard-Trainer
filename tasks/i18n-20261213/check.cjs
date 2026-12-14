const path=require('node:path'), {pathToFileURL}=require('node:url'), assert=require('node:assert/strict'),fs=require('node:fs')
const dir=path.resolve(__dirname,'../../output/i18n-20261213')
const {chromium}=require(path.join(dir,'runner/node_modules/playwright-core'))
;(async()=>{
 const browser=await chromium.launch({channel:'chrome',headless:true})
 try{
 const p=await browser.newPage({viewport:{width:1280,height:960},locale:'zh-CN'})
 p.setDefaultTimeout(3500)
 const errors=[]
 p.on('pageerror',e=>errors.push(e.message))
 p.on('requestfailed',r=>errors.push(r.url()))
 await p.goto(pathToFileURL(path.join(dir,'CuePhys-三语体验.html')).href)
 const click=async s=>p.locator(s).first().click()
 const act=a=>click('[data-act="'+a+'"]')
 const step=n=>click('[data-jump="'+n+'"]')
 const val=s=>p.evaluate(s)
 const shot=n=>p.screenshot({path:path.join(dir,n+'.png'),fullPage:true})
 const states=[]
 async function check(label){
   await p.evaluate(async()=>{await document.fonts.ready;await Promise.all(Array.from(document.images,i=>i.decode()))})
   let a=await val(`[...document.querySelectorAll('article,article *,header,.tools,.steps,body')].filter(e=>e.clientWidth&&e.scrollWidth>e.clientWidth+2).map(e=>[e.tagName,e.className,e.clientWidth,e.scrollWidth])`)
   assert.deepEqual(a,[],label+' '+JSON.stringify(a))
   let english=await p.locator('article[lang=en]').allInnerTexts()
   if(!await val('settings')) assert(!/[一-龥]/u.test(english.join('')),label)
   states.push(label)
 }
 await check('compare');await shot('overview')
 await step(2);await check('compare training');await shot('training')
 await click('summary');await check('compare expanded');await shot('expanded')
 await step(3);await check('compare review');await shot('review')
 assert.deepEqual(await val(`[['zh-HK'],['zh-Hant-CN'],['zh-Hans-HK'],['zh-TW'],['zh-MO'],['zh-SG'],['ja','zh-CN'],['en','zh-TW'],['fr-FR']].map(resolve)`),[1,1,0,1,1,0,0,2,2])
 await act('settings');await shot('language');await act('settings');await click('#clear');await click('#one')
 for(const w of [320,375,430,768]) {
  await p.setViewportSize({width:w,height:810})
  for(const l of ['zh-Hans','zh-Hant','en']){
   await act('settings');await click('[data-choice="'+l+'"]')
   for(let big=0;big<=1;big++){
    for(const n of [0,1,2,3,4]){
      await step(n)
      if(n===2)await click('summary')
      await check([w,l,big,n].join('-'))
      if(w===320&&big&&l==='en'&&n===2)await shot('small')
    }
    await act('settings');await check([w,l,big,'settings'].join('-'));await act('settings')
    await click('#large')
   }
  }
 }
 await click('#clear'); await act('start')
 for(let i=0;i<12;i++){
    assert.equal(await val('index'),i)
    assert.equal(await val('draft'),0)
    await act('plus')
    if(i===6){
      await act('settings');await click('[data-choice="zh-Hant"]')
      assert.deepEqual(await val('[index,draft,active(),scores.slice(0,6)]'),[6,1,1,[1,1,1,1,1,1]])
      for(let a=0;a<14;a++)await act('plus')
      assert(await p.locator('[data-act="plus"]').isDisabled())
      await act('minus')
    }
    await act('next')
 }
 assert.deepEqual(await val('[page,...scores]'),[3,1,1,1,1,1,1,14,1,1,1,1,1])
 await click('[data-edit="0"]');await act('minus');assert(await p.locator('[data-act="minus"]').isDisabled());await act('next')
 assert.deepEqual(await p.locator('.score').allInnerTexts(),['4 / 50','20 / 105'])
 await act('save');assert.equal(await val('page'),4)
 await p.reload();assert.deepEqual(await val('[active(),page,...scores]'),[1,0,...Array(12).fill(null)])
 await act('settings');await click('[data-choice="auto"]');assert.equal(await val('active()'),0)
 assert.deepEqual(errors,[])
 console.log('PASS',states.length,'layout states, 9 language cases, 12 sets, switching with unsaved score, bounds, correction, completion, persistence, reset',await browser.version())
 }finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
