"""Blender -b -t 3 --python tools/assetgen/station_props.py -- /tmp/ph game/assets/props"""
import bpy as b, sys, pathlib
src,out=map(pathlib.Path,sys.argv[sys.argv.index('--')+1:])
for name in 'power_box_01 industrial_wall_lamp retro_multimeter rubber_boots medical_box metal_tool_chest vintage_binocular hand_truck pipe_wrench metal_trash_can old_military_crate'.split():
 b.ops.wm.read_factory_settings(use_empty=True)
 b.ops.import_scene.gltf(filepath=str(src/name/(name+'.gltf')))
 objs=[o for o in b.context.scene.objects if o.type=='MESH']
 print('INPUT',name,[o.name for o in objs],flush=True)
 b.ops.object.select_all(action='DESELECT')
 for o in objs:o.select_set(True)
 b.context.view_layer.objects.active=objs[0]
 b.ops.object.parent_clear(type='CLEAR_KEEP_TRANSFORM')
 if len(objs)>1:b.ops.object.join()
 o=b.context.object
 b.ops.object.transform_apply(location=True,rotation=True,scale=True)
 if len(o.data.polygons)>9500:
  mod=o.modifiers.new('Game LOD','DECIMATE');mod.ratio=9500/len(o.data.polygons);b.ops.object.modifier_apply(modifier=mod.name)
 for im in b.data.images:
  if im.size[0]>512:im.scale(512,512)
  if im.source=='FILE':im.pack()
 b.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),use_selection=True,export_format='GLB',export_image_format='JPEG',export_jpeg_quality=83)
 print('PACKED',name,tuple(round(x,3) for x in o.dimensions),flush=True)
