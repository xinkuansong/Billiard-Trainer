"""Offline arithmetic for the planning sheet. No mesh or simulation is read."""
import csv
from decimal import Decimal as D
from pathlib import Path

root = Path(__file__).resolve().parent
inch = D("25.4")
with (root / "sizes.csv").open(encoding="utf-8") as source:
    rows = list(csv.DictReader(source))
expected = {100, 92, 88, 79, 78, 76}
assert len(rows) == len(expected) and {int(r["length_in"]) for r in rows} == expected
for r in rows:
    length, width, pitch = (D(r[k]) for k in ("length_mm", "width_mm", "pitch_mm"))
    assert r["id"] == f'US{int(r["length_in"]):03d}'
    assert length == D(r["length_in"])*inch == width*2 == pitch*8
    assert width == D(r["width_in"])*inch == pitch*4
    # Plan-view reference stations, before the sight offset into the cap.
    stations = {(i*pitch, s*width/2) for i in (-3,-2,-1,1,2,3) for s in (-1,1)}
    stations |= {(s*length/2, i*pitch) for i in (-1,0,1) for s in (-1,1)}
    assert len(stations) == 18 and all((-x,-z) in stations for x,z in stations)
    for u,v in [(D(0),D(0)), (D(1),D(".5")), (D(".5"),D(".25")), (D(".76"),D(".13"))]:
        x,z = (u-D(".5"))*length,(v-D(".25"))*2*width
        # Scene metres, bed origin → Blender Z-up → Scene Y-up.
        bx,by,bz = x/1000,-z/1000,D("0.028575")
        sx,sy,sz = bx,bz,-by
        assert (sx*1000,sz*1000,sy*1000) == (x,z,D("28.575"))
        assert ((x+length/2)/length,(z+width/2)/(2*width)) == (u,v)
    print(r["id"],length,width,pitch,"mm / 18 stations / 4 round trips")
print("WPA mm", [D(i)*inch for i in ["4.5","4.625","5","5.125","1","2.25",".375","3.6875","11.5","29.25","31"]])
print("nose mm", [D("57.15")*D(i) for i in [".625",".635",".645"]])
print("P9 outer in to mm", [D(i)*inch for i in [115,65,32]])
print("scaled 78/100 ball, corner mm", [D(i)*D(".78") for i in ["57.15","114.3"]])
print("100 corner lip setback mm", D("114.3")/D(2).sqrt())
