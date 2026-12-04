"""
Generate real Mandarin Neural TTS MP3 files into backend/static/audio/ using edge-tts.
Run: python scripts/generate_audio.py
"""
import asyncio
from pathlib import Path
import sys

import edge_tts

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))
from app.hsk1_data import HSK1_UNITS, PINYIN_TONE_SAMPLES, audio_filename  # noqa: E402

VOICE = "zh-CN-XiaoxiaoNeural"
OUT_DIR = Path(__file__).resolve().parent.parent / "static" / "audio"

# Core Pinyin syllables for interactive Pinyin Chart
PINYIN_SYLLABLES = [
    ("py_ba", "八"), ("py_pa", "趴"), ("py_ma", "妈"), ("py_fa", "发"),
    ("py_da", "搭"), ("py_ta", "他"), ("py_na", "那"), ("py_la", "拉"),
    ("py_ga", "嘎"), ("py_ka", "咖"), ("py_ha", "哈"),
    ("py_ji", "鸡"), ("py_qi", "七"), ("py_xi", "西"),
    ("py_zhi", "知"), ("py_chi", "吃"), ("py_shi", "师"), ("py_ri", "日"),
    ("py_zi", "资"), ("py_ci", "词"), ("py_si", "思"),
    ("py_bo", "波"), ("py_po", "坡"), ("py_mo", "摸"), ("py_fo", "佛"),
    ("py_de", "的"), ("py_te", "特"), ("py_ne", "呢"), ("py_le", "了"),
    ("py_ge", "哥"), ("py_ke", "科"), ("py_he", "喝"),
    ("py_bu", "不"), ("py_pu", "扑"), ("py_mu", "木"), ("py_fu", "夫"),
    ("py_du", "都"), ("py_tu", "图"), ("py_nu", "努"), ("py_lu", "路"),
    ("py_gu", "姑"), ("py_ku", "哭"), ("py_hu", "呼"),
    ("py_ju", "居"), ("py_qu", "区"), ("py_xu", "虚"),
]


async def synth_one(sem: asyncio.Semaphore, text: str, dest: Path) -> bool:
    if dest.exists() and dest.stat().st_size > 500:
        return False
    async with sem:
        comm = edge_tts.Communicate(text, VOICE)
        await comm.save(str(dest))
        return True


async def main():
    OUT_DIR.mkdir(parents=True, exist_ok=True)
    tasks = []
    sem = asyncio.Semaphore(10)

    # 1. All 150 HSK1 words
    seen = set()
    for unit in HSK1_UNITS:
        for zh, _py, _vi, _ex_zh, _ex_vi in unit["words"]:
            fname = audio_filename(zh)
            if fname in seen:
                continue
            seen.add(fname)
            tasks.append(synth_one(sem, zh, OUT_DIR / fname))

    # 2. 4 Tones demos
    for tid, zh, *_ in PINYIN_TONE_SAMPLES:
        tasks.append(synth_one(sem, zh, OUT_DIR / f"{tid}.mp3"))

    # 3. Pinyin chart syllables
    for pid, zh in PINYIN_SYLLABLES:
        tasks.append(synth_one(sem, zh, OUT_DIR / f"{pid}.mp3"))

    results = await asyncio.gather(*tasks, return_exceptions=True)
    ok = sum(1 for r in results if r is True)
    skipped = sum(1 for r in results if r is False)
    errs = [r for r in results if isinstance(r, Exception)]
    print(f"Audio generation complete: generated={ok}, cached={skipped}, errors={len(errs)}")
    if errs:
        print("First error:", errs[0])


if __name__ == "__main__":
    asyncio.run(main())
