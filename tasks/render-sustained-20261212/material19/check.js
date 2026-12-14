const assert=require("node:assert/strict"),fs=require("node:fs");
const elements=new Map();
const create=()=>({setAttribute(k,v){this[k]=v},append(b){elements.set(b.id,b)}});
function get(id){if(!elements.has(id))elements.set(id,create());return elements.get(id)}
let cells=0
const doc={getElementById:get,createElement:create,querySelector:s=>({getContext:()=>({fillRect(){cells++}})})}
const html=fs.readFileSync(__dirname+'/index.html','utf8')
Function('document',html.split('<script>')[1].split('</script>')[0])(doc)
for (const pose of ['first','third']){
 get(pose).onclick()
 assert.equal((get('proposals').innerHTML.match(/<tr>/g)||[]).length,JSON.parse(fs.readFileSync(__dirname+'/finish.json'))[pose]?5:1)
 for(const tag of 'NPSITBWOFXULV'){
   const button=get('btn'+tag);button.onclick()
   assert.equal(button['aria-pressed'],true)
   assert.equal(get(pose)['aria-pressed'],true)
   for(const v of ['name','mask','gain','detail','orders','proposals','quality','stability','limit','table']){
     const text=get(v).textContent||get(v).innerHTML
     assert.ok(text&&!/undefined|NaN|Infinity/.test(text))
   }
 }
}
assert.ok(cells>40_000)
console.log('26 pose/group selections and heatmap data OK')
