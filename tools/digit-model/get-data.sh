#!/usr/bin/env bash
# The 70,000 MNIST handwritten digits (Yann LeCun, Corinna Cortes, Christopher Burges; CC BY-SA 3.0).
set -e; mkdir -p data; cd data
for f in train-images-idx3-ubyte train-labels-idx1-ubyte t10k-images-idx3-ubyte t10k-labels-idx1-ubyte; do
  [ -f $f.gz ] || curl -fsSLO https://storage.googleapis.com/cvdf-datasets/mnist/$f.gz
done
