# Scores digit readers on MNIST test digits made to look like phone photos of
# loading-form boxes (photo_sim.py), read the way the website reads them
# (several networks averaged, each box read 7 times: moved and turned).
#   python3 score.py current            # the reader in digit-model.js now
#   python3 score.py model.npz model2.npz
import sys, re, base64, numpy as np
from multiprocessing import Pool
from photo_sim import load_mnist, photo_28

def js_models(path='../../pages/admin/entries/digit-model.js'):
    text = open(path).read(); out = []
    for m in re.finditer(r"\{channels:\[(\d+),(\d+)\],layers:\[(.*?)\],\s*data:'([^']+)'\}", text, re.S):
        layers = re.findall(r"\['(\w+)',(\d+),([0-9.eE+-]+)\]", m.group(3)); raw = np.frombuffer(base64.b64decode(m.group(4)), np.int8); P = {}; o = 0
        for name, size, scale in layers: size = int(size); P[name] = raw[o:o + size].astype(np.float32) * float(scale); o += size
        out.append(P)
    return out

def forward(P, x):
    """x: n x 28 x 28. Same network as digit-reader.js (conv5 + pool, conv3 + pool, dense)."""
    def conv_pool(x, w, b, k):
        n, cin, s, _ = x.shape; cout = b.size; pad = (k - 1) // 2; xp = np.pad(x, ((0, 0), (0, 0), (pad, pad), (pad, pad)))
        cols = np.stack([xp[:, :, i:i + s, j:j + s] for i in range(k) for j in range(k)], 2)  # n,cin,k*k,s,s
        z = np.einsum('ncqyx,ocq->noyx', cols, w.reshape(cout, cin, k * k)) + b[None, :, None, None]
        z = np.maximum(z, 0); return z.reshape(n, cout, s // 2, 2, s // 2, 2).max((3, 5))
    p1 = conv_pool(x[:, None], P['w1'], P['b1'], 5); p2 = conv_pool(p1, P['w2'], P['b2'], 3)
    s = p2.reshape(len(x), -1) @ P['w3'].reshape(10, -1).T + P['b3']
    e = np.exp(s - s.max(1, keepdims=True)); return e / e.sum(1, keepdims=True)

VARIANTS = [(0, 0, 0), (1, 0, 0), (-1, 0, 0), (0, 1, 0), (0, -1, 0), (0, 0, 7), (0, 0, -7)]
def move(pic, dx, dy, angle):
    a = np.deg2rad(angle); c, s = np.cos(a), np.sin(a); y, x = np.mgrid[0:28, 0:28]
    ux, uy = x - 13.5 - dx, y - 13.5 - dy; sx, sy = c * ux + s * uy + 13.5, -s * ux + c * uy + 13.5
    x0, y0 = np.floor(sx).astype(int), np.floor(sy).astype(int); fx, fy = sx - x0, sy - y0
    def at(xx, yy):
        ok = (xx >= 0) & (yy >= 0) & (xx <= 27) & (yy <= 27); out = np.zeros((28, 28)); out[ok] = pic[yy[ok], xx[ok]]; return out
    return at(x0, y0) * (1 - fx) * (1 - fy) + at(x0 + 1, y0) * fx * (1 - fy) + at(x0, y0 + 1) * (1 - fx) * fy + at(x0 + 1, y0 + 1) * fx * fy

def read(models, pics):
    total = np.zeros((len(pics), 10))
    for v in VARIANTS:
        batch = np.stack([move(p, *v) if any(v) else p for p in pics]).astype(np.float32)
        for P in models: total += forward(P, batch)
    return total / (len(VARIANTS) * len(models))

def _make(args):
    seed, digits = args; rng = np.random.default_rng(seed)
    return [photo_28(d, rng) for d in digits]

def test_set(n=10000, seed=2026):
    _, _, Xt, Yt = load_mnist()
    chunks = [(seed + i, Xt[i:i + 500]) for i in range(0, n, 500)]
    with Pool(4) as pool: pics = [p for part in pool.map(_make, chunks) for p in part]
    keep = [i for i, p in enumerate(pics) if p is not None]
    return np.stack([pics[i] for i in keep]), Yt[keep], n - len(keep)

if __name__ == '__main__':
    models = js_models() if sys.argv[1] == 'current' else [dict(np.load(f)) for f in sys.argv[1:]]
    X, Y, empty = test_set()
    chances = read(models, X); guess = chances.argmax(1); conf = chances.max(1)
    acc = (guess == Y).mean(); sure = conf >= .8
    print(f'{" ".join(sys.argv[1:])}: {acc * 100:.2f}% right on {len(Y)} photo-like boxes ({empty} read as empty); '
          f'when sure (>=80%): {(guess[sure] == Y[sure]).mean() * 100:.2f}% right on {sure.mean() * 100:.0f}% of boxes')
    # The clubs' own held-back boxes (samples_to_npy.py): the score that matters most.
    import os
    if os.path.exists('real.npy'):
        RX = np.load('real.npy').astype(np.float32); RY = np.array([int(c) for c in open('real.txt').read().strip()])
        rc = read(models, RX); rg = rc.argmax(1); rs = rc.max(1) >= .8
        print(f'  club boxes: {(rg == RY).mean() * 100:.2f}% right on {len(RY)}; when sure: {(rg[rs] == RY[rs]).mean() * 100 if rs.any() else 0:.2f}% on {rs.mean() * 100:.0f}%')
        for d in range(10):
            m = RY == d
            if m.any(): print(f'    {d}: {(rg[m] == d).mean() * 100:5.1f}% of {int(m.sum())}' + (f'  (most often read as {np.bincount(rg[m & (rg != d)], minlength=10).argmax()})' if (m & (rg != d)).any() else ''))
