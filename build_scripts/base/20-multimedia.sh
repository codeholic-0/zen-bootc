#!/usr/bin/bash
set -Eeuo pipefail

source /ctx/build_scripts/lib/common.sh
require_root
log_group "$(basename "$0")"

# Skip the weakdeps & Packagekit stuff
dnf install -y @multimedia --setopt="install_weak_deps=False" --exclude=PackageKit-gstreamer-plugin

# Swap the media-driver for full support
if rpm -q libva-intel-media-driver >/dev/null 2>&1; then
    dnf -y swap libva-intel-media-driver intel-media-driver --allowerasing
else
    dnf -y install intel-media-driver --allowerasing
fi

if rpm -q ffmpeg-free >/dev/null 2>&1; then
    dnf -y swap ffmpeg-free ffmpeg --allowerasing
else
    dnf -y install ffmpeg --allowerasing
fi

# Swap stub/restricted codecs for full versions
if rpm -q fdk-aac-free >/dev/null 2>&1; then
    dnf -y swap fdk-aac-free fdk-aac --allowerasing
else
    dnf -y install fdk-aac --allowerasing
fi

if rpm -q noopenh264 >/dev/null 2>&1; then
    dnf -y swap noopenh264 openh264 --allowerasing
else
    dnf -y install openh264 --allowerasing
fi

dnf -y install vlc yt-dlp gwenview guvcview

log_group_end
