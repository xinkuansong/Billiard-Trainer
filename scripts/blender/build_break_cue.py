"""Blender 4.5 background script. Generate only the break finish, never modify the mesh."""
from pathlib import Path
import bpy
import numpy as np

root = Path(__file__).resolve().parents[2]
out = root / "CuePhys/Resources/CueStyles"
w, h = 256, 4096
# Existing CueUV layout, from butt (0) to ferrule (.99437), around the cue (0 ... 1).
v, u = np.mgrid[0:h, 0:w].astype(np.float32)
v = (v + .5) / h
u = (u + .5) / w
tau = 2 * np.pi
# Woven graphite under a satin clear coat. Integer periods close the longitudinal seam.
a, b = (u * 32 + v * 760), (u * 32 - v * 760)
weave = np.where((np.floor(a) + np.floor(b)) % 4 < 2, np.sin(tau*a), np.sin(tau*b))
rgb = np.array([37, 42, 48], np.float32) + (weave*4 + 1.5*np.cos(tau*u*96))[..., None]
rough = .42 + .038*weave
red, silver, black = (232, 49, 29), (204, 211, 213), (16, 19, 24)


def paint(mask, color, finish=.32):
    rgb[mask] = color
    rough[mask] = finish


def band(start, end, color, finish=.32):
    paint((v >= start) & (v < end), color, finish)


# Ribbed grip, butt cap and joint.
band(0, .304, black, .57)
grip = (.045 < v) & (v < .291)
groove = np.cos(tau*(v*590 + u*2))
rgb[grip] += (6 + groove[grip]*5)[:, None]
rough[grip] += .07*groove[grip]
for p in (.035, .293, .491):
    band(p, p+.010, black)
    band(p+.001, p+.002, silver, .22)
    band(p+.004, p+.008, red)
band(.011, .014, red)
# Four tapered inlays on the forearm. A graphite channel separates the red and silver.
d = np.abs((u * 4 + .5) % 1 - .5)
for start, length, width, color in [(.304, .153, .43, black), (.304, .146, .39, silver),
                                     (.304, .134, .35, black), (.304, .116, .30, red),
                                     (.304, .067, .14, black)]:
    edge = (start + length*(1-d/width) - v) * width / length
    coverage = np.clip(.5 + edge*w/4, 0, 1) * (v >= start)
    rgb += coverage[...,None] * (color-rgb)
    rough += coverage * (.32-rough)
# Restrained joint chevrons and a matching sight ring near the tip.
for start, width, color in [(.471, .004, red), (.478, .0015, silver)]:
    x = v - d * .012
    paint((x >= start) & (x < start + width), color)
band(.960, .995, black)
band(.963, .964, silver, .24)
band(.967, .972, red)
band(.9735, .9745, red)
band(.989, .9902, silver, .24)


def save(name, pixels, color_space):
    rgba = np.ones((h,w,4), np.float32)
    rgba[:,:,:3] = pixels
    image = bpy.data.images.new(name, width=w, height=h, alpha=False)
    image.colorspace_settings.name = color_space
    image.pixels.foreach_set(rgba.ravel())
    image.file_format = 'PNG'
    image.filepath_raw = str(out / (name + '.png'))
    image.save()


save('Cue_break', rgb/255, 'sRGB')
save('Cue_break_roughness', rough[...,None], 'Non-Color')
