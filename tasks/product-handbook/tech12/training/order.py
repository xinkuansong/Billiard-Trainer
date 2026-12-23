"""Verify lesson, formation, shot and image identities. No edits or conversions."""
from pathlib import Path
import hashlib, json, subprocess

root=Path("CuePhys/Resources")
paths=[]
for key,counts in {"c010":[7],"c012":[8],"c042":[8,5],"c081":[4],"c058":[1,1],"c069":[8,10]}.items():
    drill="drill_"+key
    path,=(root/"Drills").glob("*/"+drill+".json")
    lesson=json.loads(path.read_bytes())
    assert lesson["id"]==drill
    fs=lesson["tutorial"].get("formations",[lesson["tutorial"]])
    configs=lesson["sets"]["perFormation"]
    assert len(fs)==len(configs)==len(counts)
    for i,(form,cfg,n) in enumerate(zip(fs,configs,counts)):
        token=cfg["token"]
        board,=(root/"DrillBoards").glob(drill+"__"+token+"-*.json")
        data=json.loads(board.read_bytes())
        assert len(data["steps"])==n
        opening=data["steps"][0]["before"]
        assert "cueBall" in opening["onTable"]
        assert len(opening["onTable"])-1=={"c010":[7],"c012":[7],"c042":[3,5],"c081":[4],"c058":[1,1],"c069":[3,10]}[key][i]
        if key=="c081":
            assert set(data["initial"]["onTable"])=={"cueBall"} and set(opening["onTable"])=={"cueBall","_1","_2","_3","_4"}
        else:
            assert data["initial"]==opening
        prefix=drill+"_"+token if len(fs)>1 else drill
        keys=[s["image"] for s in form["sections"] if s.get("image")]
        expected=[prefix+"_initial"]+[prefix+f"_s{i+1:02}" for i in range(n)]
        assert keys==expected,(drill,keys,expected)
        print(path,form.get("id","default"),token,n,len(keys),hashlib.sha256(path.read_bytes()).hexdigest(),flush=True)
        paths.extend(str(root/"TutorialFigures"/(k+".heic")) for k in keys)
assert len(paths)==len(set(paths))
swift = '''import Foundation
import ImageIO
let paths = '''+json.dumps(paths)+'''
for p in paths {
    try autoreleasepool {
        guard let src=CGImageSourceCreateWithURL(URL(fileURLWithPath:p) as CFURL,nil),
              let image=CGImageSourceCreateImageAtIndex(src,0,[kCGImageSourceShouldCacheImmediately:true] as CFDictionary),
              image.width>0 && image.height>0 else { print("decode failed",p);throw CocoaError(.fileReadCorruptFile) }
        print(p,image.width,image.height)
    }
}
print("decoded",paths.count)
'''
subprocess.run(["swift","-module-cache-path","/private/tmp/handbook-tech-training-module-cache","-"],input=swift,text=True,check=True)
