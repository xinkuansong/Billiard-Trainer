"""Read existing inputs only. Emit row-level article and gallery evidence as TSV."""
import json, hashlib, re
from pathlib import Path

res = Path("CuePhys/Resources")
archive = Path("output/product-handbook/tech12/plus/edge")
review = archive / "review-edge"
load = lambda p: json.loads(p.read_bytes())
sha = lambda p: hashlib.sha256(p.read_bytes()).hexdigest()
files = load(archive/"manifest-edge.json")["files"]
cases = load(archive/"cases.json")
frames = load(review/"frames.json")
resources, pairs = set(), set()

def frozen(path):
    assert sha(path) == files[str(path)]["sha256"], path
    resources.add(path)
    return path

def tree(key):
    matches = [x for x in frames if x["name"] in (key,key+"-tree")]
    assert len(matches)==2 and len({x["method"] for x in matches})==1
    for x in matches:
        path = review/"all"/x["fn"]
        assert sha(path)==x["sha"] and cases[x["method"]]=="Passed", key
        if x["name"]==key+"-tree": text=path.read_text()
    pairs.add(key)
    return text

def controls(text, sections):
    rows = re.findall(r"Button, [^\n]*?(\{\{.*?\}\}), identifier: 'tutorialSection_(.*?)', label: '(.*?)'",text)
    assert [(a,b) for _,a,b in rows]==[(s["title"],s["title"]) for s in sections]
    ys=[float(r.split(", ")[1].rstrip("}")) for r,_,_ in rows]
    assert all(y>x for x,y in zip(ys,ys[1:]))
    for s in sections:
        labels=re.findall(r"identifier: 'tutorialSection_"+re.escape(s["title"])+r"', label: '([^']*)'",text)
        assert s["caption"] in labels and all(x in labels for x in s["content"].split("\n\n") if x),s["image"]
    return rows

print("课号","1412帧前缀","精讲ID","序列token","图集页","图片键","标题","图注","打点X","打点Y","杆速","开关图集前后共同按钮框","1412全屏页证据",sep="\t")
images=set()
for code in ["c010","c012","c026","c042","c058","c081"]:
    drill="drill_"+code
    path,=(res/"Drills").glob("*/"+drill+".json")
    lesson=load(frozen(path))
    assert lesson["id"]==drill
    languages=[]
    for lang in ["en","zh-Hant"]:
        copy=load(frozen(res/"LanguagePilot"/f"CueDrill-{drill}-{lang}.json"))
        assert copy["sourceSHA256"]==sha(path)
        languages.append(copy["strings"])
    tutorial=lesson["tutorial"]
    forms=tutorial.get("formations",[tutorial])
    for i,(form,dose) in enumerate(zip(forms,lesson["sets"]["perFormation"],strict=True),1):
        token=dose["token"]
        board,=(res/"DrillBoards").glob(drill+"__"+token+"-*.json")
        assert frozen(board).read_bytes()==(Path("content/position_play/sequences")/board.name).read_bytes()
        steps=load(board)["steps"]
        sections=[s for s in form["sections"] if s.get("image")]
        assert len(sections)==len(steps)+1
        key=f"{code}-form-{i}"
        before,opened,shot,after=[tree(key+"-"+stage) for stage in ("poster","opened","shot","article-return")]
        initial=controls(before,sections)
        assert controls(after,sections)==initial
        if len(forms)>1:
            assert all(f"label: '{form['title']}', Selected" in s for s in [before,after])
        for j,s in enumerate([opened,shot],1):
            assert f"identifier: 'tutorialMediaPosition', label: '{j} / {len(sections)}'" in s
        assert "tutorialMediaParams_"+sections[1]["image"]+"'" in shot
        assert "tutorialMediaClose" not in after
        if i==1:
            for role in (["pro"] if code=="c058" else ["free","pro"]):
                route=code+"-"+role
                guide,scrolled,resumed=[tree(route+"-"+stage) for stage in ("guide","steps","resume")]
                assert controls(guide,sections)!=controls(scrolled,sections)
                assert f"identifier: 'training.tutorial.open', label: '{lesson['nameZh']}," in resumed
                assert "identifier: 'activeTrainingSetProgress'" in resumed
        prefix=drill+("_"+token if len(forms)>1 else "")
        for j,s in enumerate(sections):
            image=s["image"]
            assert image==prefix+("_initial" if j==0 else f"_s{j:02d}")
            frozen(res/"TutorialFigures"/(image+".heic"))
            assert image not in images
            images.add(image)
            for strings in languages:
                assert all(strings.get(f"tutorial/{token}/{image}/{field}") for field in ("title","caption"))
            params=["-"]*3
            if j:
                step=steps[j-1]["shot"]
                assert s["caption"].startswith(f"第{j}杆")
                params=[step[k] for k in ("spinX","spinY","velocity")]
                assert params==[s["params"][k] for k in ("spinX","spinY","velocity")]
            print(code,key,form.get("id","单形"),token,j+1,image,s["title"],s["caption"],*params,
                  initial[j][0],["1/N","2/N+参数键"][j] if j<2 else "仅正文",sep="\t")
assert len(images)==61 and len(resources)==89 and len(pairs)==73
