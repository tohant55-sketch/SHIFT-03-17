"""blender -b -t 4 --python tools/assetgen/diesel.py from repository root."""
import bpy as b, math, os
from mathutils import Vector
from math import sin,cos,pi
b.ops.wm.read_factory_settings(use_empty=True)
def mat(name,c,m=.45,r=.48):
 a=b.data.materials.new(name); a.use_nodes=True
 p=a.node_tree.nodes.get('Principled BSDF')
 p.inputs['Base Color'].default_value=(*c,1);p.inputs['Metallic'].default_value=m;p.inputs['Roughness'].default_value=r
 return a
green=mat('Enamel',(.094,.225,.188)); iron=mat('Casting',(.055,.078,.073)); steel=mat('Turned steel',(.37,.39,.37),.8,.31)
rubber=mat('Hoses',(.009,.013,.014),0,.76);gold=mat('Ochre',(.67,.31,.043));red=mat('Stop',(.51,.037,.014));cream=mat('Dial',(.78,.73,.60),0)
def finish(a,w=0):
 o=b.context.object;o.data.materials.append(a)
 if w:
  v=o.modifiers.new('Fillet','BEVEL');v.width=w;v.segments=3;v.harden_normals=True
  o.modifiers.new('Normals','WEIGHTED_NORMAL')
 return o
def box(p,d,a,w=.012):
 b.ops.mesh.primitive_cube_add(size=1,location=p);o=b.context.object;o.dimensions=d
 b.ops.object.transform_apply(location=False,rotation=False,scale=True)
 return finish(a,w)
def cyl(p,r,h,a,axis='z',n=32):
 b.ops.mesh.primitive_cylinder_add(vertices=n,radius=r,depth=h,location=p,rotation={'x':(0,pi/2,0),'y':(pi/2,0,0),'z':(0,0,0)}[axis])
 return finish(a,min(.008,h*.16,r*.16) if n>8 else 0)
def hose(pts,r,a):
 c=b.data.curves.new('Line','CURVE');c.dimensions='3D';c.resolution_u=5;c.bevel_depth=r;c.bevel_resolution=2
 s=c.splines.new('BEZIER');s.bezier_points.add(len(pts)-1)
 for q,p in zip(s.bezier_points,pts):q.co=p;q.handle_left_type='AUTO';q.handle_right_type='AUTO'
 o=b.data.objects.new('Line',c);b.context.collection.objects.link(o);o.data.materials.append(a)
for y in [-.63,.63]:
 box((0,y,.35),(3.36,.18,.2),iron)
 for x in [-1.46,-.85,.82,1.43]:
  box((x,y,.46),(.31,.27,.055),steel)
  for dx in [-.11,.11]:cyl((x+dx,y,.5),.03,.04,iron,n=6)
box((0,0,.515),(3.16,1.17,.25),iron,.05)
# Radiator and fan guard
box((-1.37,0,1.23),(.56,1.46,1.47),green,.055)
box((-1.37,-.735,1.27),(.475,.047,1.15),rubber)
for i in range(22):box((-1.37,-.778,.75+i*.05),(.43,.066,.021),iron,.006).rotation_euler.x=.38
for i in range(25):box((-1.66,0,.65+i*.05),(.045,1.26,.019),iron,.006)
cyl((-1.39,0,2),.129,.085,steel)
# Block, rocker covers and injection lines
box((-.39,0,1.065),(1.32,.89,.86),green,.065)
box((-.39,0,1.5),(1.33,.75,.16),iron,.03)
for i in range(6):
 x=-.94+i*.22
 box((x,0,1.68),(.205,.67,.24),green,.047)
 cyl((x,-.12,1.81),.036,.045,steel,n=6)
 cyl((x,-.465,1.16),.078,.11,iron,'y')
 hose([(x,-.34,1.65),(x,-.47,1.59),(x,-.54,1.21),(x-.055,-.54,.99)],.016,steel)
 hose([(x,.21,1.68),(x,.46,1.68),(x,.51,1.54)],.049,iron)
for z in [.81,.94]:cyl((-.39,-.55,z),.045,1.36,steel,'x')
for x in [-.89,-.68]:
 cyl((x,-.62,.8),.085,.35,gold);cyl((x,-.62,.98),.095,.055,iron)
# Alternator, ribbed housing and vents
for x,r,h,a in [(.33,.51,.15,iron),(.48,.47,.16,steel),(.95,.44,.88,green),(1.44,.445,.13,iron),(1.55,.37,.13,green),(1.63,.23,.06,iron)]:cyl((x,0,1.09),r,h,a,'x',48)
for i in range(32):
 t=i*pi/16
 box((.98,.449*cos(t),1.09+.449*sin(t)),(.78,.042,.024),green,.006).rotation_euler.x=t
 cyl((1.68,.275*cos(t),1.09+.275*sin(t)),.021,.11,steel,'x',6)
box((1.02,0,1.67),(.76,.67,.3),green,.04)
for j in range(3):
 hose([(1+j*.12,-.29,1.68),(1+j*.12,-.55,1.62),(.96+j*.11,-.63,.69),(.18,-.55,.68)],.024,rubber)
# Exhaust silencer, cooling hoses and clamps
cyl((-.36,.52,1.52),.104,1.4,iron,'x')
cyl((-.38,.48,2.14),.158,1.35,iron,'x')
for x in [-1.02,-.82,.07,.26]:cyl((x,.48,2.14),.167,.04,steel,'x')
hose([(.16,.51,1.54),(.43,.51,1.8),(.42,.48,2.07),(.26,.48,2.14)],.072,iron)
hose([(-1.04,.48,2.14),(-1.22,.48,2.23),(-1.24,.48,2.51),(-1.24,.86,2.59)],.083,iron)
hose([(-1.36,-.37,1.81),(-1.03,-.52,1.96),(-.56,-.56,1.96),(-.19,-.37,1.71)],.057,rubber)
for x in [-.88,-.8]:cyl((x,-.551,1.964),.063,.028,steel,'x')
# Instrument panel with mechanical dials and emergency stop
for x in [-.55,.55]:box((x,-.807,.98),(.064,.12,1.13),iron)
box((0,-.89,1.35),(1.29,.21,.38),green,.037)
box((0,-.925,1.72),(1.26,.15,.41),iron,.035)
for x in [-.45,-.18,.09]:
 for y,r,a in [(-1.01,.116,steel),(-1.03,.105,rubber),(-1.05,.093,cream)]:cyl((x,y,1.732),r,.022,a,'y')
 for j in range(9):
  t=(j-4)*.46
  box((x+.073*sin(t),-1.064,1.732+.073*cos(t)),(.006,.006,.02),rubber,0).rotation_euler.y=t
 box((x,-1.068,1.751),(.009,.008,.102),red,0).rotation_euler.y=x*3
cyl((.408,-1.022,1.721),.132,.06,gold,'y');cyl((.408,-1.09,1.721),.09,.108,red,'y')
for x in [-.56,.56]:
 for z in [1.25,1.45]:cyl((x,-1.088,z),.014,.016,steel,'y',6)
b.ops.object.select_all(action='SELECT');b.ops.object.convert(target='MESH');b.ops.object.join()
o=b.context.object;o.name='AD30';b.ops.object.transform_apply(location=True,rotation=True,scale=True)
b.ops.export_scene.gltf(filepath=os.path.abspath('game/assets/props/ad30.glb'),export_format='GLB')
