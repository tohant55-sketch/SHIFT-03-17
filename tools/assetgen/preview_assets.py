"""Render reusable material sets and the 35 GLB assets. blender -b -t 4 --python tools/assetgen/preview_assets.py -- /tmp/previews"""
from pathlib import Path
import bpy as b, sys, math
from mathutils import Vector
root=Path('game/assets').resolve()
out=Path(sys.argv[-1]);out.mkdir(exist_ok=True)
def reset():
 b.ops.wm.read_factory_settings(use_empty=True)
def render(label,cam,aim,width):
 s=b.context.scene
 b.ops.object.camera_add(location=cam);camera=b.context.object;s.camera=camera
 camera.rotation_euler=(aim-cam).to_track_quat('-Z','Y').to_euler()
 camera.data.type='ORTHO';camera.data.ortho_scale=width
 camera.data.clip_start=.001;camera.data.clip_end=1000
 s.world=b.data.worlds.new("Sky");s.world.color=(.145,.179,.205)
 for delta,energy,col in [((-1,-1.15,1.66),126,(1,.89,.76)),((.9,.45,1.42),85,(.6,.81,1))]:
  b.ops.object.light_add(type='AREA',location=aim+Vector(delta)*width);o=b.context.object;o.data.energy=energy*width**2;o.data.color=col;o.data.shape='DISK';o.data.size=width*1.25
  o.rotation_euler=(aim-o.location).to_track_quat('-Z','Y').to_euler()
 s.render.engine='CYCLES';s.cycles.samples=10;s.cycles.max_bounces=3;s.cycles.use_denoising=False;s.render.resolution_x=720;s.render.resolution_y=540;s.render.resolution_percentage=100
 s.render.image_settings.file_format='JPEG';s.render.image_settings.quality=93;s.render.filepath=str(out/(label+'.jpg'));b.ops.render.render(write_still=True)
for path in sorted(list(root.glob('*/*_Diffuse.jpg'))+list(root.glob('textures/*_albedo.png'))):
 reset();base=str(path).rsplit('_',1)[0]
 b.ops.mesh.primitive_cube_add(size=1,location=(0,0,0));o=b.context.object;o.scale=(1.34,.3,1.34);b.ops.object.transform_apply(location=False,rotation=False,scale=True)
 bevel=o.modifiers.new('Edges','BEVEL');bevel.width=.12;bevel.segments=14
 m=b.data.materials.new('Sample');m.use_nodes=True;o.data.materials.append(m)
 tree=m.node_tree;shader=tree.nodes['Principled BSDF']
 uv=tree.nodes.new('ShaderNodeTexCoord')
 for i,channel in enumerate(('Base Color','Normal','Roughness')):
  tex=tree.nodes.new('ShaderNodeTexImage');tex.projection='BOX';tex.projection_blend=.3
  tail=(('_Diffuse.jpg','_nor_gl.jpg','_Rough.jpg') if path.suffix=='.jpg' else ('_albedo.png','_normal.png','_roughness.png'))[i]
  tex.image=b.data.images.load(base+tail);tree.links.new(uv.outputs['Generated'],tex.inputs['Vector'])
  v=tex.outputs['Color']
  if i:tex.image.colorspace_settings.name='Non-Color'
  if i==1:
   n=tree.nodes.new('ShaderNodeNormalMap');n.inputs['Strength'].default_value=.55;tree.links.new(v,n.inputs['Color']);v=n.outputs['Normal']
  tree.links.new(v,shader.inputs[channel])
 render('PBR_'+path.parent.name+'_'+Path(base).name,Vector((1.7,-5,1.5)),Vector((0,0,0)),2.32)
for path in sorted(root.glob('*/*.glb')):
 reset();b.ops.import_scene.gltf(filepath=str(path));b.context.view_layer.update()
 pts=[o.matrix_world@Vector(v) for o in b.context.scene.objects if o.type=='MESH' for v in o.bound_box]
 if not pts:continue
 a=Vector(map(min,zip(*pts)));z=Vector(map(max,zip(*pts)));aim=(a+z)*.5
 direction=Vector((-.5,-1,.46))
 rot=direction.to_track_quat('Z','Y').inverted()
 q=[rot@(v-aim) for v in pts];w=2.15*max(max(abs(v.x),abs(v.y)*4/3) for v in q)
 if path.parent.name=='held':
  aim=Vector((0,-.045,-.032));w=.42
 if path.stem=='ad30':w=5.1
 render('GLB_'+path.stem,aim+direction*w*2,aim,w)
