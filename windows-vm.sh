#!/bin/bash
# Windows KVM Manager for GitHub VPS (no public IPv4)
# Author: You
# Requirements: Linux VPS with KVM support

BASE_DIR="$HOME/kvm-vm"
ISO_DIR="$BASE_DIR/iso"
DATA_DIR="$BASE_DIR/data"
ISO_FILE="$ISO_DIR/Win10.iso"
DISK_FILE="$DATA_DIR/windows10.qcow2"
DISK_SIZE="50G"
RAM="8G"
CPU_CORES="4"
NOVNC_DIR="$BASE_DIR/novnc"

mkdir -p "$ISO_DIR"
mkdir -p "$DATA_DIR"
mkdir -p "$NOVNC_DIR"

WINDOWS_ISO_URL="https://software-download.microsoft.com/db/Win10_23H2_English_x64.iso"

function check_kvm() {
    if ! egrep -c '(vmx|svm)' /proc/cpuinfo >/dev/null 2>&1; then
        echo "KVM not supported on this VPS!"
        exit 1
    fi
}

function download_iso() {
    if [ ! -f "$ISO_FILE" ]; then
        echo "Downloading Windows 10 ISO (~5GB)..."
        wget -O "$ISO_FILE" "$WINDOWS_ISO_URL"
    else
        echo "Windows ISO already exists."
    fi
}

function create_disk() {
    if [ ! -f "$DISK_FILE" ]; then
        echo "Creating persistent Windows disk ($DISK_SIZE)..."
        qemu-img create -f qcow2 "$DISK_FILE" "$DISK_SIZE"
    else
        echo "Windows disk already exists."
    fi
}

function launch_windows() {
    if [ ! -f "$DISK_FILE" ]; then
        echo "Disk not found! Creating disk first..."
        create_disk
    fi
    echo "Launching Windows VM..."
    qemu-system-x86_64 \
        -enable-kvm \
        -m $RAM \
        -smp $CPU_CORES \
        -cpu host \
        -drive file="$DISK_FILE",format=qcow2 \
        -cdrom "$ISO_FILE" \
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
    rm -f "$ISO_FILE"
    echo "Done."
}

function check_disk_usage() {
    echo "Disk file size:"
    ls -lh "$DISK_FILE"
    echo
    echo "Disk info:"
    qemu-img info "$DISK_FILE"
    echo
    echo "VPS disk usage:"
    df -h
}

function install_novnc() {
    if [ ! -f "$NOVNC_DIR/vnc.html" ]; then
        echo "Installing noVNC..."
        git clone https://github.com/novnc/noVNC.git "$NOVNC_DIR"
    fi
}

function launch_web_vnc() {
    install_novnc
    echo "Launching noVNC server on port 6080..."
    # Start QEMU VM with VNC for web
    qemu-system-x86_64 \
        -enable-kvm \
        -m $RAM \
        -smp $CPU_CORES \
        -cpu host \
        -drive file="$DISK_FILE",format=qcow2 \
        -cdrom "$ISO_FILE" \
        -boot d \
        -vnc :0 &
    sleep 2
    "$NOVNC_DIR/utils/novnc_proxy" --vnc localhost:5900 --listen 6080 &
    echo "Access web VNC at: http://<VPS-IP>:6080"
}

function show_menu() {
    echo "============================="
    echo "  Windows KVM VM Manager"
    echo "============================="
    echo "1) Install / Launch Windows"
    echo "2) Reset Windows"
    echo "3) Remove Windows completely"
    echo "4) Check disk size & usage"
    echo "5) Launch Web VNC (noVNC)"
    echo "6) Exit"
    echo "============================="
    read -p "Choose an option [1-6]: " choice
    case $choice in
        1) download_iso; create_disk; launch_windows ;;
        2) reset_windows ;;
        3) remove_windows ;;
        4) check_disk_usage ;;
        5) launch_web_vnc ;;
        6) exit 0 ;;
        *) echo "Invalid option!";;
    esac
}

# Main loop
check_kvm
while true; do
    show_menu
done
