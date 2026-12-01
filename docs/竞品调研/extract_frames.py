# -*- coding: utf-8 -*-
"""从已下载的竞品视频里抽关键帧，供 moodboard 使用。"""

import os
import subprocess

import imageio_ffmpeg

ROOT = os.path.dirname(os.path.abspath(__file__))
VIDEO_DIR = os.path.join(
    os.environ.get("TEMP", r"C:\Users\honglin.huang\AppData\Local\Temp"),
    "opencode", "autochess", "video",
)
OUT_DIR = os.path.join(ROOT, "frames")

# 文件 -> (时间点秒, 输出宽)
JOBS = {
    "HNA_11s_teaser_vertical.mp4": ([3, 8], 540),
    "HNA_breizai_24s_vertical.mp4": ([8, 17], 540),
    "HNA_jiaaoju_26s_vertical.mp4": ([9, 19], 540),
    "HNA_yanrendong_27s_vertical.mp4": ([9, 20], 540),
    "HNA_qichacha_22s_vertical.mp4": ([7, 16], 540),
    "HNA_xinyilong_49s_vertical.mp4": ([16, 36], 540),
    "HNA_meilili_40s_vertical.mp4": ([13, 30], 540),
    "HNA_jieyuan_PV_horizontal.mp4": ([25, 75], 960),
    "HNA_xingfu_PV_horizontal.mp4": ([20, 62], 960),
    "HNA_baimei_ad_horizontal.mp4": ([10, 26], 960),
    "HNA_yaoqianshu_ad_horizontal.mp4": ([9, 24], 960),
    "YYQ_dingdang_horizontal.mp4": ([15, 42], 960),
    "YYQ_kaice_horizontal.mp4": ([20, 58], 960),
}


def main() -> None:
    os.makedirs(OUT_DIR, exist_ok=True)
    ffmpeg = imageio_ffmpeg.get_ffmpeg_exe()
    for name, (times, width) in JOBS.items():
        src = os.path.join(VIDEO_DIR, name)
        if not os.path.exists(src):
            print("skip missing", name)
            continue
        stem = os.path.splitext(name)[0]
        for idx, t in enumerate(times, 1):
            dst = os.path.join(OUT_DIR, f"{stem}_{idx}.jpg")
            cmd = [
                ffmpeg, "-y", "-loglevel", "error",
                "-ss", str(t), "-i", src,
                "-frames:v", "1",
                "-vf", f"scale={width}:-2",
                "-q:v", "2",
                dst,
            ]
            subprocess.run(cmd, check=True)
            print("ok", os.path.basename(dst))


if __name__ == "__main__":
    main()
