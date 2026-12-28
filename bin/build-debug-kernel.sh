#!/usr/bin/env bash
#
# Enable KCSAN + lockdep/debug-atomic-sleep + IP multicast configs, then
# build the kernel via vng. Run from the kernel source root.
#
# Usage:
#   ./build-debug-kernel.sh            # configure + build
#   ./build-debug-kernel.sh config     # configure only
#   ./build-debug-kernel.sh build      # build only (skip config edits)

set -eu

mode="${1:-all}"

if [ ! -f .config ]; then
    echo "no .config found; running 'make defconfig'"
    make defconfig
fi

configure() {
    ./scripts/config \
        `# KASAN is mutually exclusive with KCSAN (Kconfig: !KASAN)` \
        -d KASAN \
        -d KASAN_GENERIC \
        -d KASAN_SW_TAGS \
        -d KASAN_HW_TAGS \
        -d KASAN_INLINE \
        -d KASAN_OUTLINE \
        -d KASAN_STACK \
        `# --- KCSAN ---` \
        `# Do NOT enable KCSAN at boot: boot is full of known benign races` \
        `# (virtio_console, printk, scheduler) that flood the console and` \
        `# make the VM look hung. The reproducer toggles KCSAN on/off itself.` \
        -e KCSAN \
        -d KCSAN_EARLY_ENABLE \
        -e KCSAN_VERBOSE \
        -e KCSAN_REPORT_RACE_UNKNOWN_ORIGIN \
        -e KCSAN_INTERRUPT_WATCHER \
        --set-val KCSAN_UDELAY_TASK 80 \
        --set-val KCSAN_UDELAY_INTERRUPT 20 \
        --set-val KCSAN_SKIP_WATCH 4000 \
        --set-val KCSAN_REPORT_ONCE_IN_MS 3000 \
        `# --- lockdep / sleep-in-atomic ---` \
        -e LOCKDEP \
        -e PROVE_LOCKING \
        -e DEBUG_ATOMIC_SLEEP \
        `# --- multicast + helpers ---` \
        -e IP_MULTICAST \
        -e IPV6_ROUTER_PREF \
        -e IPV6_ROUTE_INFO \
        -e DUMMY \
        -e VETH \
        `# --- devmem TCP / netkit / netdevsim selftests ---` \
        -e NETKIT \
        -e NETDEVSIM \
        -e UDMABUF \
        -e NET_CLS_FLOWER \
        -e NET_ACT_SKBEDIT \
        `# --- fallback tunnel devices in every netns, as in the netdev CI config ---` \
        -e NET_IPIP \
        -e NET_IPGRE_DEMUX \
        -e NET_IPGRE \
        -e NET_IPGRE_BROADCAST \
        -e IPV6_SIT \
        -e VXLAN \
        `# --- RDMA core + soft-RoCE (rxe built in: vng has no module tree) ---` \
        -e INFINIBAND \
        -e INFINIBAND_USER_ACCESS \
        -e INFINIBAND_ADDR_TRANS \
        -e RDMA_RXE \
        `# --- general debug ---` \
        -e DEBUG_KERNEL \
        -e DEBUG_INFO \
        -e DEBUG_INFO_DWARF5 \
        `# --- virtme-ng requirements ---` \
        -e FUSE_FS \
        -e VIRTIO_FS \
        -e OVERLAY_FS \
        -e VIRTIO_MMIO

    make olddefconfig

    if ! grep -q '^CONFIG_KCSAN=y' .config; then
        echo "ERROR: CONFIG_KCSAN was dropped by olddefconfig." >&2
        echo "Check dependencies (HAVE_ARCH_KCSAN, HAVE_KCSAN_COMPILER, DEBUG_KERNEL, !KASAN)." >&2
        exit 1
    fi
}

build() {
    # ccache via its masquerade dir: vng splits make args on spaces, so
    # CC="ccache clang" can't be passed through. vng >= 1.40 has no -j
    # option and always runs make with -j <host cpu count>.
    PATH="/usr/lib/ccache:$PATH" vng --build --verbose -- LLVM=1
}

case "$mode" in
    config) configure ;;
    build)  build ;;
    all)    configure; build ;;
    *)      echo "unknown mode: $mode (use: config | build | all)"; exit 2 ;;
esac
