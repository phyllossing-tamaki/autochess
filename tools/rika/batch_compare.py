# -*- coding: utf-8 -*-
"""批量生成 128 角色：fill（占满）vs small（小体型），用于对比。

可断点续跑：manifest.json 记录每个 prefix 的 gen_id / 是否已下载。
Rika 同时最多 5 个 job，队列自动控制并发。
"""
import json
import sys
import time
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import rika_client as R

OUT = Path("docs/_local/rika128_batch")
MANIFEST = OUT / "manifest.json"
MAX_RUNNING = 5

CHARS = {
	"warrior": "战士，银甲蓝披风，手持长剑与圆盾",
	"ranger": "游侠，绿色兜帽斗篷，手持长弓",
	"rogue": "盗贼，黑色皮甲，双短匕，兜帽",
	"skeleton": "骷髅士兵，锈铜色长枪，破旧盾牌",
}

FILL = "全身侧视，角色占满整个画布，头顶接近画布顶边，脚接近画布底边，{d}，平涂色块，强轮廓，纯色背景"
SMALL = "小体型，角色占画面40%左右，全身侧视，{d}，平涂色块，强轮廓，纯色背景"
COLOR = ["#2B3A67", "#F7D51D"]

# 第一轮已经提交但未下载的 job，避免重复扣费
SEED = {
	"warrior_fill": "d9703144-7ab3-4aab-a0fe-fa41763f0c3a",
	"warrior_small": "3210357c-b5b6-4de4-9fa3-140985ea9d82",
	"ranger_fill": "68e40b81-930f-44fe-b2c4-42b6bb01ffc3",
	"ranger_small": "efebcf85-150c-4f47-b83c-ccd3858ffc0d",
	"rogue_fill": "66a0e8f4-1aad-4e4d-855b-df9e4e6b4f78",
}


def prompt_for(prefix: str) -> str:
	key, mode = prefix.rsplit("_", 1)
	tpl = FILL if mode == "fill" else SMALL
	return tpl.format(d=CHARS[key])


def load() -> dict:
	if MANIFEST.exists():
		return json.loads(MANIFEST.read_text(encoding="utf-8"))
	return {}


def save(m: dict) -> None:
	MANIFEST.write_text(json.dumps(m, ensure_ascii=False, indent=2), encoding="utf-8")


def post(prompt: str) -> str:
	params = {"prompt": prompt, "pixel_size": "128", "style": "Retro", "domain_color": COLOR}
	res = R.api("POST", "/generate-character", {"params": params})
	gid = res.get("gen_id")
	if not gid:
		raise RuntimeError(f"未返回 gen_id：{res}")
	return gid


def main() -> None:
	OUT.mkdir(parents=True, exist_ok=True)
	m = load()
	queue = [f"{k}_{mode}" for k in CHARS for mode in ("fill", "small")]
	for prefix, gid in SEED.items():
		m.setdefault(prefix, {})
		m[prefix].setdefault("gid", gid)
		m[prefix].setdefault("done", False)

	running: dict[str, str] = {}
	while True:
		pending = [p for p in queue if not (m.get(p, {}).get("done") or m.get(p, {}).get("failed"))]
		if not pending and not running:
			break
		for prefix in list(pending):
			if len(running) >= MAX_RUNNING:
				break
			if m.get(prefix, {}).get("gid"):
				running[prefix] = m[prefix]["gid"]
				continue
			try:
				gid = post(prompt_for(prefix))
			except SystemExit as e:  # HTTP 429
				print("submit blocked:", e, flush=True)
				break
			print("submitted", prefix, gid, flush=True)
			m.setdefault(prefix, {})
			m[prefix]["gid"] = gid
			save(m)
			running[prefix] = gid
			time.sleep(1.5)

		time.sleep(5)
		for prefix, gid in list(running.items()):
			job = R.api("GET", f"/jobs/{gid}")
			status = str(job.get("status", ""))
			if status == "succeeded":
				R.download(job, str(OUT), prefix)
				m[prefix]["done"] = True
				save(m)
				running.pop(prefix)
				print("done", prefix, flush=True)
			elif status == "failed":
				print("FAILED", prefix, job.get("error"), flush=True)
				m[prefix]["failed"] = True
				save(m)
				running.pop(prefix)

	print("ALL DONE", flush=True)


if __name__ == "__main__":
	main()
