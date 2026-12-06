#!/usr/bin/env bash
# The 70,000 MNIST handwritten digits (Yann LeCun, Corinna Cortes, Christopher Burges; CC BY-SA 3.0).
set -e; mkdir -p data; cd data
for f in train-images-idx3-ubyte train-labels-idx1-ubyte t10k-images-idx3-ubyte t10k-labels-idx1-ubyte; do
  [ -f $f.gz ] || curl -fsSLO https://storage.googleapis.com/cvdf-datasets/mnist/$f.gz
done
# Optional: EMNIST digits (240,000 more digits; Cohen, Afshar, Tapson, van Schaik 2017,
# NIST). The NIST download is one 540 MB zip:   bash get-data.sh emnist
if [ "${1:-}" = emnist ] && [ ! -f emnist-digits-train-images-idx3-ubyte.gz ]; then
  curl -fSLo emnist.zip https://biometrics.nist.gov/cs_links/EMNIST/gzip.zip
  unzip -j -o emnist.zip 'gzip/emnist-digits-train-*' && rm emnist.zip
fi
