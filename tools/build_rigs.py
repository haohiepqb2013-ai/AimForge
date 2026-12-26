"""Original AimForge starter assets, CC0-1.0. Python 3 standard library."""
import json
import math
import struct
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1] / 'art'


class Model:
    def __init__(self):
        self.bin = bytearray()
        self.doc = dict(asset=dict(version='2.0'), scenes=[dict(nodes=[])], scene=0,
                        nodes=[], meshes=[], materials=[], buffers=[], bufferViews=[], accessors=[])
        self.cache = {}

    def data(self, values, kind='VEC3', fmt='f'):
        buf = b''.join(struct.pack('<'+fmt*len(v), *v) for v in values)
        i = len(self.doc['accessors'])
        self.doc['bufferViews'].append(dict(buffer=0, byteOffset=len(self.bin), byteLength=len(buf)))
        self.bin.extend(buf + bytes(-len(buf) % 4))
        a = dict(bufferView=i, componentType=5126 if fmt=='f' else 5123, count=len(values), type=kind)
        if kind in ('VEC3','SCALAR'):
            a.update(min=list(map(min,zip(*values))), max=list(map(max,zip(*values))))
        self.doc['accessors'].append(a)
        return i

    def node(self, name, pos, parent=None, **kw):
        i = len(self.doc['nodes'])
        self.doc['nodes'].append(dict(name=name,translation=pos,**kw))
        if parent is None:
            self.doc['scenes'][0]['nodes'].append(i)
        else:
            self.doc['nodes'][parent].setdefault('children',[]).append(i)
        return i

    def part(self, name, pos, size, color, parent=None, ring=8):
        key = (color,ring)
        if key not in self.cache:
            if ring==4:
                outline=[(-.5,-.5),(.5,-.5),(.5,.5),(-.5,.5)]
            else:
                outline=[(-.34,-.5),(.34,-.5),(.5,-.34),(.5,.34),(.34,.5),(-.34,.5),(-.5,.34),(-.5,-.34)]
            v = [(x,y,z) for y in (-.5,.5) for x,z in outline]
            faces=[]
            for a in range(ring):
                b=(a+1)%ring
                faces.extend([a,a+ring,b,b,a+ring,b+ring])
            for a in range(1,ring-1):
                faces.extend([0,a,a+1,ring,ring+a+1,ring+a])
            mats=self.doc['materials']
            rgba=[(v/255)**2.2 for v in bytes.fromhex(color)]+[1]
            mats.append(dict(name='Paint'+color,pbrMetallicRoughness=dict(
                baseColorFactor=rgba,metallicFactor=.19,roughnessFactor=.65)))
            p=dict(attributes=dict(POSITION=self.data(v)),material=len(mats)-1,
                   indices=self.data([(i,) for i in faces],'SCALAR','H'))
            self.cache[key]=len(self.doc['meshes'])
            self.doc['meshes'].append(dict(primitives=[p]))
        return self.node(name,pos,parent,mesh=self.cache[key],scale=size)

    def save(self,name):
        self.doc['buffers']=[dict(byteLength=len(self.bin))]
        raw=json.dumps(self.doc,separators=(',',':')).encode()
        raw+=b' '*(-len(raw)%4)
        f=ROOT/(name+'.glb')
        f.parent.mkdir(parents=True,exist_ok=True)
        f.write_bytes(struct.pack('<4s4I',b'glTF',2,28+len(raw)+len(self.bin),len(raw),0x4e4f534a)
                      +raw+struct.pack('<II',len(self.bin),0x004e4942)+self.bin)


def actor(animations=False):
    m=Model()
    bones={}
    positions=[]
    def joint(name,xyz,parent=None):
        idx=m.node(name,xyz,bones.get(parent))
        bones[name]=idx
        positions.append([a+b for a,b in zip(xyz,positions[bones[parent]] if parent else (0,0,0))])
    joint('Hips',(0,.82,0))
    joint('Spine',(0,.21,0),'Hips')
    joint('Chest',(0,.21,0),'Spine')
    joint('Neck',(0,.19,0),'Chest')
    joint('Head',(0,.17,0),'Neck')
    for side,k in [('Right',-1),('Left',1)]:
        joint(side+'UpperArm',(.285*k,.014,0),'Chest')
        joint(side+'LowerArm',(0,-.295,0),side+'UpperArm')
        joint(side+'Hand',(0,-.275,0),side+'LowerArm')
        joint(side+'UpperLeg',(.14*k,0,0),'Hips')
        joint(side+'LowerLeg',(0,-.37,0),side+'UpperLeg')
        joint(side+'Foot',(0,-.37,0),side+'LowerLeg')
    inv=[(1,0,0,0,0,1,0,0,0,0,1,0,-x,-y,-z,1) for x,y,z in positions]
    m.doc['skins']=[dict(joints=list(bones.values()),inverseBindMatrices=m.data(inv,'MAT4'))]
    cloth,armor,dark,trim='475547','30393B','192127','BC995D'
    def add(b,name,p,size,mat):
        m.part(name,p,size,mat,bones[b])
    # Skinned belt anchors the skeleton. Rigid accessories follow individual joints.
    belt=m.part('Belt',(0,0,0),(1,1,1),'212929')
    m.doc['nodes'][belt]['skin']=0
    a=m.doc['meshes'][0]['primitives'][0]['attributes']
    a['POSITION']=m.data([(x,y,z) for y in (.798,.868) for x,z in
        [(-.16,-.15),(.16,-.15),(.22,-.09),(.22,.09),(.16,.15),(-.16,.15),(-.22,.09),(-.22,-.09)]])
    a['JOINTS_0']=m.data([(0,0,0,0)]*16,'VEC4','H')
    a['WEIGHTS_0']=m.data([(1,0,0,0)]*16,'VEC4')
    if animations:
        clips(m,bones)
        m.save('animations/tactical')
        return
    add('Spine','Jacket',(0,-.045,0),(.407,.34,.31),cloth)
    add('Chest','Vest',(0,-.035,0),(.47,.39,.355),armor)
    add('Chest','DetailPack',(0,-.05,-.205),(.34,.385,.134),cloth)
    add('Neck','Collar',(0,0,0),(.225,.15,.21),dark)
    add('Head','Mask',(0,0,0),(.264,.315,.267),dark)
    add('Head','Visor',(0,.017,.105),(.257,.077,.094),'86633F')
    add('Head','Helmet',(0,.115,-.018),(.352,.15,.367),cloth)
    for i in (-1,0,1):
        add('Chest','DetailPouch'+str(i+1),(.118*i,-.111,.2),(.106,.163,.077),cloth)
    add('Chest','Badge',(0,.058,.18),(.135,.038,.023),trim)
    for side,k in [('Left',1),('Right',-1)]:
        for limb,length,width,mat in [('UpperArm',.29,.164,cloth),('LowerArm',.272,.132,armor),
                                      ('UpperLeg',.363,.19,cloth),('LowerLeg',.354,.156,armor)]:
            add(side+limb,side+limb+'Mesh',(0,-length/2,0),(width,length+.025,width*1.06),mat)
        add(side+'LowerLeg',side+'Knee',(0,-.036,.075),(.156,.155,.078),dark)
        add(side+'Foot',side+'Boot',(0,-.01,.047),(.169,.14,.275),dark)
        add(side+'Hand',side+'Glove',(0,-.018,.018),(.128,.134,.13),dark)
        add(side+'UpperArm','Detail'+side+'Patch',(.078*k,-.085,0),(.027,.085,.096),trim)
    m.save('characters/operator')


def clips(m,bones):
    animations=m.doc['animations']=[]
    def clip(name, tracks, length=1):
        samplers,channels=[],[]
        for bone,axis,angles in tracks:
            times=m.data([(length*i/(len(angles)-1),) for i in range(len(angles))],'SCALAR')
            if axis!=3:q=[tuple(math.sin(v/2) if j==axis else 0 for j in range(3))+(math.cos(v/2),) for v in angles]
            if axis==3:
                q=[(math.sin(x/2)*math.cos(z/2),math.sin(x/2)*math.sin(z/2),
                    math.cos(x/2)*math.sin(z/2),math.cos(x/2)*math.cos(z/2)) for x,z in angles]
            channels.append(dict(sampler=len(samplers),target=dict(node=bones[bone],path='rotation')))
            samplers.append(dict(input=times,output=m.data(q,'VEC4')))
        animations.append(dict(name=name,samplers=samplers,channels=channels))
    def pose(name,a,b,c,d,lean=0):
        clip(name,[(s+bone,0,([v*.24,v,v*.4] if name in ('vault','mantle') else ([0,v] if name=='death' else [v,v]))) for s,u,l in [('Right',a,b),('Left',c,d)]
                   for bone,v in [('UpperLeg',u),('LowerLeg',l),('Foot',-u-l)]]
             +[('Spine',0,[lean,lean])],{'vault':.44,'mantle':.49,'death':.42}.get(name,1))
    for name,p in dict(idle=(-.04,.08,-.04,.08),crouch=(-1.25,2.42,-1.25,2.42,.28),
                       jump=(-.87,1.3,.13,.43),fall=(-.28,.67,-.1,.54),land=(-.64,1.23,-.64,1.23),
                       slide=(-1.51,.1,-1.34,1.29,-.27),vault=(-1.45,1.1,.31,.53,.55),
                       mantle=(-1.58,1.94,-.4,1.35,.69),down=(-1.44,.38,-1.4,.5,-.26),
                       death=(.08,.18,-.1,.22)).items():pose(name,*p)
    for name,pace,crouch in [('walk',.48,False),('run',.87,False),('low',.32,True),
                             ('limp_left',.24,False),('limp_right',.24,False)]:
        for i in range(8 if name in ('walk','low') else 1):
            tracks=[]
            for side,k in [('Right',1),('Left',-1)]:
                weak=side.lower() in name
                waves=[k*pace*math.cos(t*math.pi/2)*(.3 if weak else 1) for t in range(5)]
                tracks.extend([(side+'UpperLeg',0,[(-1.23 if crouch else -.18)+v*math.cos(i*math.pi/4) for v in waves]),
                               (side+'UpperLeg',2,[v*math.sin(i*math.pi/4) for v in waves]),
                               (side+'LowerLeg',0,[(2.21 if crouch else .22)+max(0,k*math.sin(t*math.pi/2))*.51 for t in range(5)])])
            # Combine sagittal and lateral motion in one rotation channel.
            for j in (3,0):
                x=tracks[j][2]
                z=tracks.pop(j+1)[2]
                tracks[j]=(tracks[j][0],3,list(zip(x,z)))
            tracks.append(('Spine',2,[.16 if 'left' in name else (-.16 if 'right' in name else 0)]*2))
            clip(name+(str(i) if name in ('walk','low') else ''),tracks,.55 if name=='run' else .87)
    for name,pitch,elbow in [('hold',0,-1.1),('raise',-.72,-1.1),('lower',.72,-1.1),
                             ('reload',.23,-1.93),('swing',-.21,-.56),('grip',.34,-.55)]:
        clip(name,[('Chest',0,[pitch+.001]*2),('RightUpperArm',3,[(-.72,.30)]*2),
                   ('RightLowerArm',0,[elbow]*2),('LeftUpperArm',3,[(-1.12,-.47)]*2),
                   ('LeftLowerArm',0,[elbow*.63]*2)])
    for name,axis,v in [('hit_l',2,.27),('hit_r',2,-.27),('hit_f',0,-.26),('hit_b',0,.26),('kick',0,-.095)]:
        clip(name,[('Chest',axis,[0,v,0])],.14 if name=='kick' else .27)


def weapon(i,length):
    m=Model()
    metal,grip,accent='354047','191F24',['927B5D','576357','506575','85634C','525D45','805A3D'][i]
    def box(n,x,y,z,w,h,d,c):
        m.part(n,(x,y,z),(w,h,d),c,ring=4)
    long=i!=0
    body=.39 if long else .176
    box('Receiver',0,.001,-body*.37,.077,.088,body,metal)
    box('PistolGrip',0,-.085,.008,.052,.142,.068,grip)
    box('Trigger',0,-.059,-.051,.014,.04,.018,metal)
    box('Bolt' if long else 'Slide',0,.055,-body*.41,.066,.032,body*.97,accent)
    box('Magazine',0,-.109,-.161 if long else .008,.057,.16 if long else .165,.076,accent)
    box('Barrel',0,.019,-length*.66,.039,.042,length*.66,grip)
    box('Brake',0,.019,-length+.017,.052,.052,.034,metal)
    if long:
        box('Stock',0,-.014,.167,.065,.106,.253,grip)
        box('Pad',0,-.043,.293,.077,.153,.035,accent)
        box('Guard',0,.0,-length*.59,.082,.084,length*.34,accent)
        for k in range(5):
            box('Rib'+str(k),0,.003,-length*(.47+.054*k),.087,.09,.011,grip)
        if i==5:box('Tube',0,-.028,-.557,.041,.041,.49,metal)
    for name,p in [('Muzzle',(0,.019,-length)),('EjectPort',(.046,.025,-.105)),
                   ('LeftHandIK',(0,-.04,-length*.58))]:m.node(name,p)
    m.save('weapons/'+str(i))


if __name__=='__main__':
    actor()
    actor(True)
    for i,length in enumerate([.295,.53,.76,.86,1.06,.84]):weapon(i,length)


