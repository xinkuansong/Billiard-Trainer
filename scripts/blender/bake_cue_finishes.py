"""Bake the shared chalk and leather atlas for all ten cue styles.
Blender 4.5: blender -b -t 4 --python-exit-code 1 -P scripts/blender/bake_cue_finishes.py -- OUTPUT
Only the staged tip map is written. Leave all source assets untouched.
"""
from pathlib import Path
import sys
import bpy
import bmesh

root = Path(__file__).resolve().parents[2]
out = Path(sys.argv[sys.argv.index('--') + 1]).resolve()
out.mkdir(exist_ok=True, parents=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
bpy.ops.wm.usd_import(filepath=str(root / 'CuePhys/Resources/ModelTrial20261010_CueUV.usdz'),
                      import_textures_mode='IMPORT_PACK')
cue, = [o for o in bpy.data.objects if o.type == 'MESH']
mesh = cue.data
tip = mesh.materials.find('PiTou')
assert tip >= 0
bm = bmesh.new()
bm.from_mesh(mesh)
bmesh.ops.delete(bm, geom=[f for f in bm.faces if f.material_index != tip], context='FACES')
bmesh.ops.delete(bm, geom=[v for v in bm.verts if not v.link_faces], context='VERTS')
bm.to_mesh(mesh)
bm.free()
scene = bpy.context.scene
scene.render.engine = 'CYCLES'
scene.cycles.samples = 2
scene.render.image_settings.color_mode = 'RGB'
scene.render.bake.margin_type = 'EXTEND'


def connect(value, socket):
    if isinstance(value, bpy.types.NodeSocket):
        links.new(value, socket)
    else:
        socket.default_value = value


def math_node(op, a, b):
    n = nodes.new('ShaderNodeMath')
    n.operation = op
    connect(a, n.inputs[0])
    connect(b, n.inputs[1])
    return n.outputs[0]


def add(a, b):
    return math_node('ADD', a, b)


def scale(a, b):
    return math_node('MULTIPLY', a, b)


def noise(vector, frequency, detail=2):
    stretch = nodes.new('ShaderNodeVectorMath')
    stretch.operation = 'MULTIPLY'
    connect(vector, stretch.inputs[0])
    connect(frequency, stretch.inputs[1])
    n = nodes.new('ShaderNodeTexNoise')
    connect(stretch.outputs[0], n.inputs['Vector'])
    n.inputs['Scale'].default_value = 1
    n.inputs['Detail'].default_value = detail
    n.inputs['Roughness'].default_value = 0.64
    return add(n.outputs['Fac'], -0.5)


def mix(a, b, weight, operation='MIX'):
    n = nodes.new('ShaderNodeMixRGB')
    n.blend_type = operation
    for i, v in enumerate((weight, a, b)):
        connect(v, n.inputs[i])
    return n.outputs[0]


def srgb(r, g, b):
    return tuple(((c / 255 + .055) / 1.055) ** 2.4 for c in (r, g, b)) + (1,)


def prepare(obj):
    bpy.ops.object.select_all(action='DESELECT')
    obj.select_set(True)
    bpy.context.view_layer.objects.active = obj
    material = bpy.data.materials.new('Bake')
    material.use_nodes = True
    obj.data.materials.clear()
    obj.data.materials.append(material)
    for f in obj.data.polygons:
        f.material_index = 0
    return material.node_tree.nodes, material.node_tree.links


def bake(name, size, signal):
    image = bpy.data.images.new(name, width=size, height=size, alpha=False)
    image.colorspace_settings.name = 'sRGB'
    output = nodes.get('Material Output').inputs['Surface']
    emit = nodes.new('ShaderNodeEmission')
    connect(signal, emit.inputs['Color'])
    connect(emit.outputs[0], output)
    dest = nodes.new('ShaderNodeTexImage')
    dest.image = image
    nodes.active = dest
    bpy.ops.object.bake(type='EMIT', margin=8, use_clear=True)
    image.filepath_raw = str(out / (name + '.png'))
    image.file_format = 'PNG'
    image.save()


nodes, links = prepare(cue)
# Generated coordinates on the isolated leather mesh. Local +Y points at the ball.
xyz = nodes.new('ShaderNodeTexCoord').outputs['Generated']
separate = nodes.new('ShaderNodeSeparateXYZ')
connect(xyz, separate.inputs[0])
height = separate.outputs['Y']
grain = noise(xyz, (96, 68, 96), 1)
clusters = noise(xyz, (19, 14, 19))
dust = noise(xyz, (5, 4, 5))
fibres = noise(xyz, (35, 83, 35), 1)
layers = noise(xyz, (2, 21, 2), 1)
# Flecks of chalk roll over the shoulder. No hard color boundary at a UV seam.
coverage = add(height, add(scale(dust, .18), add(scale(clusters, .22), scale(grain, .28))))
ramp = nodes.new('ShaderNodeMapRange')
ramp.interpolation_type = 'SMOOTHSTEP'
connect(coverage, ramp.inputs['Value'])
ramp.inputs['From Min'].default_value = .69
ramp.inputs['From Max'].default_value = .91
powder = ramp.outputs[0]
leather = mix(srgb(88, 94, 101), add(1, add(scale(fibres, 2.8), scale(layers, 1.45))), 1, 'MULTIPLY')
# C2. Blend the blue over the rounded shoulder (normalized height .7913)
# while retaining the pale dust and pressed leather on the side wall.
cap = nodes.new('ShaderNodeMapRange')
cap.interpolation_type = 'SMOOTHSTEP'
connect(add(height, add(scale(clusters, .045), scale(grain, .035))), cap.inputs['Value'])
cap.inputs['From Min'].default_value = .748
cap.inputs['From Max'].default_value = .824
pigment = mix(srgb(218, 234, 248), srgb(70, 146, 210), cap.outputs[0])
chalk = mix(pigment, add(.96, add(scale(grain, 1.65), scale(clusters, .95))), 1, 'MULTIPLY')
bake('CueTip_generated', 1024, mix(leather, chalk, powder))
