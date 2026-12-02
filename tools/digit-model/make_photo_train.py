# Photo-like versions of the 60,000 MNIST training digits (photo_sim.py), saved
# to data/photo_train.npz for train.py. Different seeds from score.py's test set.
import numpy as np
from multiprocessing import Pool
from photo_sim import load_mnist, photo_28

def make(args):
    seed, digits = args; rng = np.random.default_rng(seed); return [photo_28(d, rng) for d in digits]

if __name__ == '__main__':
    X, Y, _, _ = load_mnist()
    chunks = [(100000 + i, X[i:i + 1000]) for i in range(0, len(X), 1000)]
    with Pool(4) as pool: pics = [p for part in pool.map(make, chunks) for p in part]
    keep = [i for i, p in enumerate(pics) if p is not None]
    np.savez_compressed('data/photo_train.npz', X=np.stack([pics[i] for i in keep]).astype(np.float32), Y=Y[keep])
    print('photo-like training digits', len(keep), 'of', len(X))
