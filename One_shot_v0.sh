#!/bin/bash
# -----------------------------------------------------------------------------
# one_shot_v0.sh 
#
# MIT License - Copyright (c) Jayaraman R P
# -----------------------------------------------------------------------------

set -e  # Exit on error
set -o pipefail

echo "[START] Beginning full environment setup for WSL2..."

# --- Step 1: Install System Dependencies ---
echo "[INFO] Installing system dependencies via apt..."
sudo apt update
sudo apt install -y git help2man perl python3 python3-pip python3-venv make \
    autoconf g++ flex bison ccache libgoogle-perftools-dev numactl \
    perl-doc libfl-dev zlib1g-dev graphviz libgraphviz-dev pkg-config

# --- Step 2: Build/Update Verilator from Source ---
echo "[INFO] Preparing Verilator source..."
if [ -d "verilator" ]; then
    echo "[INFO] Verilator directory exists. Updating to latest master..."
    cd verilator
    git reset --hard
    git checkout master
    git pull
else
    echo "[INFO] Cloning fresh Verilator repository..."
    git clone https://github.com/verilator/verilator
    cd verilator
fi

echo "[INFO] Configuring and Building Verilator..."
# Ensure VERILATOR_ROOT is not set during build
unset VERILATOR_ROOT
autoconf
./configure
make -j$(nproc)
sudo make install

echo "[INFO] Refreshing executable paths..."
hash -r
cd ..

# --- Step 3: Setup Python Virtual Environment ---
echo "[INFO] Creating Python virtual environment..."
# Clean old venv if it exists
rm -rf rtl2uvm_venv
python3 -m venv rtl2uvm_venv
source rtl2uvm_venv/bin/activate

echo "[INFO] Installing Python dependencies..."
pip install --upgrade pip
# Note: pygraphviz requires graphviz headers installed in Step 1
pip install pyslang argparse tabulate google.generativeai pygraphviz

# --- Step 4: Clone/Update RTL2UVM Repository ---
echo "[INFO] Preparing RTL2UVM repository..."
if [ -d "RTL2UVM" ]; then
    echo "[INFO] RTL2UVM exists. Resetting to latest..."
    cd RTL2UVM
    git reset --hard
    git pull
    cd ..
else
    git clone https://github.com/rpjayaraman/RTL2UVM.git
fi

cd RTL2UVM

# --- Step 5: Set Environment Variables ---
# Pointing to the Verilator Compatible UVM library
export UVM_HOME=$(pwd)/uvm_verilator
export UVM_ROOT=$UVM_HOME

# Make variables persistent for future sessions
if ! grep -q "UVM_HOME" ~/.bashrc; then
    echo "export UVM_HOME=$UVM_HOME" >> ~/.bashrc
fi

# --- Step 6: Generate UVM Testbench via RTL2UVM ---
echo "[INFO] Running RTL2UVM generation logic..."
if [ -f "sample_dut.sv" ]; then
    python rtl2uvm.py -t sample_dut.sv -m verilator
else
    echo "[ERROR] sample_dut.sv not found in the repository."
    exit 1
fi

# --- Step 7: Run Verilator Simulation ---
echo "[INFO] Navigating to generated project and running simulation..."
if [ -d "sample_dut_verilator" ]; then
    cd sample_dut_verilator
    
    start_time=$(date +%s)
    
    # Run the simulation (Assuming the generated Makefile is 'make all')
    make all
    
    end_time=$(date +%s)
    runtime=$((end_time - start_time))
    
    echo "--------------------------------------------------------"
    echo "[SUCCESS] Verilator-UVM run completed in ${runtime} seconds."
    echo "[SUCCESS] Verilator version: $(verilator --version)"
    echo "--------------------------------------------------------"
else
    echo "[ERROR] Generated project directory 'sample_dut_verilator' not found."
    exit 1
fi

echo "[FINISH] One-shot setup and execution complete."
echo "------------- Enjoy the Verilator! Happy Verifying------------------"
