# Makes a handwritten digit look like a phone photo of a filled loading-form box,
# then prepares it exactly like the website does (prep.box_ink + to28), so the
# digit reader can be trained on and scored against what it really sees.
import gzip, io, numpy as np
from PIL import Image, ImageFilter
from prep import box_ink

def load_mnist(folder='data'):
    def imgs(f): return np.frombuffer(gzip.open(f'{folder}/{f}').read(), np.uint8, offset=16).reshape(-1, 28, 28)
    def labs(f): return np.frombuffer(gzip.open(f'{folder}/{f}').read(), np.uint8, offset=8)
    return (imgs('train-images-idx3-ubyte.gz'), labs('train-labels-idx1-ubyte.gz'),
            imgs('t10k-images-idx3-ubyte.gz'), labs('t10k-labels-idx1-ubyte.gz'))

def _weights(n, m):
    # Overlap of source pixel x with target cell j (area resize, as areaResize in digit-reader.js).
    edges = np.linspace(0, n, m + 1); W = np.zeros((m, n))
    for j in range(m):
        a, b = edges[j], edges[j + 1]
        for x in range(int(np.floor(a)), int(np.ceil(b))):
            W[j, x] = max(0.0, min(b, x + 1) - max(a, x))
    return W

def to28(ink):
    """Same result as prep.to28 (separable area resize, much faster)."""
    mask = ink > 0.35
    if mask.sum() < 3: return None
    ys, xs = np.nonzero(mask)
    a = ink[ys.min():ys.max() + 1, xs.min():xs.max() + 1]
    h, w = a.shape; s = 20 / max(h, w)
    nh, nw = max(1, round(h * s)), max(1, round(w * s))
    Wy, Wx = _weights(h, nh), _weights(w, nw)
    small = (Wy @ a @ Wx.T) / (Wy.sum(1)[:, None] * Wx.sum(1)[None, :])
    m = small.sum()
    cy = (small.sum(1) * np.arange(nh)).sum() / m; cx = (small.sum(0) * np.arange(nw)).sum() / m
    oy = min(max(int(round(13.5 - cy)), 0), 28 - nh); ox = min(max(int(round(13.5 - cx)), 0), 28 - nw)
    out = np.zeros((28, 28)); out[oy:oy + nh, ox:ox + nw] = small
    return np.clip(out, 0, 1)

def photo_box(digit, rng):
    """digit: 28x28 uint8 (MNIST, white on black). Returns a grey crop of one box (0..255)."""
    W = int(rng.integers(30, 62)); H = int(W * rng.uniform(1.0, 1.35))
    big = 4                                             # draw at 4x, shrink at the end (anti-aliasing)
    canvas = np.zeros((H * big, W * big), np.float32)   # ink amount 0..1
    # The digit: its own size and place in the box, pen thicker or thinner.
    d = Image.fromarray(digit)
    th = int(H * big * rng.uniform(.5, .82)); tw = min(W * big - 4, max(4, int(th * rng.uniform(.75, 1.05))))
    d = d.resize((tw, th), Image.BILINEAR)
    pen = rng.random()
    if pen < .3: d = d.filter(ImageFilter.MinFilter(5))       # thin pen
    elif pen < .55: d = d.filter(ImageFilter.MaxFilter(5))    # thick pen / marker
    dg = np.asarray(d, np.float32) / 255
    oy = int((H * big - th) / 2 + rng.normal(0, H * big * .06)); ox = int((W * big - tw) / 2 + rng.normal(0, W * big * .07))
    oy = min(max(oy, 0), H * big - th); ox = min(max(ox, 0), W * big - tw)
    canvas[oy:oy + th, ox:ox + tw] = np.maximum(canvas[oy:oy + th, ox:ox + tw], dg)
    # Paper (with a shadow across it), pen darkness, the printed grey box border.
    paper = rng.uniform(150, 245); gy, gx = np.mgrid[0:H * big, 0:W * big]
    shade = 1 - rng.uniform(0, .18) * (gx / (W * big) * rng.uniform(-1, 1) + gy / (H * big) * rng.uniform(-1, 1)) ** 2
    pen_level = paper * rng.uniform(.12, .55)
    img = paper * shade * (1 - canvas) + pen_level * canvas
    lw = int(big * rng.uniform(.8, 2.2)); border = paper * rng.uniform(.45, .8)
    img[:lw, :] = np.minimum(img[:lw, :], border); img[-lw:, :] = np.minimum(img[-lw:, :], border)
    img[:, :lw] = np.minimum(img[:, :lw], border); img[:, -lw:] = np.minimum(img[:, -lw:], border)
    im = Image.fromarray(np.clip(img, 0, 255).astype(np.uint8)).resize((W, H), Image.BILINEAR)
    # The box as found on the page: a little off (part of the border inside, or cut).
    pad = int(W * .12); framed = Image.new('L', (W + 2 * pad, H + 2 * pad), int(paper)); framed.paste(im, (pad, pad))
    dx, dy = int(rng.normal(0, W * .05)), int(rng.normal(0, H * .05))
    im = framed.crop((pad + dx, pad + dy, pad + dx + W, pad + dy + H))
    # Camera: blur, noise, JPEG.
    if rng.random() < .7: im = im.filter(ImageFilter.GaussianBlur(rng.uniform(.2, 1.1)))
    a = np.asarray(im, np.float32)
    if rng.random() < .6: a = a + rng.normal(0, rng.uniform(1, 9), a.shape)
    im = Image.fromarray(np.clip(a, 0, 255).astype(np.uint8))
    if rng.random() < .7:
        buf = io.BytesIO(); im.save(buf, 'JPEG', quality=int(rng.integers(35, 92))); im = Image.open(buf)
    return np.asarray(im, np.float32)

def photo_28(digit, rng):
    """The 28x28 picture the website's reader would get for this digit, or None (box read as empty)."""
    return to28(box_ink(photo_box(digit, rng)))
