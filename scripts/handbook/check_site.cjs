// Headless regression for a local, generated edition only.
const {chromium}=require(process.env.PLAYWRIGHT_MODULE||'playwright'),fs=require('fs'),path=require('path');
const {pathToFileURL}=require('url'),assert=require('node:assert/strict');
(async()=>{
const root=path.resolve(__dirname,'../..'),book=path.join(root,'docs/handbook'),{generation}=JSON.parse(fs.readFileSync(path.join(book,'CURRENT.json'))),dest=path.resolve(process.argv[2]);
const src=path.join(book,'editions',generation,'index.html');
const browser=await chromium.launch({executablePath:process.env.CHROME||'/Applications/Google Chrome.app/Contents/MacOS/Google Chrome',headless:true,args:['--disable-background-networking','--disable-extensions','--no-first-run']});
try{
for (let [width,height] of [[1360,940],[390,844]]){
let p=await browser.newPage({viewport:{width,height},offline:true});
let errors=[];p.on('pageerror',err=>errors.push(err.message));p.setDefaultTimeout(5000);
await p.goto(pathToFileURL(path.join(book,'index.html')).href);await p.waitForURL(pathToFileURL(src).href);
await p.waitForSelector('.tile');
assert.equal(await p.locator('.tile').count(),12);
async function fit(){assert.ok(await p.evaluate(()=>document.documentElement.scrollWidth<=innerWidth+1),p.url())}
await fit();await p.screenshot({path:path.join(dest,'home-'+width+'.png')});
for (const [q,id] of [['初级蛇彩','drill_c042'],['Daily Clearance','daily'],['ProOffer','view.ProOffer'],['DR-507','fps'],['多球走位每天能免费练几次','engineering.access.quota'],['恢复购买后仍未解锁','journey.restore']]){
await p.locator('#q').fill(q);await p.locator('form button').click();await p.waitForURL(/#search\//);
await p.waitForSelector('.result');let top=await p.locator('.result').evaluateAll(els=>els.slice(0,3).map(el=>el.hash));assert.ok(top.includes('#item/'+id),JSON.stringify(top));
await p.locator('a[href="#item/'+id+'"]').first().click();await p.waitForSelector('.quote');await fit();
if(id==='daily')await p.screenshot({path:path.join(dest,'daily-'+width+'.png')});
}
for (const hash of ['changes','status','journeys','scope/历史定位','state/待核','volume/V04','item/drill_c042','item/engineering.access.quota']){
 await p.goto(pathToFileURL(src).href+'#'+hash);await p.waitForFunction(h=>decodeURIComponent(location.hash)==='#'+h,hash);await p.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(r))));await fit()
 if(hash==='journeys'){assert.ok(await p.locator('.result').count()>=20);await p.screenshot({path:path.join(dest,'journeys-'+width+'.png')})}
 if(hash==='status')await p.screenshot({path:path.join(dest,'status-'+width+'.png')})
 if(hash==='state/待核')assert.ok((await p.locator('main').innerText()).includes('待补'))
 if(hash==='scope/历史定位'){
   const found=await p.locator('main .result').evaluateAll(rows=>rows.map(x=>x.hash));
   assert.ok(found.includes('#item/archive.dr.001.01')&&found.every(x=>x.startsWith('#item/archive.')));
 }
}
assert.ok((await p.locator('article').innerText()).includes('查证范围'));
assert.ok((await p.locator('article').innerText()).includes('1 局'));
const checks=await p.evaluate(()=>({scope:d.scope,items:all.length,claims:all.reduce((n,i)=>n+i.claims.length,0),missing:d.missing,stamp,stale:stale.size,conflicts:all.filter(i=>i.state==='冲突').length,decisions:all.filter(i=>i.assessment).length,open:all.filter(i=>state(i)==='待核').length}));
console.log(generation,width,checks);
const stages=await p.evaluate(()=>d.stage_labels.map(k=>[k,all.filter(i=>stage(i)===k).length]));
assert.equal(stages.length,6);
assert.equal(stages.reduce((sum,[,n])=>sum+n,0),checks.open);
for (const [key,n] of stages){
 await p.evaluate(()=>location.hash='#status');
 await p.locator('a[href="#stage/'+key+'"]').first().click();
 await p.waitForFunction(k=>document.querySelector('main h1')?.textContent===k,key);
 assert.equal(await p.locator('main a.result').count(),Math.min(n,24));
 await fit();
}
console.log('pending queue',width,stages);
if(width>1000&&process.argv.includes('--pdf')){
  await p.addStyleTag({content:'@media print{ #printout > h1:first-child{margin-top:18mm;border-top:4px solid #07604d;padding-top:10mm;font-size:29pt;letter-spacing:1px} #printout>div.index{border-bottom:1px solid #ccd8d0;padding:5px 0} .printchapter h1{font-size:19pt} .printchapter .little{font-size:9pt} .printchapter .quote{break-inside:avoid} .printchapter .quote .path{margin:3px 0} .printchapter h2{font-size:14pt} .printchapter .minor{font-size:9.5pt} }'});
  const paper={format:'A4',preferCSSPageSize:true,printBackground:true,displayHeaderFooter:true,headerTemplate:'<div></div>',footerTemplate:'<div style="font:9px sans-serif;color:#315449;width:100%;padding:0 17mm;text-align:right">CuePhys　 /　 WORK　 ·　 '+generation+'　　 <span class="pageNumber"></span> / <span class="totalPages"></span></div>'};
  await p.evaluate(()=>printing('V09'));await p.emulateMedia({media:'print'});
  let text=await p.locator('#printout').innerText();for(const key of ['目录','条目索引','WORK','pro.recheck','终身'])assert.ok(text.includes(key),key);
  assert.ok(!text.includes('FAKE_PRIVATE_'));
  const labeled=await p.evaluate(()=>Array.from(document.querySelectorAll('#printout .printchapter .little:first-child'))
    .map(el=>el.textContent));
  const expected=await p.evaluate(()=>rows('V09').map(i=>i.id+' · '+(stage(i)||state(i))));
  for (const tag of expected)assert.ok(labeled.some(s=>s.endsWith(tag)),tag);await p.pdf({path:path.join(root,'output/pdf/CuePhys-V09.pdf'),...paper});
  await p.evaluate(()=>printing('all'));
  assert.equal(await p.locator('#printout section.printchapter').count(),13);
  await p.pdf({path:path.join(root,'output/pdf/CuePhys-Guide.pdf'),...paper});
}
assert.deepEqual(errors,[]);await p.close()
}
}finally{await browser.close()}
})().catch(e=>{console.error(e);process.exitCode=1})
