# Turns the handwriting samples downloaded on Super Admin › Setup
# (avilonx-handwriting-YYYY-MM-DD.json) into training data:
#   data/real_train.npz  X: N×28×28 (0..1), Y: digits      used by train.py
#   real.npy / real.txt  the held-back fifth, never trained on   checked by train.py and score.py
#   python3 samples_to_npy.py avilonx-handwriting-2026-12-06.json
# Every fifth sample (by its id) is held back, so the same boxes stay in the
# check from one download to the next.
import sys, json, base64, os, numpy as np

src = sys.argv[1]
data = json.load(open(src))
samples = data['samples'] if isinstance(data, dict) else data
X, Y, ids, wrong = [], [], [], 0
for s in samples:
    raw = base64.b64decode(s['pixels'])
    if len(raw) != 784 or not str(s.get('digit', '')).isdigit(): continue
    X.append(np.frombuffer(raw, np.uint8).reshape(28, 28).astype(np.float32) / 255)
    Y.append(int(s['digit'])); ids.append(int(s.get('id', len(ids))))
    wrong += s.get('read') is not None and str(s['read']) != str(s['digit'])
if not X: sys.exit('No samples in ' + src)
X, Y, ids = np.stack(X), np.array(Y), np.array(ids)
test = ids % 5 == 0
os.makedirs('data', exist_ok=True)
np.savez_compressed('data/real_train.npz', X=X[~test], Y=Y[~test])
np.save('real.npy', X[test]); open('real.txt', 'w').write(''.join(map(str, Y[test])))
print(f'{len(X)} samples ({wrong} were read wrong and fixed): {int((~test).sum())} to train on, {int(test.sum())} held back for checking')
print('digits:', ' '.join(f'{d}:{int((Y == d).sum())}' for d in range(10)))
