# Trains the handwritten digit reader of the AvilonX loading form.
#   cd tools/digit-model && bash get-data.sh && python3 make_photo_train.py
#   python3 samples_to_npy.py avilonx-handwriting-….json   (optional: the clubs' own boxes)
#   python3 train.py . 10 7 model.npz 16 32 && python3 train.py . 10 11 model2.npz 16 32
#   python3 score.py model.npz model2.npz      (compare with: python3 score.py current)
#   python3 export.py . model.npz model2.npz
# Arguments: folder, epochs, seed, output, channels of the two layers. Data: the
# 60,000 MNIST training digits, digits in this computer's fonts, and the same
# MNIST digits made to look like phone photos of form boxes (photo_sim.py).
# Optional: EMNIST digits (data/emnist-digits-*.gz, see get-data.sh) and the
# clubs' own boxes (data/real_train.npz from samples_to_npy.py), which are
# repeated so they make up about a fifth of each epoch: the members' handwriting
# counts more than MNIST's.
# export.py turns the models into pages/admin/entries/digit-model.js; the reader averages them.
import numpy as np, json, sys, time, os
from PIL import Image, ImageDraw
D=sys.argv[1]; SEED=int(sys.argv[3]) if len(sys.argv)>3 else 7; OUT=sys.argv[4] if len(sys.argv)>4 else 'model.npz'; rng=np.random.default_rng(SEED)
sys.path.insert(0,D);from photo_sim import load_mnist
X,Y,Xt,Yt=load_mnist(f'{D}/data');X=X.astype(np.float32)/255;Y=Y.astype(np.int64);Xt=Xt[:2000].astype(np.float32)/255;Yt=Yt[:2000].astype(np.int64)
ph=np.load(f'{D}/data/photo_train.npz');PX,PY=ph['X'].astype(np.float32),ph['Y'].astype(np.int64)
print('MNIST',X.shape,'photo-like',PX.shape)
# EMNIST digits (240,000 more writers' digits; stored transposed in the files).
if os.path.exists(f'{D}/data/emnist-digits-train-images-idx3-ubyte.gz'):
    import gzip
    EX=np.frombuffer(gzip.open(f'{D}/data/emnist-digits-train-images-idx3-ubyte.gz').read(),np.uint8,offset=16).reshape(-1,28,28).transpose(0,2,1)
    EY=np.frombuffer(gzip.open(f'{D}/data/emnist-digits-train-labels-idx1-ubyte.gz').read(),np.uint8,offset=8)
    keep=rng.permutation(len(EX))[:int(os.environ.get('EMNIST_COUNT','120000'))]
    X=np.concatenate([X,EX[keep].astype(np.float32)/255]);Y=np.concatenate([Y,EY[keep].astype(np.int64)])
    print('EMNIST digits added',len(keep))
# Digits drawn in the fonts on this computer, so neat print-like writing reads
# too. (Liberation Sans is left out: the browser test writes its digits in it.)
import glob
from PIL import ImageFont
sys.path.insert(0,D);from prep import to28
fonts=[f for f in glob.glob('/usr/share/fonts/**/*.[ot]tf',recursive=True) if 'LiberationSans' not in os.path.basename(f)]
FX,FY=[],[]
for f in fonts:
    try:font=ImageFont.truetype(f,40)
    except Exception:continue
    for d in range(10):
        im=Image.new('L',(64,64),0);ImageDraw.Draw(im).text((12,4),str(d),fill=255,font=font)
        p=to28(np.asarray(im,dtype=np.float32)/255)
        if p is not None:FX.append(p.astype(np.float32));FY.append(d)
if FX:
    FX=np.stack(FX);FY=np.array(FY);reps=max(1,int(len(X)*.12/len(FX)))
    X=np.concatenate([X]+[FX]*reps);Y=np.concatenate([Y]+[FY]*reps)
NCLEAN=len(X)
X=np.concatenate([X,PX]);Y=np.concatenate([Y,PY])
# The clubs' own boxes: already as the website sees them, so only lightly moved
# while training (REAL: their first index). Repeated to about a fifth of the data.
REAL=len(X)
if os.path.exists(f'{D}/data/real_train.npz'):
    rt=np.load(f'{D}/data/real_train.npz');RX,RY=rt['X'].astype(np.float32),rt['Y'].astype(np.int64)
    reps=max(1,int(len(X)*.25/max(1,len(RX))))
    X=np.concatenate([X]+[RX]*reps);Y=np.concatenate([Y]+[RY]*reps)
    print('club boxes',len(RX),'x',reps)
print('font digits',len(FX),'training samples',len(X))
import os
# Optional check: boxes cut from a real photo (real.npy: N×28×28 made with prep.py, real.txt: their digits).
real=np.load(f'{D}/real.npy').astype(np.float32) if os.path.exists(f'{D}/real.npy') else None
realY=np.array([int(c) for c in open(f'{D}/real.txt').read().strip()]) if real is not None else None
def maxf(a):
    p=np.pad(a,1);return np.max([p[i:i+28,j:j+28] for i in range(3) for j in range(3)],0)
def minf(a):
    p=np.pad(a,1);return np.min([p[i:i+28,j:j+28] for i in range(3) for j in range(3)],0)
def styles(img, digit):
    """Ways of writing common here but rare in MNIST: a 1 with a flag at the top, a 7 with a bar."""
    if digit not in (1, 7) or rng.random() > .5: return img
    ys, xs = np.nonzero(img > .5)
    if not len(ys): return img
    im = Image.fromarray((img * 255).astype(np.uint8)); d = ImageDraw.Draw(im); w = int(rng.integers(2, 4))
    if digit == 1:
        top = ys.argmin(); x, y = int(xs[top]), int(ys[top])
        d.line([(x, y), (x - int(rng.integers(3, 7)), y + int(rng.integers(2, 6)))], fill=255, width=w)
    else:
        mid = (ys.min() + ys.max()) // 2; row = xs[np.abs(ys - mid) <= 1]
        if len(row): c = int(row.mean()); d.line([(c - int(rng.integers(3, 6)), mid), (c + int(rng.integers(3, 6)), mid)], fill=255, width=w)
    return np.asarray(im, dtype=np.float32) / 255
def elastic(img,alpha=None,sigma=4.):
    """Bends the strokes a little, as a hand does (Simard et al. 2003): a smooth random field moves each pixel."""
    alpha=rng.uniform(4,9) if alpha is None else alpha
    def smooth(f):
        k=np.exp(-np.arange(-8,9)**2/(2*sigma**2));k/=k.sum()
        f=np.apply_along_axis(lambda r:np.convolve(r,k,'same'),0,f);return np.apply_along_axis(lambda r:np.convolve(r,k,'same'),1,f)
    dx=smooth(rng.uniform(-1,1,(28,28)))*alpha;dy=smooth(rng.uniform(-1,1,(28,28)))*alpha
    y,x=np.mgrid[0:28,0:28];sx=np.clip(x+dx,0,27);sy=np.clip(y+dy,0,27);x0=np.floor(sx).astype(int);y0=np.floor(sy).astype(int)
    x1=np.minimum(x0+1,27);y1=np.minimum(y0+1,27);fx=sx-x0;fy=sy-y0
    return img[y0,x0]*(1-fx)*(1-fy)+img[y0,x1]*fx*(1-fy)+img[y1,x0]*(1-fx)*fy+img[y1,x1]*fx*fy
def light(img):
    """A real box: moved a pixel, turned a few degrees, now and then bent."""
    o=img if rng.random()<.5 else elastic(img,rng.uniform(2,5))
    im=Image.fromarray((np.clip(o,0,1)*255).astype(np.uint8)).rotate(rng.uniform(-6,6),resample=Image.BILINEAR,translate=(int(rng.integers(-1,2)),int(rng.integers(-1,2))))
    return np.asarray(im,dtype=np.float32)/255
def aug(img):
    if rng.random()<.3:img=elastic(img)
    a=rng.uniform(-14,14)*np.pi/180;sc=rng.uniform(.8,1.12);sh=rng.uniform(-.25,.25);sx=rng.uniform(.8,1.15)
    c,s=np.cos(a),np.sin(a);M=np.array([[c*sx,-s+sh],[s,c]])/sc;Mi=M
    t=np.array([13.5,13.5])-Mi@np.array([13.5+rng.uniform(-2,2),13.5+rng.uniform(-2,2)])
    im=Image.fromarray((img*255).astype(np.uint8)).transform((28,28),Image.AFFINE,(Mi[0,0],Mi[0,1],t[0],Mi[1,0],Mi[1,1],t[1]),resample=Image.BILINEAR)
    o=np.asarray(im,dtype=np.float32)/255;r=rng.random()
    if r<.35:o=np.clip((o-.45)*2.2,0,1)            # thin pen
    elif r<.5:o=np.clip(o*.6+minf(o)*.4,0,1)
    elif r<.62:o=maxf(o)                           # thick pen
    if rng.random()<.3:o=np.clip(o+rng.normal(0,.05,o.shape)*(rng.random()<.5),0,1)
    return o
def im2col(x,k,pad):
    n,c,h,w=x.shape;xp=np.pad(x,((0,0),(0,0),(pad,pad),(pad,pad)))
    cols=np.empty((n,c,k,k,h,w),dtype=x.dtype)
    for i in range(k):
        for j in range(k):cols[:,:,i,j]=xp[:,:,i:i+h,j:j+w]
    return cols.transpose(0,4,5,1,2,3).reshape(n*h*w,c*k*k)
def col2im(cols,shape,k,pad):
    n,c,h,w=shape;cols=cols.reshape(n,h,w,c,k,k).transpose(0,3,4,5,1,2);xp=np.zeros((n,c,h+2*pad,w+2*pad),dtype=cols.dtype)
    for i in range(k):
        for j in range(k):xp[:,:,i:i+h,j:j+w]+=cols[:,:,i,j]
    return xp[:,:,pad:pad+h,pad:pad+w]
C1,C2=(int(sys.argv[5]),int(sys.argv[6])) if len(sys.argv)>6 else (12,24)
P={'w1':rng.normal(0,np.sqrt(2/25),(C1,1*25)).astype(np.float32),'b1':np.zeros(C1,np.float32),
   'w2':rng.normal(0,np.sqrt(2/(C1*9)),(C2,C1*9)).astype(np.float32),'b2':np.zeros(C2,np.float32),
   'w3':rng.normal(0,np.sqrt(1/(C2*49)),(10,C2*49)).astype(np.float32),'b3':np.zeros(10,np.float32)}
def forward(x,cache=False):
    n=x.shape[0];c1=im2col(x,5,2);z1=(c1@P['w1'].T+P['b1']).reshape(n,28,28,C1).transpose(0,3,1,2);a1=np.maximum(z1,0)
    p1=a1.reshape(n,C1,14,2,14,2).max((3,5))
    c2=im2col(p1,3,1);z2=(c2@P['w2'].T+P['b2']).reshape(n,14,14,C2).transpose(0,3,1,2);a2=np.maximum(z2,0)
    p2=a2.reshape(n,C2,7,2,7,2).max((3,5));f=p2.reshape(n,-1);out=f@P['w3'].T+P['b3']
    return (out,(x,c1,a1,p1,c2,a2,p2,f)) if cache else out
def pool_back(dp,a):
    n,c,h,w=a.shape;r=a.reshape(n,c,h//2,2,w//2,2);m=r.max((3,5),keepdims=True);mask=(r==m)
    return (mask*dp[:,:,:,None,:,None]).reshape(a.shape)
def step(x,y):
    out,(x,c1,a1,p1,c2,a2,p2,f)=forward(x,True);n=len(y)
    e=np.exp(out-out.max(1,keepdims=True));pr=e/e.sum(1,keepdims=True);loss=-np.log(pr[np.arange(n),y]+1e-9).mean()
    d=pr;d[np.arange(n),y]-=1;d/=n;G={}
    G['w3']=d.T@f;G['b3']=d.sum(0);df=d@P['w3'];dp2=df.reshape(p2.shape)
    da2=pool_back(dp2,a2)*(a2>0);dz2=da2.transpose(0,2,3,1).reshape(-1,C2)
    G['w2']=dz2.T@c2;G['b2']=dz2.sum(0);dc2=dz2@P['w2'];dp1=col2im(dc2,p1.shape,3,1)
    da1=pool_back(dp1,a1)*(a1>0);dz1=da1.transpose(0,2,3,1).reshape(-1,C1)
    G['w1']=dz1.T@c1;G['b1']=dz1.sum(0);return loss,G
M={k:np.zeros_like(v) for k,v in P.items()};V={k:np.zeros_like(v) for k,v in P.items()};t=0
def acc(x,y):return (np.concatenate([forward(x[i:i+500,None]).argmax(1) for i in range(0,len(x),500)])==y).mean()
EP=int(sys.argv[2]) if len(sys.argv)>2 else 12
for ep in range(EP):
    t0=time.time();lr=2e-3*(.5**(ep//4));order=rng.permutation(len(X));L=0
    for b in range(0,len(X),64):
        ids=order[b:b+64];xb=np.stack([aug(styles(X[i],Y[i])) if i<NCLEAN else light(X[i]) if i>=REAL else (aug(X[i]) if rng.random()<.5 else X[i]) for i in ids])[:,None].astype(np.float32)
        loss,G=step(xb,Y[ids]);L+=loss;t+=1
        for k in P:
            M[k]=.9*M[k]+.1*G[k];V[k]=.999*V[k]+.001*G[k]**2
            P[k]-=lr*(M[k]/(1-.9**t))/(np.sqrt(V[k]/(1-.999**t))+1e-8)
    check=''
    if real is not None:pr=np.concatenate([forward(real[i:i+500,None]).argmax(1) for i in range(0,len(real),500)]);check=f' club boxes {(pr==realY).mean()*100:.1f}% ({(pr==realY).sum()}/{len(realY)})'
    print(f'epoch {ep} loss {L/(len(X)/64):.3f} test {acc(Xt,Yt):.3f}{check} {time.time()-t0:.0f}s',flush=True)
np.savez(f'{D}/{OUT}',**P)
