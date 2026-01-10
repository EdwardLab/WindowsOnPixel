#!/system/bin/sh

QEMU_BIN="/root/vm/qemu-system-aarch64"

QEMU_ARGS="
-display vnc=:0
-device qemu-xhci,id=usb-bus
-device usb-tablet,bus=usb-bus.0
-device usb-kbd,bus=usb-bus.0
-L /usr/share/qemu
-smp 8
-M virt
-cpu host
-m 8192
-drive if=pflash,format=raw,unit=0,file=/usr/share/AAVMF/AAVMF_CODE.fd,readonly=on
-drive if=pflash,format=raw,unit=1,file=/root/vm/win11/AAVMF_VARS.fd
-accel kvm
-device virtio-blk-pci,drive=drive0,serial=drive0,bootindex=1
-drive if=none,media=disk,id=drive0,file=/data/local/vm/win11/win11.raw,format=raw,cache=writeback
-device ramfb
-net user,hostfwd=tcp::3389-:3389,hostfwd=udp::3389-:3389,hostfwd=udp::19132-:19132
-net nic,model=virtio
-rtc base=localtime,clock=host
"

echo "[*] Starting QEMU with taskset f (safe boot mode)..."
taskset f $QEMU_BIN $QEMU_ARGS &

QEMU_PID=$!

echo "[*] QEMU PID: $QEMU_PID"
echo "[*] Waiting 18 seconds before unlocking all CPUs..."
sleep 18

echo "[*] Unlocking CPU affinity (ff)..."
taskset -p ff $QEMU_PID

for t in /proc/$QEMU_PID/task/*; do
    tid=$(basename "$t")
    taskset -p ff "$tid" >/dev/null 2>&1
done

echo "[*] CPU affinity unlocked. Full performance enabled."
