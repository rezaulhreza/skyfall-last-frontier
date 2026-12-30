"""Assembles four fighters from Quaternius' CC0 Universal Base Characters + Modular Outfits.
Keeps the authored skeleton and skin weights untouched. Usage: blender -b -P characters.py -- <folder of source gltf>"""
import bpy,sys,os,math
SRC=sys.argv[-1]; OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),'..','..','assets','models')
C=dict(vale=('Male',['Male_Ranger_Arms','Male_Ranger_Body','Male_Ranger_Feet_Boots','Male_Ranger_Legs'],'Hair_SimpleParted'),
 kestra=('Female',['Female_Ranger_Arms','Female_Ranger_Body','Female_Ranger_Feet','Female_Ranger_Legs'],'Hair_Buns'),
 orso=('Male',['Male_Peasant_Arms','Male_Peasant_Body','Male_Peasant_Feet','Male_Peasant_Legs'],'Hair_Buzzed+Hair_Beard'),
 mira=('Female',['Female_Peasant_Arms','Female_Peasant_Body','Female_Peasant_Feet','Female_Peasant_Legs'],'Hair_Long'))
def imp(f):
    old=set(bpy.data.objects); bpy.ops.import_scene.gltf(filepath=f'{SRC}/{f}.gltf'); new=set(bpy.data.objects)-old
    return [o for o in new if o.type=='MESH' and not o.name.startswith('Icosphere')],[o for o in new if o.type=='ARMATURE'][0]
def matname(o):
    n=[m.name.split('.')[0] for m in o.data.materials]
    for i,x in enumerate(n):
        k='outfit' if 'Ranger' in x or 'Peasant' in x else 'hair' if 'Hair' in x else 'eyes' if 'Eyes' in x else 'skin'
        o.data.materials[i]=bpy.data.materials.get(k) or bpy.data.materials.new(k)
for name,(sex,parts,hair) in C.items():
    bpy.ops.wm.read_factory_settings(use_empty=True)
    body,arm=imp(f'Superhero_{sex}_FullBody'); arm.name='rig'; keep=[]
    for o in body:
        if 'uper' in o.name: # keep only the head and neck of the full body
            ok={g.index for g in o.vertex_groups if g.name in('Head','neck_01')}
            low={v.index for v in o.data.vertices if sum(g.weight for g in v.groups if g.group in ok)<.42}
            import bmesh; b=bmesh.new(); b.from_mesh(o.data); b.verts.ensure_lookup_table(); bmesh.ops.delete(b,geom=[b.verts[i] for i in low],context='VERTS'); b.to_mesh(o.data)
            # tuck the base of the neck under the collar so skin never breaks through it
            mw=o.matrix_world; inv=mw.inverted(); P=[mw@v.co for v in o.data.vertices]; z0=min(q.z for q in P); ring=[q for q in P if q.z<z0+.05]; cx=sum(q.x for q in ring)/len(ring); cy=sum(q.y for q in ring)/len(ring)
            for v,q in zip(o.data.vertices,P):
                t=min(max((z0+.085-q.z)/.055,0),1)
                if t>0: q.x+=(cx-q.x)*.30*t; q.y+=(cy-q.y)*.30*t; v.co=inv@q
        keep.append(o)
    for f in parts+hair.split('+'):
        ms,a=imp(f)
        for o in ms:
            for m in o.modifiers:
                if m.type=='ARMATURE': m.object=arm
            mw=o.matrix_world.copy(); o.parent=arm; o.matrix_world=mw
            if 'Feet' in f and 'Ranger' in f:
                d=o.modifiers.new('d','DECIMATE'); d.ratio=.42; bpy.context.view_layer.objects.active=o; bpy.ops.object.modifier_move_to_index(modifier='d',index=0); bpy.ops.object.modifier_apply(modifier='d')
            keep.append(o)
        bpy.data.objects.remove(a)
    for o in list(bpy.data.objects):
        if o not in keep and o is not arm: bpy.data.objects.remove(o)
    for o in keep:
        matname(o); u=o.data.uv_layers
        while len(u)>1: u.remove(u[-1])
        u[0].name='UVMap'
    bpy.ops.object.select_all(action='DESELECT')
    for o in keep: o.select_set(True)
    bpy.context.view_layer.objects.active=keep[0]; bpy.ops.object.join(); o=bpy.context.object; o.name='body'
    # validation: every vertex weighted and normalised, no loose or degenerate geometry
    bad=sum(1 for v in o.data.vertices if abs(sum(g.weight for g in v.groups)-1)>.02); o.data.validate()
    print(f'CHAR {name}: {sum(len(p.vertices)-2 for p in o.data.polygons)} tris, height {o.dimensions.z:.2f} m, bones {len(arm.data.bones)}, unweighted {bad}, uv {[u.name for u in o.data.uv_layers]}, mats {[m.name for m in o.data.materials]}')
    bpy.ops.export_scene.gltf(filepath=f'{OUT}/char_{name}.glb',export_format='GLB',export_animations=False,export_materials='EXPORT',export_image_format='NONE',export_yup=True)
