"""Build the original segmented MYOVISION display mesh in glTF metres."""
import json
import math
import struct
from pathlib import Path

points, faces, regions = [], [], []
N = 10


def loft(rows):
    base = len(points)
    for j, (x, y, z, w, d) in enumerate(rows):
        for i in range(N):
            a = math.tau * i / N
            points.append(((x + w * math.cos(a))/100, y/100, (z + d * math.sin(a))/100))
            k = base + j*N + i
            h = base + j*N + (i+1) % N
            if j:
                faces.extend([k-N, h-N, k, h-N, h, k])
    end = len(points)-N
    for i in range(1, N-1):
        faces.extend([base, base+i+1, base+i, end, end+i, end+i+1])


def section(bone, side, name, rows):
    start = len(points)
    first = len(faces)
    loft([(x*side if side else x, y, z, w, d) for x,y,z,w,d in rows])
    regions.append([bone, side, name, start, len(points)-start, first, len(faces)-first])


def belly(bone, side, name, x, y, z, w, length, depth, lean=0, skew=0):
    section(bone, side, name, [
        (x+lean*t, y-t*length/2, z+skew*t, w*r, depth*r)
        for t,r in [(-1,.13),(-.62,.81),(-.15,1),(.44,.88),(.82,.49),(1,.12)]
    ])


section(0,0,'',[(0,56,0,6,5),(0,51,0,18,7),(0,44,0,15,7.5),(0,32,0,13,7.5),
                (0,19,0,12,7),(0,9,0,14,8),(0,0,0,14,9),(0,-6,0,6,5)])
belly(0,0,'',0,57,0,5.8,18,6)
section(0,0,'',[(0,81,0,3,4),(0,79,0,7,8),(0,74,0,8.4,10),
                (0,69,1,8,9.5),(0,64,2,6.6,8.2),(0,60,5,3.4,4)])
belly(0,0,'',0,68,10,1.5,5,2)
for s in (1,-1):
    def b(name,*v):
        belly(0,s,name,*v)
    b('',8,69,0,1.4,6,2)
    section(0,s,'Pectoralis major',[(9,50,7,7,2),(11,47,7,10,4),
          (9,43,8,8.6,5),(8,38,9,7.6,3.6),(7,36,9,5.4,1)])
    for i in range(4):
        y = 32.3-i*7.2
        section(0,s,'Rectus abdominis',[(3.9,y+3.5,8,2.5,1),(4,y+2.6,8,3.7,2.2),
            (4,y,8,3.8,2.7),(3.8,y-2.9,8,3.5,2),(3.6,y-3.4,8,2,.8)])
    b('Obliques',10,22,5.9,4.5,25,3,-1.1)
    for i in range(3):
        b('Serratus anterior',14.2-i*.5,36-i*3.6,6.2,2.6,5.7,2,-2)
    b('Upper trapezius',8,51,-5.6,6,15,3.4,6)
    b('Lower trapezius',5.5,39,-9,5.4,24,2.7,-4)
    b('Supraspinatus',14,50,-7,5.2,5.4,3,3)
    b('Rotator cuff',14,45,-7.1,6.5,10,3.3,-2)
    b('Latissimus dorsi',11,31,-7.4,7,26,4,-4)
    b('Spinal erectors',3.3,23,-8.6,3.1,34,3.2)
    b('Gluteus medius',13,6,-5,4.3,14,5,1)
    b('Gluteus maximus',8,0,-7,8.3,20,7,1)
    def limb(bone,name,x,y,z,w,length,d,lean=0):
        belly(bone,s,name,x,y,z,w,length,d,lean)
    # Rest anchors at shoulders (20,49), elbows (29,19), wrists (36,-7).
    limb(1,'',24.5,34,0,4.4,38,4.5,5.4)
    limb(1,'Middle deltoid',21,46,0,6.5,18,7,1.8)
    limb(1,'Anterior deltoid',20,46,4.6,5.1,14,3.6,1.5)
    limb(1,'Biceps brachii',24,33,4,4.3,23,4,3)
    limb(1,'Brachialis',28,28,1.4,2.7,17,3.5,1.3)
    limb(1,'Triceps',25,33,-4,5.1,27,4,3)
    limb(2,'',32.5,6,0,3.3,33,3.5,4.4)
    limb(2,'',29,19,0,4.1,10,4)
    limb(2,'Anconeus',30,18,-3.7,3,7,2,1)
    limb(2,'Brachioradialis',34,9,1,3.2,23,4,2.3)
    limb(2,'Wrist extensors',32,6,-2,4.3,25,3,3.5)
    limb(2,'Wrist flexors',30.8,7,2,2.7,24,3,4)
    limb(2,'Finger flexors',33.3,5,3.3,2,21,2,2.6)
    limb(2,'',37,-11,0,4,11,2.6,1.3)
    for i in range(4):
        limb(2,'',35.8+i*1.67,-17,0,.89,8-abs(i-1)*1.1,1.1,.7)
    limb(2,'',34,-12,1,1.3,8,1.6,-.4)
    # Hips (9,0), knees (11,-43), ankles (12,-84).
    limb(3,'',10,-22,0,6.1,50,6,1)
    limb(3,'',11,-39,0,5.6,16,5.5)
    limb(3,'Adductor magnus',5.6,-18,-1,4.6,34,6,1.6)
    limb(3,'Quadriceps',13,-20,3.4,5.9,40,6,-.6)
    limb(3,'Quadriceps',8.8,-24,6,4.1,37,4.4,.2)
    limb(3,'Quadriceps',7.1,-33,3.6,3.2,16,4,1)
    limb(3,'Hamstrings',10,-23,-5.1,7,36,5,1)
    limb(4,'',11,-43,1,5.6,11,6)
    limb(4,'',11.5,-64,1,4.2,45,4.1,.5)
    limb(4,'',11,-48,0,4.8,15,4.8)
    limb(4,'Soleus',11.5,-63,-2.7,6.2,33,5,.3)
    for x in [9.3,14]:
        limb(4,'Gastrocnemius',x,-56,-5.2,3.7,22,4,.1)
    limb(4,'',12,-80,0,3.7,14,4)
    section(4,s,'',[(12,-82,0,3.7,4),(12,-85,2,4.5,8),(12,-88,5,5.6,12),(12,-90,5,5.6,12)])

def padded(data, byte=b'\0'):
    return data+byte*((-len(data))%4)


def chunk(kind,data):
    return struct.pack('<I4s',len(data),kind)+data


vertices = b''.join(struct.pack('<3f',*v) for v in points)
indices = struct.pack('<%dH'%len(faces),*faces)
binary = padded(vertices+indices)
doc = dict(asset=dict(version='2.0',generator='MYOVISION loft'), scene=0,
           scenes=[dict(nodes=[0])],nodes=[dict(mesh=0,name='Muscle atlas')],
           meshes=[dict(primitives=[dict(attributes=dict(POSITION=0),indices=1)],
                        extras=dict(regions=regions))],
           buffers=[dict(byteLength=len(binary))],
           bufferViews=[dict(buffer=0,byteLength=len(vertices),target=34962),
                        dict(buffer=0,byteOffset=len(vertices),byteLength=len(indices),target=34963)],
           accessors=[dict(bufferView=0,componentType=5126,count=len(points),type='VEC3',
                           min=[min(x) for x in zip(*points)],max=[max(x) for x in zip(*points)]),
                      dict(bufferView=1,componentType=5123,count=len(faces),type='SCALAR')])
body = chunk(b'JSON',padded(json.dumps(doc,separators=(',',':')).encode(),b' '))+chunk(b'BIN\0',binary)
Path('assets/anatomy.glb').write_bytes(struct.pack('<4sII',b'glTF',2,len(body)+12)+body)
print(len(points), len(faces)//3, len(body)+12)
