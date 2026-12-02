#!/usr/bin/env bash
# 打包成可直接安装的 KernelSU / Magisk 模块 zip
# 用法：bash build.sh   ->  产出 out/miui_prop_spoof_v<version>.zip
set -euo pipefail

cd "$(dirname "$0")"

VER=$(grep -m1 '^version=' module.prop | cut -d= -f2)
OUT="out/miui_prop_spoof_${VER}.zip"
mkdir -p out
rm -f "$OUT"

python3 - "$OUT" <<'PY'
import os, sys, zipfile

out = sys.argv[1]
files = ["module.prop", "README.md", "system.prop", "post-fs-data.sh", "service.sh",
         "uninstall.sh"]

with zipfile.ZipFile(out, "w", zipfile.ZIP_DEFLATED) as z:
    for name in files:
        with open(name, "rb") as f:
            data = f.read().replace(b"\r\n", b"\n")  # 强制 LF
        info = zipfile.ZipInfo(name)
        # shell 脚本要可执行
        info.external_attr = (0o755 if name.endswith(".sh") else 0o644) << 16
        info.compress_type = zipfile.ZIP_DEFLATED
        z.writestr(info, data)

print(f"packed {out}")
PY

ls -l "$OUT"
