import AppKit
let root=URL(fileURLWithPath:CommandLine.arguments[1])
let manifest=try JSONSerialization.jsonObject(with:Data(contentsOf:root.appendingPathComponent("manifest.json"))) as! [[String:Any]]
var files=[String:String]()
for test in manifest { for a in test["attachments"] as! [[String:Any]] {
 let name=(a["suggestedHumanReadableName"] as! String).components(separatedBy:"_0_")[0]
 files[name]=a["exportedFileName"] as? String
} }
var rows=[[String:Any]]()
for n in [4,8,13] { for v in ["low","third","side"] {
 let prefix="ghost-\(n)-\(v)-"
 let a=NSBitmapImageRep(data:try Data(contentsOf:root.appendingPathComponent(files[prefix+"A"]!)))!
 for variant in ["B","C"] {
  let b=NSBitmapImageRep(data:try Data(contentsOf:root.appendingPathComponent(files[prefix+variant]!)))!
  precondition(a.pixelsWide==b.pixelsWide && a.pixelsHigh==b.pixelsHigh && a.bitsPerSample==8)
  var count=0,x0=a.pixelsWide,y0=a.pixelsHigh,x1=0,y1=0
  for y in 0..<a.pixelsHigh { for x in 0..<a.pixelsWide {
   let ai=y*a.bytesPerRow+x*a.samplesPerPixel,bi=y*b.bytesPerRow+x*b.samplesPerPixel
   if (0..<3).contains(where:{a.bitmapData![ai+$0] != b.bitmapData![bi+$0]}) {
    count+=1;x0=min(x0,x);y0=min(y0,y);x1=max(x1,x);y1=max(y1,y)
   }
  } }
  rows.append(["name":prefix+variant,"changedPixels":count,"bounds":[x0,y0,x1,y1],"size":[a.pixelsWide,a.pixelsHigh]])
 }
} }
let data=try JSONSerialization.data(withJSONObject:rows,options:[.prettyPrinted,.sortedKeys])
try data.write(to:root.deletingLastPathComponent().appendingPathComponent("pixel-audit.json"))
print(String(data:data,encoding:.utf8)!)
