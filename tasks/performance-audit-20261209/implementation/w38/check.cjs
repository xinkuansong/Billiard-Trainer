const fs=require('fs'),vm=require('vm'),assert=require('assert')
const html=fs.readFileSync(process.argv[2],'utf8')
const script=html.split('<script>')[1].split('</script>')[0]
const map={}, el=k=>map[k]??=( {setAttribute(k,v){this[k]=v}} )
const env={document:{getElementById:el,querySelectorAll:()=>[el('a'),el('b'),el('c'),el('d')]}}
vm.runInNewContext(script,env)
let total=0
for(const n of [0,1,2,3]){
 env.pick(n)
 for(let i=0;i<=el('pos').max;i++){
   el('pos').value=i;env.draw()
   for(const k of ['stat','body','timeline','key'])assert(!/NaN|undefined|Infinity/.test(el(k).innerHTML))
   assert.equal(el('body').innerHTML.split('<tr>').length,9)
   total++
 }
}
console.log('timeline windows checked',total)
