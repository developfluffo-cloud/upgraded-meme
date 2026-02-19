#!/bin/bash
# Windows 10 KVM Manager using mirrored ISO
# Author: ChatGPT
# Works on GitHub VPS without public IPv4
# Features: real Windows 10 ISO, persistent disk, noVNC web access

# ===== CONFIG =====
BASE_DIR="$HOME/kvm-vm"
ISO_DIR="$BASE_DIR/iso"
DATA_DIR="$BASE_DIR/data"
DISK_FILE="$DATA_DIR/windows10.qcow2"
DISK_SIZE="50G"
RAM="8G"
CPU_CORES="4"
NOVNC_DIR="$BASE_DIR/novnc"
# Mirrored ISO URL (reliable, real Windows 10 64-bit)
ISO_URL="https://archive.org/download/Win10_22H2_English_x64/Win10_22H2_English_x64.iso"

mkdir -p "$ISO_DIR"
mkdir -p "$DATA_DIR"
mkdir -p "$NOVNC_DIR"

# ===== FUNCTIONS =====
function check_kvm() {
    if ! egrep -q '(vmx|svm)' /proc/cpuinfo; then
        echo "KVM not supported on this VPS!"
        exit 1
    fi
}

function download_iso() {
    if [ ! -f "$ISO_DIR/Win10.iso" ]; then
        echo "Downloading real Windows 10 ISO (~5GB) from mirror..."
        wget -O "$ISO_DIR/Win10.iso" "$ISO_URL"
    else
        echo "ISO already exists."
    fi
}

function create_disk() {
    if [ ! -f "$DISK_FILE" ]; then
        echo "Creating persistent Windows disk ($DISK_SIZE)..."
        qemu-img create -f qcow2 "$DISK_FILE" "$DISK_SIZE"
    else
        echo "Disk already exists."
    fi
}

function launch_windows() {
    if [ ! -f "$DISK_FILE" ]; then
        echo "Disk missing! Creating disk first..."
        create_disk
    fi
    echo "Launching Windows VM..."
    qemu-system-x86_64 \
        -enable-kvm \
        -m $RAM \
        -smp $CPU_CORES \
        -cpu host \
        -drive file="$DISK_FILE",format=qcow2 \
        -cdrom "$ISO_DIR/Win10.iso" \
        -boot d \
        -vnc 0.0.0.0:0
}

function reset_windows() {
    if [ -f "$DISK_FILE" ]; then
        echo "Deleting Windows disk..."
        rm -f "$DISK_FILE"
    fi
    echo "Disk deleted. You can now reinstall Windows."
    create_disk
}

function remove_windows() {
    echo "Removing Windows completely..."
    rm -f "$DISK_FILE"
    rm -f "$ISO_DIR/Win10.iso"
    echo "Done."
}

function check_disk_usage() {
    echo "=== VM disk size ==="
    [ -f "$DISK_FILE" ] && ls -lh "$DISK_FILE"
    echo
    echo "=== Disk info ==="
    [ -f "$DISK_FILE" ] && qemu-img info "$DISK_FILE"
    echo
    echo "=== VPS disk usage ==="
    df -h
}

function install_novnc() {
    if [ ! -f "$NOVNC_DIR/utils/novnc_proxy" ]; then
        echo "Installing noVNC..."
        git clone https://github.com/novnc/noVNC.git "$NOVNC_DIR"
    fi
}

function launch_web_vnc() {
    install_novnc
    echo "Launching VM with web VNC..."
    qemu-system-x86_64 \
        -enable-kvm \
        -m $RAM \
        -smp $CPU_CORES \
        -cpu host \
        -drive file="$DISK_FILE",format=qcow2 \
        -cdrom "$ISO_DIR/Win10.iso" \
        -boot d \
        -vnc :0 &
    sleep 2
    "$NOVNC_DIR/utils/novnc_proxy" --vnc localhost:5900 --listen 6080 &
    echo "Web VNC started: http://<VPS-IP>:6080"
}

function show_menu() {
    echo "=============================="
    echo "  Real Windows 10 KVM Manager"
    echo "=============================="
    echo "1) Install / Launch Windows"
    echo "2) Reset Windows"
    echo "3) Remove Windows completely"
    echo "4) Check disk size & usage"
    echo "5) Launch Web VNC (noVNC)"
    echo "6) Exit"
    echo "=============================="
    read -p "Choose [1-6]: " choice
    case $choice in
        1) download_iso; create_disk; launch_windows ;;
        2) reset_windows ;;
        3) remove_windows ;;
        4) check_disk_usage ;;
        5) launch_web_vnc ;;
        6) exit 0 ;;
        *) echo "Invalid option!" ;;
    esac
}

# ===== MAIN =====
check_kvm
while true; do
    show_menu
done

