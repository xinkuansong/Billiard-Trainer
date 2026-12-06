"""Rebuild only cue UVs from the current production mesh; never regenerate textures.
Run Blender --background --python-exit-code 1 --python scripts/blender/rebuild_cue_uv.py -- --output OUTPUT_DIRECTORY.
The candidate is not installed automatically. Verify in SceneKit, then update the
ModelAssetTrial content identity when replacing the packaged CueUV asset.
"""
import bpy, pathlib, math, sys, json, hashlib, argparse
root=pathlib.Path(__file__).resolve().parents[2]
parser=argparse.ArgumentParser()
parser.add_argument('--output',type=pathlib.Path,required=True)
args=parser.parse_args(sys.argv[sys.argv.index('--')+1:] if '--' in sys.argv else [])
source=root/'CuePhys/Resources/ModelTrial20261010_TaiQiuZhuo.usdz'
out=args.output.resolve();out.mkdir(parents=True,exist_ok=True)
bpy.ops.wm.read_factory_settings(use_empty=True)
print('BLENDER',bpy.app.version_string)
print('USD_EXPORT',sorted(bpy.ops.wm.usd_export.get_rna_type().properties.keys()))
bpy.ops.wm.usd_import(filepath=str(source),import_textures_mode='IMPORT_PACK')
objects=[o for o in bpy.data.objects if o.type=='MESH' and any(m and m.name=='White_Wood' for m in o.data.materials)]
assert len(objects)==1,[(o.name,[m.name for m in o.data.materials]) for o in objects]
o=objects[0]
for other in list(bpy.data.objects):
 if other!=o:bpy.data.objects.remove(other,do_unlink=True)
mesh=o.data;positions=[tuple(v.co) for v in mesh.vertices];faces=[tuple(p.vertices) for p in mesh.polygons];names=[m.name for m in mesh.materials]
lo=min(v.co.y for v in mesh.vertices);hi=max(v.co.y for v in mesh.vertices);cz=(min(v.co.z for v in mesh.vertices)+max(v.co.z for v in mesh.vertices))/2
uv=mesh.uv_layers[0];uv.name='st'
for face in mesh.polygons:
 if names[face.material_index] not in ['White_Wood','black_2']:continue
 values=[]
 for i in face.loop_indices:
  p=mesh.vertices[mesh.loops[i].vertex_index].co
  values.append(((math.atan2(p.z-cz,p.x)/(2*math.pi)+.5)%1,(p.y-lo)/(hi-lo)))
 seam=max(p[0] for p in values)-min(p[0] for p in values)>.5
 for i,(u,v) in zip(face.loop_indices,values):uv.data[i].uv=(u+1 if seam and u<.5 else u,v)
sys.path.insert(0,str(root/'scripts/blender'))
from cue_ferrule_finish import finish_ferrule
ferrule=finish_ferrule(o)
assert positions==[tuple(v.co) for v in mesh.vertices]
assert faces==[tuple(p.vertices) for p in mesh.polygons]
for i,name in enumerate(names):
 old=mesh.materials[i];old.name='Source_'+name
 m=bpy.data.materials.new(name);m.use_nodes=True;mesh.materials[i]=m
bpy.ops.object.select_all(action='DESELECT');o.select_set(True);bpy.context.view_layer.objects.active=o
bpy.ops.wm.save_as_mainfile(filepath=str(out/'cue-uv-source.blend'))
bpy.ops.wm.usd_export(filepath=str(out/'CueUV.usdz'),selected_objects_only=True,export_animation=False,export_materials=True,export_uvmaps=True,export_normals=True,export_textures=False)
(out/'generation.json').write_text(json.dumps({'blender':bpy.app.version_string,'sourceSHA256':hashlib.sha256(source.read_bytes()).hexdigest(),'vertices':len(positions),'polygons':len(faces),'materials':names,'ferrule':ferrule,'candidateSHA256':hashlib.sha256((out/'CueUV.usdz').read_bytes()).hexdigest()},indent=2))
