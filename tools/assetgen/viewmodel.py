"""Blender: original posed glove and sleeve, with Poly Haven CC0 small_plastic_torch.
blender -b -t 4 --python tools/assetgen/viewmodel.py -- /tmp/ph game/assets/held
"""
import bpy as b, math, sys, pathlib
from mathutils import Vector, Matrix
src,out=map(pathlib.Path,sys.argv[sys.argv.index('--')+1:]); out.mkdir(parents=True,exist_ok=True)
def material(name,color,rough=.85):
 m=b.data.materials.new(name);m.diffuse_color=(*color,1);m.use_nodes=True
 p=m.node_tree.nodes.get('Principled BSDF');p.inputs['Base Color'].default_value=(*color,1);p.inputs['Roughness'].default_value=rough
 return m
def ell(name,pos,scale,mat):
 b.ops.mesh.primitive_uv_sphere_add(segments=20,ring_count=10,location=pos);o=b.context.object;o.name=name;o.scale=scale;o.data.materials.append(mat)
 for p in o.data.polygons:p.use_smooth=True
 return o
def tube(name,points,r,mat):
 c=b.data.curves.new(name,'CURVE');c.dimensions='3D';c.resolution_u=4;c.bevel_depth=r;c.bevel_resolution=3
 s=c.splines.new('BEZIER');s.bezier_points.add(len(points)-1)
 for bp,pt in zip(s.bezier_points,points):bp.co=pt;bp.handle_left_type='AUTO';bp.handle_right_type='AUTO'
 o=b.data.objects.new(name,c);b.context.collection.objects.link(o);o.data.materials.append(mat)
 b.context.view_layer.objects.active=o;b.ops.object.select_all(action='DESELECT');o.select_set(True);b.ops.object.convert(target='MESH')
 return o
def sleeve():
 jacket=material('Storm jacket',(.033,.055,.057));cuff=material('Ribbed cuff',(.021,.028,.026));glove=material('Work glove canvas',(.16,.18,.13));grip=material('Suede palm',(.075,.085,.065));seam=material('Stitching',(.23,.24,.17))
 def arm(a,e,rad1,rad2,mat):
  a,e=Vector(a),Vector(e);b.ops.mesh.primitive_cone_add(vertices=32,radius1=rad1,radius2=rad2,depth=(e-a).length,location=(a+e)/2);o=b.context.object;o.rotation_euler=(e-a).to_track_quat('Z','Y').to_euler();o.data.materials.append(mat)
  for p in o.data.polygons:p.use_smooth=True
 arm((.13,-.27,-.15),(.045,-.075,-.061),.065,.044,jacket)
 arm((.052,-.095,-.07),(.037,-.055,-.05),.047,.042,cuff)
 ell('Gloved palm',(.029,-.035,-.047),(.044,.064,.033),glove)
 ell('Reinforced palm',(.021,-.025,-.030),(.032,.048,.019),grip)
 for i,y in enumerate([-.068,-.044,-.020,.004]):
  pts=[(.052,y,-.040),(.026,y,-.053),(-.009,y,-.045),(-.031,y,-.018),(-.026,y,.002)]
  tube('Curled finger '+str(i),pts,.0115 if i!=0 else .0105,glove)
  ell('Finger cap',pts[-1],(.011,.011,.013),grip)
  tube('Finger seam',[(.045,y,-.050),(.018,y,-.061),(-.008,y,-.055)],.0014,seam)
 tube('Thumb',[(.057,-.019,-.033),(.054,.019,-.006),(.031,.035,.017),(.016,.029,.021)],.014,glove)
 ell('Thumb pad',(.016,.029,.021),(.013,.015,.011),grip)
 tube('Palm seam',[(.054,-.075,-.065),(.066,-.035,-.060),(.057,.003,-.047)],.0015,seam)
def import_asset(name):
 b.ops.import_scene.gltf(filepath=str(src/name/(name+'.gltf')))
 objs=[o for o in b.context.scene.objects if o.type=='MESH']
 pts=[o.matrix_world@v.co for o in objs for v in o.data.vertices]
 print(name,'BOUNDS',[(min(x),max(x)) for x in zip(*pts)],flush=True)
 for im in b.data.images:
  if im.size[0]>512:im.scale(512,512)
  if im.source=='FILE': im.pack()
 return objs
def export(name):
 b.ops.export_scene.gltf(filepath=str(out/(name+'.glb')),export_format='GLB',export_image_format='JPEG',export_jpeg_quality=79)
b.ops.wm.read_factory_settings(use_empty=True)
objs=import_asset('small_plastic_torch')
# Aim the larger lens away from the player (Blender +Y).
for o in objs:
 o.rotation_euler.rotate_axis('Z',math.pi)
 o.matrix_world = Matrix.Translation(Vector((0,.018,0))) @ Matrix.Rotation(math.pi,4,'Z') @ o.matrix_world
sleeve();export('flashlight')
b.ops.wm.read_factory_settings(use_empty=True)
objs=import_asset('binder_notebook')
# Book on palm; orient cover approximately toward the camera.
for o in objs:
 if 'closed' not in o.name.lower():
  b.data.objects.remove(o,do_unlink=True);continue
 o.matrix_world = Matrix.Translation(Vector((-.020,.045,.020))) @ Matrix.Rotation(math.radians(54),4,'X') @ Matrix.Scale(.90,4) @ Matrix.Translation(Vector((-.347,0,0))) @ o.matrix_world
sleeve();export('notebook')
