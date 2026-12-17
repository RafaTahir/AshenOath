"""Restore PortableCompressedTexture2D buffer omissions in exported v6 RSCC.
Retain prepared geometry, key poses, material settings and imported identities.
All texture inputs must be generated from the corresponding original recipe.
"""
from native_fit import unpack, repack, original, save
from pathlib import Path
import os
import struct
import re
from collections import Counter

base=Path(os.environ['AO_STUDIO'])
def uint(s,at):
    return struct.unpack_from('<I',s,at)[0]

def layout(src):
    # Format=6, string table after type, metadata pointer, flags, uid,
    # plus 11 reserved ints. Local addresses are absolute in decompressed RSCC.
    assert uint(src,16)==6
    index=24+uint(src,20)
    assert src[index:index+8]==bytes(8)
    index+=8+4+8+44
    def string():
        nonlocal index
        n=uint(src,index)
        text=src[index+4:index+4+n-1]
        index+=4+n
        return text
    def many():
        nonlocal index
        n=uint(src,index)
        index+=4
        assert n<65536
        return range(n)
    table=[string() for _ in many()]
    for _ in many():
        string();string(); index+=8
    offsets=[]
    for _ in many():
        string()
        pos=struct.unpack_from('<Q',src,index)[0]
        offsets.append((index,pos))
        index+=8
    assert index==offsets[0][1],(index,offsets[0][1])
    return table,offsets
def restore(rel,sequence):
    key=Path('assets/narrative_props')/rel
    src=original(key)
    raw=unpack(src)[0]
    table,offsets=layout(raw)
    result=bytearray(raw[:offsets[0][1]])
    seen=0
    for idx,(ptr,start) in enumerate(offsets):
        end=offsets[idx+1][1] if idx+1<len(offsets) else len(raw)
        block=raw[start:end]
        struct.pack_into('<Q',result,ptr,len(result))
        if block[4:32]==b'PortableCompressedTexture2D\0' and uint(block,40) in (5,10):
            field=36 if uint(block,40)==10 else 48+uint(block,44)
            assert uint(block,field+4)==10
            assert table[uint(block,field)]==b'size_override'
            name=sequence[seen]
            w,h=struct.unpack_from('<ff',block,field+8)
            seen+=1
            tex=unpack((base/'restore'/(name+'.res')).read_bytes())[0]
            strings,indexes=layout(tex)
            content=tex[indexes[0][1]:]
            assert content[4:32]==block[4:32] and strings[uint(content,36)]==b'_data'
            assert uint(content,40)==31
            size=uint(content,44)
            length=((size+3)//4)*4
            assert size>32
            tail=content[48+length:]
            assert strings[uint(tail,0)]==b'size_override',strings[uint(tail,0)]
            assert tail[8:16]==block[field+8:field+16],(name,w,h,struct.unpack_from('<ff',tail,8))
            addition=struct.pack('<I',table.index(b'_data'))+content[40:48+length]
            block=block[:32]+struct.pack('<I',uint(block,32)+1)+block[36:field]+addition+block[field:]
        result+=block
    assert seen==len(sequence),(key,seen)
    encoded=repack(src[:12]+struct.pack('<I',len(result)),bytes(result))
    save(base/'patch'/key,encoded)
    print(key,seen,len(encoded)-len(src))
def keeper_crop():
    """The hand crop matches author_contact.Keeper's retained source UV box."""
    import numpy as np, json, io
    from PIL import Image
    path=Path("assets_external/design_pack_v1/humans/C01_Anwen.glb")
    buf=original(path)
    size=uint(buf,12)
    doc=json.loads(buf[20:20+size])
    def read(index):
        a=doc['accessors'][index]
        view=doc['bufferViews'][a['bufferView']]
        n=dict(MAT4=16,VEC3=3,VEC2=2,SCALAR=1)[a['type']]
        kind={5123:'<u2',5125:'<u4',5126:'<f4'}[a['componentType']]
        assert 'byteStride' not in view or view['byteStride']==n*np.dtype(kind).itemsize
        return np.frombuffer(buf,dtype=kind,count=a['count']*n,offset=28+size+view.get('byteOffset',0)+a.get('byteOffset',0)).reshape(-1,n)
    named={n['name']:i for i,n in enumerate(doc['nodes'])}
    body=doc['nodes'][named['Anwen_Review_body']]
    skin=doc['skins'][body['skin']]
    bind=read(skin['inverseBindMatrices'])[skin['joints'].index(named['hand_r'])].reshape(4,4)
    x=np.linalg.inv(bind)[3,0]
    part=next(p for p in doc['meshes'][body['mesh']]['primitives'] if doc['materials'][p['material']]['name']=='Anwen_Review_body_PBR')
    tri=read(part['indices']).reshape(-1,3)
    points=read(part['attributes']['POSITION'])
    region=np.unique(tri[(points[tri,0]<x+.229).all(1)])
    uv=read(part['attributes']['TEXCOORD_0'])[region].astype(float)
    slot=doc['materials'][part['material']]['pbrMetallicRoughness']['baseColorTexture']['index']
    uri=doc['images'][doc['textures'][slot]['source']]['uri']
    atlas=Image.open(io.BytesIO(original(path.parent/uri))).convert('RGB')
    dims=np.array(atlas.size)
    lo=np.maximum(0,np.floor(uv.min(0)*dims).astype(int)-2)
    hi=np.minimum(dims,np.ceil(uv.max(0)*dims).astype(int)+2)
    patch=atlas.crop((*lo,*hi))
    patch.thumbnail((660,660),Image.Resampling.LANCZOS)
    assert patch.size==(656,660),patch.size
    patch.save(base/'restore/keeper.png')

def build_recipes():
    """Use original recipes only, do not rebuild the Blender scene or rigs."""
    import ast, math, subprocess, textwrap
    import numpy as np
    from PIL import Image
    tmp=base/'restore'
    tmp.mkdir(exist_ok=True)
    root=Path.cwd().parents[1]
    def prior(path):
        return subprocess.check_output(['git','-C',str(root),'show','0da9a58:'+path])
    keeper_crop()
    source=tmp/'universal'
    for name in ['T_Superhero_Male_Dark_1K.png','T_Eye_Brown.png','T_Hair_1_BaseColor_1K.png','T_Peasant_BaseColor_1K.png']:
        save(source/name,original(Path('assets_external/characters_universal')/name))
    def recipe(name): return prior("art_source/"+name).decode('utf-8').replace('\r','')
    env=dict(SOURCE=source,np=np,Image=Image,math=math,TAU=math.tau,tmp=tmp)
    def piece(path,start,end):
        src=recipe(path)
        return src[src.index(start):src.index(end,src.index(start))]
    for function,name in [('wear_images','harl_by_the_hearth/author_harl.py'),('grain','brams_little_purse/author_purse.py')]:
        text=recipe(name)
        node=next(n for n in ast.parse(text).body if isinstance(n,ast.FunctionDef) and n.name==function)
        exec(ast.get_source_segment(text,node),env)
    env['wear_images'](tmp)
    env['grain'](tmp/'purse.png')
    exec(textwrap.dedent(piece('kael_travel_pack/author_pack.py','rng=np.random.default_rng(72385)','subprocess.run(').replace('\n        ','\n')),env)
    # Pull all three GDScript recipes from the corresponding scene author.
    timber=piece('mira_examination/author_lamp_board.gd','var image := Image.create_empty(512,','var texture := Portable')
    board=piece('bera_three_marks/bake_board.gd','var image := Image.create_empty(384,','var texture := Portable')
    linen=piece('bera_headcloth/bake_headcloth.gd','var weave := Image.create(72,','var thread := Portable')
    template="""extends SceneTree
var output:=OS.get_environment("AO_STUDIO")+"/restore/"
func _initialize()->void:
    for stem in ["skin","hair","eyes","linen","leather","nap","stone","purse","hide","weave","keeper"]:
        var img:=Image.load_from_file(output+stem+".png")
        img.generate_mipmaps()
        cache_ink(img,stem)
    bake_ash(true)
    bake_ash(false)
    kitchen()
    headcloth()
    quit()

func cache_ink(img:Image,stem:String)->void:
    var tex:=PortableCompressedTexture2D.new()
    tex.set_keep_compressed_buffer(true)
    tex.create_from_image(img,PortableCompressedTexture2D.COMPRESSION_MODE_LOSSLESS)
    if tex.get_width()!=img.get_width() or ResourceSaver.save(tex,output+stem+".res",ResourceSaver.FLAG_COMPRESS)!=OK:
        push_error(stem)
func bake_ash(dark:bool) -> void:
    @TIMBER@cache_ink(image,"trestle" if dark else "ash")
func kitchen()->void:
    @BOARD@cache_ink(image,"board")
func headcloth()->void:
    @LINEN@cache_ink(weave,"thread")
"""
    save(base/'grains.gd',template.replace('@TIMBER@',timber).replace('@BOARD@',board).replace('@LINEN@',linen).expandtabs(4).encode())

def fit():
    restore("prologue/anwen_and_sellas_forearm.res",["porch_512x512","porch_384x384","porch_128x128","keeper"])
    restore('deep_wood/kaels_open_travel_pack.res',['weave','hide','weave','weave'])
    restore('greyfen/bera_at_nessas.res',['thread'])
    restore('greyfen/bera_three_marks.res',['board'])
    restore('greyfen/harl_warms_elnas_shoes.res',['skin','eyes','hair','linen','leather','nap'])
    for name in ('left','right','stone'):
        restore('greyfen/harl_warms_elnas_shoes_'+name+'.res',['stone' if name=='stone' else 'leather'])
    restore('greyfen/mira_examination_lamp.res',['ash','trestle'])
    restore('wychwood/brams_little_purse.res',['purse'])

if __name__=='__main__':
    import sys
    if sys.argv[1:] == ['recipes']: build_recipes()
    else: fit()
