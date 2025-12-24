#!/bin/bash
set -eo pipefail

echo "=== Vast provisioning started ==="

export DEBIAN_FRONTEND=noninteractive

# System packages
apt update
apt install -y \
    git \
    cmake \
    build-essential \
    wget \
    unzip \
    imagemagick

# Initialize conda
source /opt/conda/etc/profile.d/conda.sh

cd /workspace

# Clone repo if not present
if [ ! -d "triangle-splatting2" ]; then
    git clone https://github.com/trianglesplatting2/triangle-splatting2 --recursive
fi

cd triangle-splatting2

# Create conda env if missing
if ! conda env list | grep -q triangle-splatting2; then
    conda create -y -n triangle-splatting2 python=3.11
fi

conda activate triangle-splatting2

# Install CUDA + PyTorch
conda install -y -c nvidia/label/cuda-12.6.0 cuda
pip install --upgrade pip
pip install torch==2.7.1 torchvision==0.22.1

# Python deps
pip install --no-build-isolation -r requirements.txt

# Build rasterization submodule
cd submodules/diff-triangle2-rasterization
pip install --no-build-isolation .
cd ../..

# Build simple-knn
cd simple-knn
pip install --no-build-isolation .
cd ..

# ------------------------------------------------------------------
# Setup oneAPI TBB (MOVED UP as requested)
# ------------------------------------------------------------------

if [ -f "oneapi-tbb-2022.2.0-lin.tgz" ]; then
    tar -xvf oneapi-tbb-2022.2.0-lin.tgz
fi

if [ -f "oneapi-tbb-2022.2.0-lin.tar" ]; then
    tar -xvf oneapi-tbb-2022.2.0-lin.tar
fi

if [ -d "oneapi-tbb-2022.2.0" ]; then
    source oneapi-tbb-2022.2.0/env/vars.sh
fi

# ------------------------------------------------------------------
# Build dependencies (AFTER TBB is set)
# ------------------------------------------------------------------

conda install -y -c conda-forge pybind11 pybind11-global tbb-devel

# Configure & build
mkdir -p build

cmake -S . -B build \
  -DCMAKE_INSTALL_PREFIX="$(pwd)/triangulation" \
  -Dpybind11_DIR=$(python - <<EOF
import pybind11; print(pybind11.get_cmake_dir())
EOF
) \
  -DTBB_DIR=$TBBROOT/lib/cmake/tbb || true

cmake --build build
cmake --install build

echo "=== Vast provisioning completed successfully ==="