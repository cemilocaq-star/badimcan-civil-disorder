# GLB modellərinə vertex rəngi kimi ambient occlusion yazır: python3 tools/bake_ao.py
import numpy as np,json,struct,glob
rng=np.random.default_rng(1)
for f in sorted(glob.glob('models/*.glb')):
    b=open(f,'rb').read();jl=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+jl]);data=b[28+jl:]
    def get(i,t):
        a=j['accessors'][i];v=j['bufferViews'][a['bufferView']]
        return np.frombuffer(data,t,a['count']*(3 if a['type']=='VEC3' else 1),v['byteOffset'])
    prims=j['meshes'][0]['primitives']
    if 'COLOR_0' in prims[0]['attributes']:print(f,'already baked');continue
    P=[get(p['attributes']['POSITION'],'<f4').reshape(-1,3) for p in prims]
    N=[get(p['attributes']['NORMAL'],'<f4').reshape(-1,3) for p in prims]
    I=[get(p['indices'],'<u4').reshape(-1,3) for p in prims]
    C=np.concatenate([p[i].mean(1) for p,i in zip(P,I)]);Cn=np.concatenate([n[i].mean(1) for n,i in zip(N,I)])
    A=np.concatenate([np.linalg.norm(np.cross(p[i[:,1]]-p[i[:,0]],p[i[:,2]]-p[i[:,0]]),axis=1)/2 for p,i in zip(P,I)])
    S=rng.choice(len(C),4000,p=A/A.sum());Q,Qn,area=C[S],Cn[S],A.sum()/4000
    for k,p in enumerate(prims):
        ao=np.empty(len(P[k]),'f4')
        for s in range(0,len(ao),1000):
            d=Q[None]-P[k][s:s+1000,None];r2=(d*d).sum(-1)+1e-6;r=np.sqrt(r2)
            ci=np.clip((d*N[k][s:s+1000,None]).sum(-1)/r,0,1);cj=np.clip(-(d*Qn[None]).sum(-1)/r,0,1)
            ao[s:s+1000]=np.clip(1-1.3*(area*ci*cj/(np.pi*r2+area)).sum(1),.3,1)
        col=np.repeat(ao[:,None],3,1).astype('<f4').tobytes()
        j['bufferViews'].append(dict(buffer=0,byteOffset=len(data),byteLength=len(col),target=34962));data+=col
        j['accessors'].append(dict(bufferView=len(j['bufferViews'])-1,componentType=5126,type='VEC3',count=len(ao)))
        p['attributes']['COLOR_0']=len(j['accessors'])-1
        print(f,'surface',k,'ao min %.2f mean %.2f'%(ao.min(),ao.mean()))
    j['buffers'][0]['byteLength']=len(data);t=json.dumps(j).encode();t+=b' '*(-len(t)%4)
    open(f,'wb').write(struct.pack('<III',0x46546C67,2,28+len(t)+len(data))+struct.pack('<II',len(t),0x4E4F534A)+t+struct.pack('<II',len(data),0x004E4942)+data)
