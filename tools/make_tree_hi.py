# tree.glb -> tree_hi.glb: bölmə + yarpaq/qabıq relyefi
import numpy as np,json,struct
b=open('models/tree.glb','rb').read();jl=struct.unpack_from('<I',b,12)[0];j=json.loads(b[20:20+jl]);data=b[28+jl:]
def get(i,t):
    a=j['accessors'][i];v=j['bufferViews'][a['bufferView']]
    return np.frombuffer(data,t,a['count']*(3 if a['type']=='VEC3' else 1),v['byteOffset']).reshape(-1,3)
out=b'';views=[];acc=[];total=0
def add(x,ct,tp,tg):
    global out
    raw=x.tobytes();views.append(dict(buffer=0,byteOffset=len(out),byteLength=len(raw),target=tg));out+=raw
    a=dict(bufferView=len(views)-1,componentType=ct,type=tp,count=x.size if tp=='SCALAR' else len(x))
    if tp=='VEC3':a.update(min=x.min(0).tolist(),max=x.max(0).tolist())
    acc.append(a);return len(acc)-1
for k,p in enumerate(j['meshes'][0]['primitives']):
    at=p['attributes'];P,N,C=(get(at[n],'<f4') for n in('POSITION','NORMAL','COLOR_0'));I=get(p['indices'],'<u4')
    E=np.sort(np.concatenate([I[:,[0,1]],I[:,[1,2]],I[:,[2,0]]]),1);U,inv=np.unique(E,axis=0,return_inverse=True)
    m01,m12,m20=(len(P)+inv.ravel()).reshape(3,-1)
    P,N,C=(np.concatenate([x,(x[U[:,0]]+x[U[:,1]])/2]) for x in(P,N,C))
    a0,a1,a2=I.T;I=np.concatenate([np.c_[a0,m01,m20],np.c_[m01,a1,m12],np.c_[m20,m12,a2],np.c_[m01,m12,m20]]).astype('<u4')
    N=N/(np.linalg.norm(N,axis=1,keepdims=True)+1e-9);x,y,z=P.T
    bump=.11*np.sin(13*x)*np.sin(15*y)*np.sin(14*z) if k else .025*np.sin(34*x)*np.sin(34*z)
    P=(P+N*bump[:,None]).astype('<f4')
    F=np.cross(P[I[:,1]]-P[I[:,0]],P[I[:,2]]-P[I[:,0]])
    w=np.unique(P.round(3),axis=0,return_inverse=True)[1].ravel();S=np.zeros((w.max()+1,3))
    for c in range(3):np.add.at(S,w[I[:,c]],F)
    S=S[w];S=(S/(np.linalg.norm(S,axis=1,keepdims=True)+1e-12)).astype('<f4')
    p['attributes']=dict(POSITION=add(P,5126,'VEC3',34962),NORMAL=add(S,5126,'VEC3',34962),COLOR_0=add(C.astype('<f4'),5126,'VEC3',34962))
    p['indices']=add(I.ravel(),5125,'SCALAR',34963);total+=len(I)
j.update(accessors=acc,bufferViews=views,buffers=[{'byteLength':len(out)}]);t=json.dumps(j).encode();t+=b' '*(-len(t)%4)
open('models/tree_hi.glb','wb').write(struct.pack('<III',0x46546C67,2,28+len(t)+len(out))+struct.pack('<II',len(t),0x4E4F534A)+t+struct.pack('<II',len(out),0x004E4942)+out)
print('tree_hi triangles',total)
