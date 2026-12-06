# Handwritten digit reader (loading form)

`pages/admin/entries/digit-reader.js` reads the member ID and ring number boxes
of the AvilonX loading form with two small neural networks (two convolution
layers each), trained differently; their chances are averaged, and each box is
read a few times, moved and turned slightly. Its weights are in
`pages/admin/entries/digit-model.js`. Everything runs in the browser, offline.

What makes it accurate, besides the networks:
- **Matching** (`form-match.js`): each member ID is matched to the club's
  registered members, and each ring to the member's bonded birds or, without
  bonding, to the rings of their earlier races. Ring letters are snapped to the
  prefixes the club uses. A sticker whose barcode was not read gets the number
  its neighbours' barcodes say (stickers stuck in order), if it is registered.
- **Photos**: the camera takes the photo by itself when the 4 corner squares
  are found and the phone is still, and refuses a blurry one.
- **The printed form** shows how to write the digits (1 one stroke, 4 open,
  7 with a bar) and asks for a dark pen.

## Your clubs' own handwriting (the biggest gain)

Every time a club saves rows read from a scanned loading form, each digit box
is kept with the digit that was saved after checking (table
`handwriting_samples`, newest 20,000 per club). Then:

1. Super Admin › Setup › **Handwriting samples** › Download samples (JSON).
2. `python3 samples_to_npy.py avilonx-handwriting-YYYY-MM-DD.json`
   (writes `data/real_train.npz` to train on, and `real.npy` / `real.txt`,
   every fifth sample, held back to check with).
3. Train and compare (below). `score.py` then also scores the held-back club
   boxes, digit by digit: that is the number that matters.

A few hundred forms are plenty. Keep the JSON private: it is your members' handwriting.

## Training

```bash
cd tools/digit-model && npm install          # not needed: get-data.sh fetches MNIST
bash get-data.sh                             # MNIST (70,000 digits)
bash get-data.sh emnist                      # optional: EMNIST digits (240,000 more; 540 MB download)
python3 make_photo_train.py                  # MNIST digits made to look like phone photos of boxes
python3 samples_to_npy.py avilonx-handwriting-….json   # optional: your clubs' boxes
python3 train.py . 10 7 model.npz 16 32      # folder, epochs, seed, output, channels
python3 train.py . 10 11 model2.npz 16 32
python3 score.py current                     # the reader on the website now
python3 score.py model.npz model2.npz        # the new one: keep it only if it is better
python3 export.py . model.npz model2.npz     # writes pages/admin/entries/digit-model.js
```

- Training uses MNIST, digits in this computer's fonts, photo-like MNIST
  digits (`photo_sim.py`), EMNIST if downloaded, and your clubs' boxes,
  repeated to about a fifth of each epoch so they count more. Digits are
  tilted, bent (elastic distortion), moved, and drawn thinner or thicker; a 1
  with a flag and a 7 with a bar are added, as written here.
- `prep.py` is the preprocessing, step for step the same as `boxTo28` in
  `digit-reader.js`; change both together.
- After exporting, check whole forms: `node tools/form-accuracy/run.mjs`
  (test forms) and `node tools/form-accuracy/run.mjs photos <folder>` (your
  photos with typed answers), before and after.

The MNIST digits are by Yann LeCun, Corinna Cortes and Christopher Burges
(CC BY-SA 3.0); EMNIST by Gregory Cohen, Saeed Afshar, Jonathan Tapson and
André van Schaik (NIST).
