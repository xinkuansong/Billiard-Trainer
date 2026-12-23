"""Render a dimension chart to stdout. All outlines show playing rectangles only."""
import csv
from pathlib import Path
from html import escape

with Path(__file__).with_name("sizes.csv").open(encoding="utf-8") as source:
    rows = list(csv.DictReader(source))
print('<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 1160 680" width="1160" height="680">')
print('<rect width="1160" height="680" fill="#f4f2eb"/><g font-family="Helvetica Neue, Arial, sans-serif" fill="#173d39">')
def label(x,y,value,size=18,bold=400,fill="#173d39"):
    print(f'<text x="{x}" y="{y}" font-size="{size}" font-weight="{bold}" fill="{fill}">{escape(value)}</text>')
label(36,46,"CuePhys   /   American pool",27,700)
label(36,76,"Playing areas at one scale    ·    dimensions in mm    ·    57.15 mm ball",18)
for i,r in enumerate(rows):
    cx, cy = 204+(i%3)*375,208+(i//3)*272
    scale=.13
    w,h=scale*float(r["length_mm"]),scale*float(r["width_mm"])
    print(f'<rect x="{cx-w/2}" y="{cy-h/2}" width="{w}" height="{h}" fill="#17695e"/>')
    for side in (-1,1):
        for station in (-3,-2,-1,1,2,3):
            print(f'<circle cx="{cx+station*w/8}" cy="{cy+side*(h/2+6)}" r="2" fill="#9c6d26"/>')
        for station in (-1,0,1):
            print(f'<circle cx="{cx+side*(w/2+6)}" cy="{cy+station*h/4}" r="2" fill="#9c6d26"/>')
    print(f'<circle cx="{cx}" cy="{cy}" r="{scale*28.575}" fill="#fffaf0"/>')
    label(cx-165,cy+120,r["id"]+"    /    "+r["label"],20,700)
    label(cx-165,cy+146,r["length_mm"]+" × "+r["width_mm"]+"     ·     "+r["length_in"]+" × "+r["width_in"]+" in",16)
label(37,662,"Gold dots mark rail divisions only. Rail widths, sight offsets, pocket cuts and cabinet dimensions are excluded.",15)
print('</g></svg>')
