// Exercise all data, buttons and prefix boundaries with a minimal DOM substitute.
const fs=require("fs"), assert=require("node:assert/strict")
const nodes=new Map(), lookup=k=>{
  if(!nodes.has(k))nodes.set(k,{value:"60",setAttribute(k,v){this[k]=v}})
  return nodes.get(k)
}
let painted=0
const maps=[0,1].map(()=>({getContext:()=>({fillRect(){painted++}})}))
const document={getElementById:lookup,querySelector:lookup,querySelectorAll:k=>maps}
const page=fs.readFileSync(__dirname+"/index.html","utf8")
const code=page.split("<script>")[1].split("</script>")[0]
Function("document",code)(document)
for (const k of ["third","first"]) {
  lookup(k).onclick()
  assert.equal(lookup(k)["aria-pressed"],true)
  for (const r of ["AD","GD"]) {
    lookup(r).onclick()
    for (const frame of [1,7,30,60]) {
      lookup("frame").value=String(frame)
      lookup("frame").oninput()
      assert.ok(lookup("read").innerHTML.includes(frame+" 帧"))
      for (const id of ["read","svg","tbody"])assert.ok(!/undefined|NaN|Infinity/.test(lookup(id).innerHTML))
    }
  }
}
assert.equal(painted,(1+2+4+16)*2*59*41)
console.log("16 combinations and both coverage grids OK")
