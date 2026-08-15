#!/bin/sh

ROOTFS_DIR=$(pwd)
export PATH="$PATH:$HOME/.local/usr/bin"

max_retries=50
timeout=10
ARCH=$(uname -m)

if [ "$ARCH" = "x86_64" ]; then
    ARCH_ALT="amd64"
elif [ "$ARCH" = "aarch64" ]; then
    ARCH_ALT="arm64"
else
    echo "Unsupported CPU architecture: $ARCH"
    exit 1
fi

PROOT="$ROOTFS_DIR/usr/local/bin/proot"
ROOTFS_URL="http://cdimage.ubuntu.com/ubuntu-base/releases//26.10/release/snapshot-1/ubuntu-base-26.10-snapshot1-base-${ARCH_ALT}.tar.gz"

# --------------------------------------------------
# Kiểm tra rootfs hiện tại
# --------------------------------------------------

if [ -f "$ROOTFS_DIR/.installed" ] && \
   [ -x "$ROOTFS_DIR/bin/sh" ] && \
   [ -d "$ROOTFS_DIR/root" ] && \
   [ -x "$PROOT" ]; then

    echo "Rootfs đã được cài đặt và kiểm tra OK."
else

    echo "Rootfs chưa hoàn chỉnh hoặc bị lỗi."
    echo "Đang cài đặt Ubuntu Base..."

    rm -f "$ROOTFS_DIR/.installed"

    # Tạo thư mục chứa PRoot
    mkdir -p "$ROOTFS_DIR/usr/local/bin"

    # --------------------------------------------------
    # Tải Ubuntu Base
    # --------------------------------------------------

    echo "Đang tải Ubuntu Base $ARCH_ALT..."

    rm -f /tmp/rootfs.tar.gz

    wget \
        --tries="$max_retries" \
        --timeout="$timeout" \
        --no-hsts \
        -O /tmp/rootfs.tar.gz \
        "$ROOTFS_URL" || {
            echo "LỖI: Không tải được Ubuntu Base."
            exit 1
        }

    # --------------------------------------------------
    # Giải nén Ubuntu
    # --------------------------------------------------

    echo "Đang giải nén Ubuntu..."

    tar -xzf /tmp/rootfs.tar.gz -C "$ROOTFS_DIR" || {
        echo "LỖI: Giải nén Ubuntu thất bại."
        rm -f /tmp/rootfs.tar.gz
        exit 1
    }

    # --------------------------------------------------
    # Tải PRoot nếu chưa có
    # --------------------------------------------------

    if [ "$ARCH" = "x86_64" ]; then
        PROOT_URL="https://raw.githubusercontent.com/foxytouxxx/freeroot/main/proot-x86_64"
    else
        PROOT_URL="https://raw.githubusercontent.com/foxytouxxx/freeroot/main/proot-aarch64"
    fi

    if [ ! -x "$PROOT" ]; then
        echo "Đang tải PRoot..."

        wget \
            --tries="$max_retries" \
            --timeout="$timeout" \
            --no-hsts \
            -O "$PROOT" \
            "$PROOT_URL" || {
                echo "LỖI: Không tải được PRoot."
                exit 1
            }

        chmod 755 "$PROOT"
    fi

    # --------------------------------------------------
    # Kiểm tra rootfs
    # --------------------------------------------------

    echo "Đang kiểm tra Ubuntu rootfs..."

    if [ ! -x "$ROOTFS_DIR/bin/sh" ]; then
        echo "LỖI: Ubuntu rootfs không có /bin/sh."
        echo "Rootfs có thể đã tải hoặc giải nén không đầy đủ."
        exit 1
    fi

    # /root phải tồn tại vì PRoot sẽ dùng -w /root
    mkdir -p "$ROOTFS_DIR/root"

    # DNS
    if [ -d "$ROOTFS_DIR/etc" ]; then
        printf '%s\n' \
            'nameserver 1.1.1.1' \
            'nameserver 1.0.0.1' \
            > "$ROOTFS_DIR/etc/resolv.conf"
    fi

    # Xóa file tạm
    rm -f /tmp/rootfs.tar.gz

    # Chỉ đánh dấu installed SAU KHI mọi thứ OK
    touch "$ROOTFS_DIR/.installed"

    echo "Ubuntu rootfs đã cài đặt thành công."
fi

# --------------------------------------------------
# Kiểm tra lần cuối trước khi chạy
# --------------------------------------------------

if [ ! -x "$ROOTFS_DIR/bin/sh" ]; then
    echo "LỖI: Không tìm thấy $ROOTFS_DIR/bin/sh"
    exit 1
fi

if [ ! -x "$PROOT" ]; then
    echo "LỖI: Không tìm thấy PRoot."
    exit 1
fi

mkdir -p "$ROOTFS_DIR/root"

echo
echo "=========================================="
echo " Ubuntu PRoot"
echo " Architecture: $ARCH"
echo " Rootfs:       $ROOTFS_DIR"
echo "=========================================="
echo

# --------------------------------------------------
# Khởi động PRoot
# --------------------------------------------------

exec "$PROOT" \
    --rootfs="$ROOTFS_DIR" \
    -0 \
    -w "/root" \
    -b /dev \
    -b /sys \
    -b /proc \
    -b /etc/resolv.conf \
    --kill-on-exit
