"""Read-only joins on the archived W27 GPU capture and November CPU stacks."""
from collections import Counter
from contextlib import redirect_stdout
from hashlib import sha256
from io import StringIO
from pathlib import Path
import json
import runpy
import struct

HERE = Path(__file__).resolve().parent
if HERE.parents[2] != Path.cwd() or not __debug__:
    raise RuntimeError("Run from the repository root with assertions enabled")


def lighting():
    # Keep map_capture's UUID, shader source, index counts and attachment checks.
    with redirect_stdout(StringIO()):
        r = runpy.run_path(str(HERE.parent / "w27/map_capture.py"))
    u, name, block = (r[k] for k in ("u", "name", "block"))
    cmd, res = r["cmd"], r["res"]
    out = []
    for stage in (1, 3):
        start = r["starts"][stage]
        desc = cmd[start][3]
        encoder = u(desc, 32)
        updates = {u(d,8): name(d,16) for _,tag,_,d in cmd[:start] if tag == -10240 and u(d) == u(desc)}
        slot, lights, shadows, balls = {}, {}, [], []
        textures = {}
        draw = 0
        for _,tag,sig,d in cmd[start+1:]:
            if u(d) != encoder:
                break
            if tag == -16279:
                ps = u(d, 8)
            if tag == -16263:
                slot[u(d,24)] = u(d,8), u(d,16)
            if tag == -16261:
                textures[u(d,16)] = u(d,8)
            if tag == -16260:
                n = int(sig.split(b'@')[1].split(b't')[0])
                first = u(d,8+n*8)
                for i in range(n):
                    textures[first+i] = u(d,8+8*i)
            if tag != -16248:
                continue
            draw += 1
            bindings = {e[12:].split(b'\0')[0] for _,t,_,e in res if t == -12272 and len(e)>12 and u(e)==ps}
            if not ({b'u_shadowTexture0', b'filteredRoom'} & bindings):
                continue
            pipeline = block(r['pipelines'][ps])
            library = r['libraries'][r['functions'][u(pipeline,16)]].decode()
            source = (r['trace']/library).read_text()
            if b'u_shadowTexture0' in bindings:
                def location(key):
                    rows = [e for _,t,_,e in res if t == -12272 and len(e)>12 and u(e)==ps
                            and e[12:].split(b'\0')[0] == key]
                    locs = {struct.unpack_from('<I', e, 12+((len(key)+4)//4)*4+20)[0] for e in rows}
                    loc, = locs
                    return loc

                assert location(b'scn_lights') == 3
                sampler = location(b'u_shadowTexture0')
                assert textures[sampler] == u(block(b'3E6826ED020127F0'),24)
                addr, offset = slot[3]
                data = block(updates[addr])
                assert offset == 2304
                assert 'add_spot(scn_lights[0], u_shadowTexture0, u_shadowKernel, 8)' in source
                assert 'add_directional(scn_lights[2])' in source
                key = updates[addr].decode()
                lights[key] = [dict(rgba=struct.unpack_from('<4f',data,offset+256*i),
                                    typeAndFalloffAndSamples=struct.unpack_from('<3B',data,offset+256*i+52))
                               for i in range(4)]
                shadows.append(dict(draw=draw, library=library, buffer=key, shadowSlot=sampler))
            if b'filteredRoom' in bindings and b'reflectionResponse' in bindings and u(d,16) == 8640:
                assert 'v62PanelDiffuse(float3(p.x,0.8,p.z),float3(0,1,0))' in source
                assert 'v62PanelDiffuse(p,n)/3.14159265+env' in source
                balls.append([draw, library])
        assert draw == 83 and len(lights) == 1
        out.append(dict(shadowPass=r['passes'][stage-1]['xcode'], mainPass=r['passes'][stage]['xcode'],
                        shadowReaders=shadows, lightBuffers=lights, filteredBallDraws=balls))
    return out


def cpu():
    folder = Path("output/render-regression-20261126/wireless/cpu-aim-01")
    hashes = {}

    def read(filename):
        data = (folder / filename).read_bytes()
        hashes[filename] = sha256(data).hexdigest()
        return data

    start = json.loads(read("metadata.json"))["startHostUnix"]
    snap = json.loads(read("stackshot.json"))
    base = snap["mach_timebase_info"]
    factor = base["numer"]/base["denom"]/1e9
    buckets = Counter()
    symbols = ["PositionPlayShotSolver.solve(", "EventDrivenEngine.findNextEvent(",
               "CollisionDetector.ballCircularCushionTime(", "QuarticSolver.boundedRealRoots(",
               "EventCache.getBallCushion("]
    for line in read("app-samples.jsonl").splitlines():
        r = json.loads(line)
        t = snap['usecs_since_epoch']/1e6 + (r['timestamp']-snap['mach_absolute_time'])*factor - start
        if 40 <= t < 80:
            buckets["all"] += 1
            stack = r["appSymbols"]
            seen = {name for name in symbols if any(name in label for label in stack)}
            buckets.update(sorted(seen))
            if symbols[3] in seen and all(k in seen for k in (symbols[0],symbols[2])):
                buckets["boundedInArcInSolve"] += 1
    return dict(window=[40,80], sha256=hashes, inclusiveSamples=buckets)


def w22():
    base = Path("output/performance-daily-wave22-20261212")
    source = base / "cause/PID83920-TIMELINE.json"
    timeline = json.loads(source.read_bytes())
    assert timeline["pid"] == 83920 and not timeline["performanceAccepted"]
    hashes = {}
    for filename in ["EventDrivenEngine", "QuarticSolver", "EventCache", "CollisionDetector"]:
        file = Path("CuePhys/Core/Physics") / (filename+".swift")
        old = (base/"diagnostic-r1/source"/file).read_bytes()
        hashes[filename] = dict(frozen=sha256(old).hexdigest(), current=sha256(file.read_bytes()).hexdigest())
    marks = {x["payload"]["detail"]: x["traceNs"] for x in timeline["events"]}
    intervals = []
    for i, label in enumerate(("first-burst","warm-same-VM-burst")):
        lo = marks[f"burst={i} phase={label}"]
        hi = marks[f"burst={i} phase=release-and-wait-current"]
        assert lo < hi
        counts = Counter()
        for x in timeline["samples"]:
            if x["process"]["pid"] == 83920 and x["state"] == "Running" and lo <= x["traceNs"] < hi:
                names = [f.get("name", "") for f in x["frames"]]
                def has(s):
                    return any(s in n for n in names)
                if has("PositionPlayShotSolver.solve("):
                    counts["solving"] += 1
                    counts["arcAndBounded"] += int(has("ballCircularCushionTime(") and has("boundedRealRoots("))
                    counts["cushionKeyAccess"] += int(has("getBallCushion("))
        intervals.append(dict(startNs=lo, endNs=hi, counts=counts))
    return dict(source=source.name, accepted=timeline["performanceAccepted"], files=hashes, drag=intervals)


print(json.dumps(dict(cpu=cpu(), lighting=lighting(), simulator=w22()), indent=2, allow_nan=False))
