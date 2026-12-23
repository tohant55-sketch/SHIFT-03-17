"""Pack licensed Poly Haven props from downloaded glTF sources using Blender.
Usage: blender -b --python tools/assetgen/detail_props.py -- /tmp/shiftassets game/assets/station
One pillow (other variant excluded), thermos, fire extinguisher. Preserve proportions.
"""
import bpy as b, sys
from pathlib import Path
from mathutils import Vector
src,out=map(Path,sys.argv[sys.argv.index('--')+1:])
for name in ['throw_pillows_01','plastic_thermos','korean_fire_extinguisher_01']:
 b.ops.wm.read_factory_settings(use_empty=True)
 b.ops.import_scene.gltf(filepath=str(src/name/(name+'.gltf')))
 objs=[o for o in b.context.scene.objects if o.type=='MESH']
 if name=='throw_pillows_01':
  for o in objs:
   if not 'pillow01' in o.name: b.data.objects.remove(o,do_unlink=True)
  objs=[o for o in b.context.scene.objects if o.type=='MESH']
 b.ops.object.select_all(action='DESELECT')
 for o in objs:o.select_set(True)
 b.context.view_layer.objects.active=objs[0]
 if len(objs)>1:b.ops.object.join()
 o=b.context.object
 b.ops.object.transform_apply(location=True,rotation=True,scale=True)
 # Export GLB with the object's real material channels, downsample only embedded textures.
 for im in b.data.images:
  if im.size[0]>512:im.scale(512,512)
  if im.source=='FILE':im.pack()
 b.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_format='GLB',export_image_format='JPEG',export_jpeg_quality=85)
 print('packed',name,tuple(o.dimensions))
