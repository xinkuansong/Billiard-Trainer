"""Render the five selected break finishes on the production CueUV mesh.
Run after build_break_cue.py with Blender 4.5 --background --factory-startup.
The existing red finish and chalk are inputs. Only new files are generated.
"""
import bpy
import numpy as np
from pathlib import Path
from mathutils import Vector, Matrix
from math import pi
A = Path(__file__).resolve().parents[2] / 'CuePhys/Resources'
D = A / 'CueStyles'
names = ['Cue_break', 'Cue_breakObsidian', 'Cue_breakAurora', 'Cue_breakThunder', 'Cue_breakPolar']
# Sample the approved patterns at twice the shipped resolution on both axes.
w, h = (512, 8192)
v, u = np.mgrid[0:h, 0:w].astype(np.float32)
u = (u + 0.5) / w
v = (v + 0.5) / h
tau = 2 * np.pi

def save(name, pixels, color_space):
    rgba = np.ones((h // 2, w // 2, 4), np.float32)
    rgba[:, :, :3] = pixels.reshape(h // 2, 2, w // 2, 2, -1).mean(axis=(1, 3))
    image = bpy.data.images.new(name, width=w // 2, height=h // 2, alpha=False)
    image.colorspace_settings.name = color_space
    image.pixels.foreach_set(rgba.ravel())
    image.file_format = 'PNG'
    image.filepath_raw = str(D / (name + '.png'))
    image.save()
    bpy.data.images.remove(image)

def wash(k, c, r=0.35):
    global rgb, rough
    a = np.clip(k, 0, 1)
    rgb += a[..., None] * (np.array(c, dtype=np.float32) - rgb)
    rough += a * (r - rough)

def band(x, y, c, r=0.35):
    wash((v >= x) & (v < y), c, r)

def line(x, t, c, r=0.3):
    wash(np.clip((t * 0.5 - np.abs(v - x)) * h + 0.5, 0, 1), c, r)

def diamond(x, dx, d, width, c, r=0.29):
    wash(0.5 + (1 - abs(v - x) / dx - abs(d) / width) * min(h * dx, width * w / 4), c, r)

def grad(x, y):
    a = np.clip((v - x) / (y - x), 0, 1)
    return a * a * (3 - 2 * a)

def weave(n, m, p):
    a, b = (u * n + v * m, u * n - v * m)
    return np.where((np.floor(a) + np.floor(b)) % 4 < 2, np.cos(tau * a), np.cos(tau * b)) * p + np.sin(tau * (a + b)) * p * 0.3
black = (12, 15, 20)
silver = (209, 218, 226)
gun = (101, 115, 128)
cyan = (78, 229, 255)
blue = (19, 90, 186)
gold = (255, 192, 11)
snow = (222, 227, 232)

def grip(end, tone, density):
    mask = (v < end) & (v > 0.043)
    wash(mask, tone, 0.56)
    groove = np.sin(tau * (u * 18 + density * v)) * np.sin(tau * (u * 18 - density * v))
    rgb[mask] += groove[mask, None] * 7
    rough[mask] += groove[mask] * 0.12

def build(i):
    global rgb, rough
    d = (u * 4 + 0.5) % 1 - 0.5
    f = weave(24, 550, 6)
    rgb = np.array([28, 33, 39], np.float32) + f[..., None]
    rough = 0.435 + 0.007 * f
    band(0, 0.043, black)
    if i == 2:
        rgb *= 0.73
        rough += 0.12
        grip(0.29, (20, 22, 24), 430)
        wash((v > 0.302) & (v < 0.495), (32, 36, 40), 0.28)
        for shift in (0.0, 0.5):
            q = (u * 4 + 0.5 + shift) % 1 - 0.5
            for dx, width, col in [(0.088, 0.456, (128, 143, 158)), (0.083, 0.409, black), (0.078, 0.363, (60, 70, 80)), (0.076, 0.337, (15, 18, 23))]:
                diamond(0.397, dx, q, width, col)
        for x in [0.397]:
            diamond(x, 0.037, d, 0.186, (141, 156, 172))
            diamond(x, 0.033, d, 0.149, black)
            diamond(x, 0.015, d, 0.066, (88, 100, 115))
        for x in [0.028, 0.296, 0.498, 0.967]:
            band(x - 0.006, x + 0.006, black)
            line(x, 0.0039, (88, 97, 108), 0.235)
            for a in [-0.004, 0.004]:
                line(x + a, 0.0008, (166, 174, 183))
        band(0.977, 1, (10, 12, 15), 0.51)
        for j in range(6):
            line(0.979 + j * 0.0018, 0.00055, (66, 73, 82), 0.28)
        line(0.9888, 0.0008, silver)
    if i == 3:
        grip(0.295, (17, 28, 44), 665)
        wash(grad(0.53, 0.96), (14, 58, 100), 0.34)
        wash(grad(0.88, 0.975), (26, 148, 203), 0.31)
        band(0.296, 0.502, (10, 26, 56))
        for j in range(3):
            x = 0.302 + j * 0.02
            y = 0.48 + j * 0.004
            p = np.clip((v - x) / (y - x), 0, 1)
            q = (u * 3 + p * 1.18 + j * 0.22 + 0.5) % 1 - 0.5
            width = 0.28 * np.maximum(0, np.sin(p * np.pi)) ** 1.2
            wash((abs(q) < width) & (v > x) & (v < y), [(11, 81, 175), (18, 161, 208), (119, 245, 253)][j])
            wash((abs(q - width) < 0.014) & (p > 0) & (p < 1), silver, 0.25)
        for x in [0.029, 0.297, 0.496]:
            line(x, 0.01, black)
            line(x, 0.006, blue)
            line(x, 0.0026, cyan)
            line(x - 0.006, 0.001, silver)
            line(x + 0.006, 0.001, silver)
        for off, col, width in [(0, silver, 0.001), (0.003, cyan, 0.004), (0.009, (14, 58, 105), 0.005), (0.013, cyan, 0.0014)]:
            line(0.96 + off + 0.004 * np.sin(tau * u * 3), width, col)
        band(0.98, 1, (12, 35, 58))
        line(0.983, 0.0021, cyan)
        line(0.988, 0.0009, silver)
        for x in [0.012, 0.016]:
            line(x, 0.0016, cyan)
    if i == 4:
        grip(0.29, (26, 27, 28), 360)
        band(0.29, 0.498, black)
        for x in [0.032, 0.296, 0.494, 0.965]:
            line(x, 0.01, black)
            line(x, 0.005, gold)
            line(x - 0.005, 0.0009, silver)
        for x in [0.01, 0.015, 0.02]:
            line(x, 0.0028, gold)
        for j in range(3):
            line(0.308 + j * 0.0085 + d * 0.011, 0.0047, gold)
        t = (v - 0.339) / 0.144
        mask = (t >= 0) & (t < 1)
        wave = np.interp(t, [0, 0.32, 0.39, 0.63, 0.7, 1], [0.31, -0.23, 0.18, -0.29, 0.12, -0.23])
        thick = np.interp(t, [0, 0.32, 0.39, 0.63, 0.7, 1], [0.24, 0.165, 0.135, 0.12, 0.08, 0.0])
        wash(mask * np.clip(0.5 + (thick * 0.23 - abs(d - wave + 0.27)) * 110, 0, 1), silver)
        wash(mask * np.clip(0.5 + (thick - abs(d - wave)) * 110, 0, 1), gold)
        band(0.969, 1, (20, 20, 20))
        line(0.974 + ((u * 4 + 0.5) % 1 - 0.5) * 0.005, 0.0038, gold)
        line(0.98 + ((u * 4 + 0.5) % 1 - 0.5) * 0.005, 0.0027, gold)
        line(0.989, 0.001, gold)
    if i == 5:
        grip(0.291, (17, 21, 27), 470)
        band(0.295, 0.51, (19, 22, 26))
        wash(grad(0.501, 0.502), snow, 0.31)
        rgb += (v > 0.51)[..., None] * (f[..., None] * 0.42)
        q = np.abs(d)
        for a, b, col in [(0.187, 0.41, silver), (0.181, 0.39, black), (0.171, 0.36, snow), (0.115, 0.24, black)]:
            wash((v > 0.303) * np.clip(0.5 + ((1 - np.clip((v - 0.303) / a, 0, 1)) ** (1 / 0.72) * b - q) * 118, 0, 1) * (v < 0.303 + a), col)
        for a, b, col in [(0.115, 0.4, gun), (0.111, 0.375, black), (0.104, 0.345, silver), (0.1, 0.33, black)]:
            wash((v < 0.489) & (v > 0.489 - a * (1 - ((0.5 - q) / b) ** 0.87)), col)
        diamond(0.347, 0.029, d, 0.082, silver)
        for x in [0.033, 0.297, 0.496]:
            line(x, 0.01, silver)
            line(x, 0.007, black)
            line(x, 0.0022, snow)
        line(0.012, 0.0022, snow)
        band(0.966, 0.975, black)
        line(0.968, 0.001, silver)
        line(0.973, 0.001, silver)
        line(0.982, 0.0015, gun)
        line(0.987, 0.00075, black)
    save(names[i - 1], np.clip(rgb / 255, 0, 1), 'sRGB')
    save(names[i - 1] + '_roughness', rough[..., None], 'Non-Color')
for i in range(2, 6):
    build(i)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.wm.usd_import(filepath=str(A / 'ModelTrial20261010_CueUV.usdz'), import_textures_mode='IMPORT_PACK')
s = bpy.context.scene
cue, = [o for o in s.objects if o.type == 'MESH' and 'PiTou' in o.data.materials]
p = bpy.context.preferences.addons['cycles'].preferences
p.refresh_devices()
metal = any((d.type == 'METAL' for d in p.devices))
if metal:
    p.compute_device_type = 'METAL'
    p.refresh_devices()
for dev in p.devices:
    dev.use = dev.type == ('METAL' if metal else 'CPU')
s.render.engine = 'CYCLES'
s.cycles.device = 'GPU' if metal else 'CPU'
s.cycles.samples = 22
s.cycles.use_denoising = True
s.cycles.max_bounces = 3
s.cycles.diffuse_bounces = 1
s.view_settings.view_transform = 'AgX'
s.view_settings.look = 'AgX - Medium High Contrast'
s.world = bpy.data.worlds.new('Studio')
s.world.use_nodes = True
bg = s.world.node_tree.nodes.get('Background')
bg.inputs[0].default_value = (0.66, 0.77, 0.9, 1)
bg.inputs[1].default_value = 0.24

def mat(name, color, rough=0.4, texture=None, roughMap=None, bump=None):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    nt = m.node_tree
    pr = nt.nodes.get('Principled BSDF')
    inp = pr.inputs
    inp['Base Color'].default_value = (*color, 1)
    inp['Roughness'].default_value = rough
    if texture:

        def tex(path, data):
            n = nt.nodes.new('ShaderNodeTexImage')
            n.image = bpy.data.images.load(str(path), check_existing=True)
            if data:
                n.image.colorspace_settings.name = 'Non-Color'
            return n.outputs['Color']
        alb = tex(texture, False)
        nt.links.new(alb, inp['Base Color'])
        if roughMap:
            r = tex(roughMap, True)
            nt.links.new(r, inp['Roughness'])
            inp['Coat Weight'].default_value = 0.2 if name != 'shaft2' else 0.075
            inp['Coat Roughness'].default_value = 0.32
    if bump:
        n = nt.nodes.new('ShaderNodeTexNoise')
        tc = nt.nodes.new('ShaderNodeTexCoord')
        nt.links.new(tc.outputs['Object'], n.inputs['Vector'])
        n.inputs['Scale'].default_value = bump[0]
        n.inputs['Detail'].default_value = 2
        b = nt.nodes.new('ShaderNodeBump')
        b.inputs['Strength'].default_value = bump[1]
        b.inputs['Distance'].default_value = bump[2]
        nt.links.new(n.outputs['Fac'], b.inputs['Height'])
        nt.links.new(b.outputs[0], inp['Normal'])
    return m
ferrule = mat('composite', (0.013, 0.016, 0.02), 0.52)
tip = mat('chalk', (0.1, 0.1, 0.1), 0.86, A / 'CueStyles/CueTip_generated.png', bump=(9000, 0.3, 4e-05))
cues = []
for j in range(1, 6):
    o = cue.copy()
    o.data = cue.data.copy()
    s.collection.objects.link(o)
    path = D / names[j - 1]
    wood = mat('shaft' + str(j), (0.1, 0.1, 0.1), 0.43, path.with_suffix('.png'), str(path) + '_roughness.png')
    for i, m in enumerate(o.data.materials):
        o.data.materials[i] = {'PiTou': tip, 'copp': ferrule}.get(m.name, wood)
    o.name = 'cue' + str(j)
    cues.append(o)
cue.hide_render = True

def aim(o, point):
    o.rotation_euler = (Vector(point) - o.location).to_track_quat('-Z', 'Y').to_euler()

def area(name, loc, target, size, power, col):
    light = bpy.data.lights.new(name, 'AREA')
    light.shape = 'RECTANGLE'
    light.size, light.size_y = size
    light.energy = power
    light.color = col
    o = bpy.data.objects.new(name, light)
    s.collection.objects.link(o)
    o.location = loc
    aim(o, target)
    return o
key = area('silk', (-0.5, 0, 0.58), (0, 0, 0), (0.33, 2.1), 12, (1, 0.97, 0.93))
fill = area('edge', (0.36, 0.1, 0.19), (0, 0, 0), (0.1, 2.0), 4, (0.6, 0.8, 1))
top = area('diffuse', (0.1, 0.84, 0.44), (0, 0.4, 0), (0.28, 0.7), 2.3, (0.95, 0.99, 1))
bpy.ops.mesh.primitive_plane_add(size=5)
floor = bpy.context.object
floor.data.materials.append(mat('slate', (0.022, 0.06, 0.061), 0.91, bump=(3700, 0.38, 0.00012)))
cam = bpy.data.cameras.new('comparison')
camera = bpy.data.objects.new('camera', cam)
s.collection.objects.link(camera)
s.camera = camera
cam.type = 'ORTHO'
cam.clip_start = 0.001
cam.clip_end = 20
cam.dof.use_dof = False
s.render.resolution_percentage = 100
s.render.image_settings.file_format = 'PNG'

def render(file, w, h):
    s.render.resolution_x = w
    s.render.resolution_y = h
    s.render.filepath = str(D / (file + '.png'))
    bpy.ops.render.render(write_still=True)
# Neutral cloth backdrop keeps the white and black shafts visible in both themes.
for i, o in enumerate(cues):
    for other in cues:
        other.hide_render = other != o
    o.location = (0, 0, 0.012 - 0.26812067)
    for label, center, span, pixels in [('preview', 0, 1.54, 1248), ('detail', -0.153, 0.377, 832), ('tip', 0.67, 0.143, 520)]:
        camera.location = (0, center, 1)
        camera.rotation_euler = (0, 0, pi / 2)
        cam.ortho_scale = span
        render(names[i] + '_' + label, pixels, 104)
