"""blender -b -t 4 --python tools/assetgen/winter_gloves.py -- /tmp/oldhands game/assets/held"""
import bpy as b, sys, pathlib,math
from mathutils import Vector
from math import sin,cos,pi
src,out=map(lambda x:pathlib.Path(x).absolute(),sys.argv[sys.argv.index('--')+1:])
def fabric(name,col):
 m=b.data.materials.new(name);m.use_nodes=True
 s=m.node_tree.nodes['Principled BSDF'];s.inputs['Base Color'].default_value=(*col,1);s.inputs['Roughness'].default_value=.79
 return m
def sweep(name,path,mat,rad=16,sub=2):
 pts=[Vector(p[:3])*.001 for p in path];vs=[];faces=[]
 axis=Vector((0,1,0)) if name.startswith('Digit') else Vector((1,0,0))
 for j,p in enumerate(pts):
  n=(pts[min(j+1,len(pts)-1)]-pts[max(0,j-1)]).normalized()
  t=n.cross(axis).normalized();axis=t.cross(n).normalized()
  for i in range(rad):
   a=2*pi*i/rad;w=1+.026*sin(5*a+j*.9)+.013*sin(9*a-j) if name=='Parka' else 1
   vs.append(p+(axis*cos(a)*path[j][3]+t*sin(a)*path[j][-1])*.001*w)
   k=j*rad+i;h=j*rad+(i+1)%rad
   if j:faces.append((k-rad,h-rad,h,k))
 faces.extend([tuple(reversed(range(rad))),tuple(range(len(vs)-rad,len(vs)))])
 mesh=b.data.meshes.new(name);mesh.from_pydata(vs,[],faces);mesh.update()
 o=b.data.objects.new(name,mesh);b.context.collection.objects.link(o);o.data.materials.append(mat)
 for p in mesh.polygons:p.use_smooth=True
 o.modifiers.new('Sewn','SUBSURF').levels=sub;o.modifiers[0].render_levels=sub
for item in ['flashlight','notebook']:
 b.ops.wm.read_factory_settings(use_empty=True)
 b.ops.import_scene.gltf(filepath=str(src/(item+'.glb')))
 for o in list(b.context.scene.objects):
  if not o.name.startswith(('small_plastic_torch','binder_notebook_closed')):b.data.objects.remove(o,do_unlink=True)
 coat=fabric('Storm jacket',(.05,.085,.077));rib=fabric('Ribbed cuff',(.021,.028,.026));leather=fabric('Suede palm',(.11,.073,.042));pad=fabric('Work glove canvas',(.092,.10,.079));trim=fabric('Welt',(.31,.197,.081))
 sweep('Parka',[(162,-283,-164,76),(121,-224,-135,74),(98,-175,-111,69),(90,-154,-103,57),(89,-150,-101,70),(76,-126,-89,67),(74,-116,-84,56),(70,-113,-82,65),(55,-89,-69,59),(55,-87,-68,51),(55,-87,-68,39)],coat,40)
 sweep('Knit',[(66,-107,-80,46),(54,-88,-68,49),(41,-64,-57,41),(40,-61,-55,39)],rib,30)
 for i in range(5):
  x=52-2*i;y=-85+4*i;z=-67+2*i;r=48-i
  sweep('Ridge',[(x,y-2,z,r-1),(x,y,z,r+1),(x-1,y+2,z+1,r-2)],rib,24,1)
 sweep('Palm',[(54,-91,-67,32,31),(42,-69,-53,40,33),(35,-49,-39,40,31),(32,-19,-31,39,28),(29,10,-29,33,23),(24,25,-30,18,16)],leather,28)
 sweep('Dorsal',[(58,-79,-44,16,9),(59,-53,-31,21,18),(57,-18,-24,18,15),(49,13,-21,9,7)],pad)
 book=item=='notebook'
 for i,y in enumerate([-65,-43,-20,3]):
  r=[9.4,11.1,11.6,10.6][i]
  if book:
   path=[(51,y,-40,r),(34,y+19,-56,r+1),(17,y+44,-68,r),(-3,y+69,-64,r),(-14,y+78,-51,r-1),(-17,y+81,-42,5)]
  else:
   path=[(41,y,-36,r),(15,y,-39,r+2),(-9,y,-32,r+1),(-24,y,-21,r),(-28,y,-5,r),(-23,y,8+i*2,r-1),(-15,y,15+i*2,7),(-10,y,17+i*2,3)]
  sweep('Digit',path,leather)
  sweep('Digit welt',[(x,yy-r*.67,z-r*.67,1.1) for x,yy,z,*_ in path[:4]],pad,8,1)
 if book:
  thumb=[(58,-48,-36,23),(67,-22,-9,21),(62,-13,15,16),(44,-12,29,14),(21,-6,32,13),(13,-5,32,7)]
 else:
  thumb=[(56,-53,-22,23),(49,-46,1,20),(35,-34,18,16),(24,-20,26,14),(16,-3,26,13),(12,4,24,7)]
 sweep('Thumb',thumb,leather,24)
 sweep('Thumb reinforcement',[(x,y-4,z+6,r*.67) for x,y,z,r in thumb[1:]],pad)
 sweep('Piping',[(52,-57,0,1.2),(40,-42,19,1.2),(28,-27,28,1.2),(19,-14,29,1.2)] if not book else [(69,-44,1,1.2),(63,-27,20,1.2),(36,-23,27,1.2)],trim,8)
 b.ops.object.select_all(action='SELECT');b.ops.object.convert(target='MESH')
 b.ops.export_scene.gltf(filepath=str(out/(item+'.glb')),export_format='GLB',export_image_format='AUTO')
