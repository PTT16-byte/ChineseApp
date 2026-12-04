"""
Bulk ETL Importer:
1. Loads ALL ~9,574 Hanzi characters from data_raw/mmah_dictionary.txt + data_raw/mmah_graphics.txt
   into PostgreSQL `hanzi_chars` (including exact SVG strokes, radical, decomposition, pinyin).
2. Loads ALL HSK 2-6 vocabulary (~4,850 words) from data_raw/hsk_complete.json into `vocab_items`
   and builds Courses `course_hsk2_vi` .. `course_hsk6_vi` (Sections -> Units -> Lessons -> Questions)
   with on-demand Mandarin Neural TTS URLs (`/v1/audio/tts?text=...`).

Usage (against live Docker PostgreSQL on localhost:15432):
  $env:DATABASE_URL="postgresql+psycopg2://chapp:chapp_secret_change_me@127.0.0.1:15432/chinese_app"
  python scripts/import_full_datasets.py
"""
import json
import os
from pathlib import Path
import sys
from urllib.parse import quote

from sqlalchemy import text

sys.path.insert(0, str(Path(__file__).resolve().parent.parent))

from app.database import Base, SessionLocal, engine  # noqa: E402
from app.hsk1_data import HSK1_HANZI  # noqa: E402
from app.models import Course, HanziChar, Lesson, Question, Section, Unit, VocabItem  # noqa: E402

DATA_RAW = Path(__file__).resolve().parent.parent / "data_raw"


def migrate_existing_columns():
    """Ensure new columns exist on already-created PostgreSQL tables."""
    Base.metadata.create_all(bind=engine)
    if not str(engine.url).startswith("postgresql"):
        return
    stmts = [
        "ALTER TABLE hanzi_chars ADD COLUMN IF NOT EXISTS meaning_en TEXT DEFAULT ''",
        "ALTER TABLE hanzi_chars ADD COLUMN IF NOT EXISTS svg_strokes JSON DEFAULT '[]'::json",
        "ALTER TABLE hanzi_chars ALTER COLUMN char TYPE VARCHAR(8)",
        "ALTER TABLE hanzi_chars ALTER COLUMN pinyin TYPE VARCHAR(64)",
        "ALTER TABLE hanzi_chars ALTER COLUMN radical TYPE VARCHAR(16)",
        "ALTER TABLE hanzi_chars ALTER COLUMN decomposition TYPE VARCHAR(128)",
        "ALTER TABLE hanzi_chars ALTER COLUMN meaning_vi TYPE TEXT",
        "ALTER TABLE vocab_items ALTER COLUMN pinyin TYPE VARCHAR(256)",
        "ALTER TABLE vocab_items ALTER COLUMN meaning_vi TYPE TEXT",
        "ALTER TABLE vocab_items ALTER COLUMN meaning_en TYPE TEXT",
    ]
    with engine.begin() as conn:
        for s in stmts:
            conn.execute(text(s))


def import_makemeahanzi(db, hsk_char_level: dict[str, int]):
    dict_path = DATA_RAW / "mmah_dictionary.txt"
    gfx_path = DATA_RAW / "mmah_graphics.txt"

    print("Loading Make Me a Hanzi graphics (SVG strokes)...")
    strokes_map: dict[str, list[str]] = {}
    with gfx_path.open("r", encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            obj = json.loads(line)
            strokes_map[obj["character"]] = obj.get("strokes", [])

    curated_vi = {h[0]: (h[1], h[2], h[6]) for h in HSK1_HANZI}

    print("Importing Make Me a Hanzi dictionary into PostgreSQL...")
    existing_chars = {r[0] for r in db.execute(text("SELECT char FROM hanzi_chars")).all()}
    to_insert = []
    updated = 0

    with dict_path.open("r", encoding="utf-8") as f:
        for line in f:
            line = line.strip()
            if not line:
                continue
            obj = json.loads(line)
            ch = obj.get("character", "").strip()
            if not ch or len(ch) > 4:
                continue

            py_list = obj.get("pinyin") or []
            py = ", ".join(py_list[:2])[:64] if py_list else ""
            defn = (obj.get("definition") or "").strip()
            rad = (obj.get("radical") or "")[:16]
            decomp = (obj.get("decomposition") or "")[:128]
            svg_strokes = strokes_map.get(ch, [])
            stroke_cnt = len(svg_strokes) if svg_strokes else 1
            hsk_lv = hsk_char_level.get(ch, 0)

            if ch in curated_vi:
                py_c, vi_c, hints_c = curated_vi[ch]
                py = py_c
                meaning_vi = vi_c
                stroke_hints = hints_c
                hsk_lv = 1
            else:
                meaning_vi = defn
                stroke_hints = []

            if ch in existing_chars:
                db.query(HanziChar).filter(HanziChar.char == ch).update(
                    {
                        "meaning_en": defn,
                        "svg_strokes": svg_strokes,
                        "stroke_count": stroke_cnt,
                        "radical": rad or "",
                        "decomposition": decomp or "",
                        "hsk_level": hsk_lv,
                    }
                )
                updated += 1
            else:
                to_insert.append(
                    {
                        "char": ch,
                        "pinyin": py,
                        "meaning_vi": meaning_vi,
                        "meaning_en": defn,
                        "radical": rad,
                        "stroke_count": stroke_cnt,
                        "hsk_level": hsk_lv,
                        "decomposition": decomp,
                        "stroke_hints": stroke_hints,
                        "svg_strokes": svg_strokes,
                    }
                )

    if to_insert:
        batch_size = 500
        for i in range(0, len(to_insert), batch_size):
            db.bulk_insert_mappings(HanziChar, to_insert[i : i + batch_size])
            db.commit()
    db.commit()
    print(f"Hanzi import complete: inserted={len(to_insert)}, updated={updated}")


def import_hsk2_to_6(db) -> dict[str, int]:
    hsk_path = DATA_RAW / "hsk_complete.json"
    raw = json.load(hsk_path.open("r", encoding="utf-8"))

    # Map each word to its lowest HSK 2.0 level (o1..o6)
    by_level: dict[int, list[tuple[str, str, str]]] = {i: [] for i in range(1, 7)}
    hsk_char_level: dict[str, int] = {}

    for entry in raw:
        levels = entry.get("l") or []
        old_levels = [int(t[1:]) for t in levels if t.startswith("o") and t[1:].isdigit()]
        if not old_levels:
            continue
        lv = min(old_levels)
        if lv < 1 or lv > 6:
            continue
        hanzi = (entry.get("s") or "").strip()
        forms = entry.get("f") or []
        if not hanzi or not forms:
            continue
        pinyin = (forms[0].get("i", {}).get("y") or "").strip()
        meanings = forms[0].get("m") or []
        meaning_en = "; ".join(meanings[:3]).strip()
        by_level[lv].append((hanzi, pinyin, meaning_en))
        for c in hanzi:
            if c not in hsk_char_level or lv < hsk_char_level[c]:
                hsk_char_level[c] = lv

    print("HSK 2.0 word counts parsed:", {f"HSK{k}": len(v) for k, v in by_level.items()})

    existing_vocab_ids = {r[0] for r in db.execute(text("SELECT id FROM vocab_items")).all()}
    existing_hanzi_l1 = {
        r[0] for r in db.execute(text("SELECT hanzi FROM vocab_items WHERE hsk_level = 1")).all()
    }

    COURSE_META = {
        2: ("Tiếng Trung HSK 2 (Sơ cấp 2)", "Mở rộng 150 từ vựng giao tiếp hằng ngày, mua sắm, du lịch, công việc."),
        3: ("Tiếng Trung HSK 3 (Trung cấp 1)", "300 từ vựng chủ đề xã hội, học tập, sở thích & diễn đạt ý kiến."),
        4: ("Tiếng Trung HSK 4 (Trung cấp 2)", "600 từ vựng giao tiếp trôi chảy về văn hóa, kinh tế, công việc."),
        5: ("Tiếng Trung HSK 5 (Cao cấp 1)", "1,300 từ vựng đọc báo, xem phim và thảo luận chuyên sâu."),
        6: ("Tiếng Trung HSK 6 (Cao cấp 2)", "2,500 từ vựng tinh thông ngôn ngữ và văn bản học thuật."),
    }

    vocab_batch = []
    question_batch = []

    for lv in range(2, 7):
        words = by_level[lv]
        cid = f"course_hsk{lv}_vi"
        title, desc = COURSE_META[lv]
        if db.get(Course, cid) is None:
            db.add(
                Course(
                    id=cid,
                    slug=f"hsk{lv}-vi",
                    title=title,
                    description=desc,
                    ui_lang="vi",
                    level=f"HSK{lv}",
                    order_index=lv,
                    is_published=True,
                )
            )
            db.flush()

        # Split into 2 sections per HSK level
        mid = max(1, len(words) // 2)
        sec_defs = [
            (f"sec_hsk{lv}_1", f"Phần 1: HSK {lv}-I", f"HSK{lv} - I", 1, words[:mid]),
            (f"sec_hsk{lv}_2", f"Phần 2: HSK {lv}-II", f"HSK{lv} - II", 2, words[mid:]),
        ]

        global_u_idx = 0
        for sid, stitle, sbadge, sorder, s_words in sec_defs:
            if db.get(Section, sid) is None:
                db.add(Section(id=sid, course_id=cid, title=stitle, level_badge=sbadge, order_index=sorder))
                db.flush()

            # Group every 15 words into 1 Unit (3 lessons x 5 words)
            for u_start in range(0, len(s_words), 15):
                u_words = s_words[u_start : u_start + 15]
                if len(u_words) < 4:
                    continue
                global_u_idx += 1
                uid = f"hsk{lv}_u{global_u_idx}"
                preview = ", ".join(w[0] for w in u_words[:5])
                if db.get(Unit, uid) is None:
                    db.add(
                        Unit(
                            id=uid,
                            section_id=sid,
                            title=f"HSK {lv} — Chương {global_u_idx}",
                            subtitle=preview,
                            icon_key="book",
                            is_premium=(lv >= 3 and global_u_idx > 2),
                            order_index=global_u_idx,
                        )
                    )
                    db.flush()

                # Add vocab items
                for w_i, (zh, py, en) in enumerate(u_words):
                    vid = f"v_hsk{lv}_{global_u_idx}_{w_i + 1}"
                    if vid not in existing_vocab_ids and zh not in existing_hanzi_l1:
                        existing_vocab_ids.add(vid)
                        vocab_batch.append(
                            {
                                "id": vid,
                                "hanzi": zh,
                                "pinyin": py,
                                "meaning_vi": en,
                                "meaning_en": en,
                                "hsk_level": lv,
                                "example_zh": "",
                                "example_pinyin": "",
                                "example_vi": "",
                                "audio_url": f"/v1/audio/tts?text={quote(zh)}",
                            }
                        )

                # Build lessons (5 words each)
                for l_i, l_start in enumerate(range(0, len(u_words), 5), start=1):
                    chunk = u_words[l_start : l_start + 5]
                    if len(chunk) < 4:
                        continue
                    lid = f"{uid}_l{l_i}"
                    if db.get(Lesson, lid) is not None:
                        continue
                    ltype = "review" if l_i == 3 else "standard"
                    db.add(
                        Lesson(
                            id=lid,
                            unit_id=uid,
                            title=f"Bài {l_i}" if l_i < 3 else f"Ôn tập Chương {global_u_idx}",
                            lesson_type=ltype,
                            xp_reward=25 if ltype == "review" else 20,
                            order_index=l_i,
                        )
                    )
                    db.flush()

                    w0, w1, w2, w3 = chunk[0], chunk[1], chunk[2], chunk[3]
                    question_batch.extend(
                        [
                            {
                                "id": f"{lid}_q0",
                                "lesson_id": lid,
                                "q_type": "word_card",
                                "prompt_zh": w0[0],
                                "prompt_pinyin": w0[1],
                                "prompt_vi": w0[2],
                                "audio_url": f"/v1/audio/tts?text={quote(w0[0])}",
                                "payload": {"tip": f"Từ vựng HSK {lv} — Chạm nút Nghe để luyện phát âm."},
                                "order_index": 0,
                            },
                            {
                                "id": f"{lid}_q1",
                                "lesson_id": lid,
                                "q_type": "multiple_choice",
                                "prompt_zh": w0[0],
                                "prompt_pinyin": w0[1],
                                "prompt_vi": "Chọn nghĩa đúng của từ trên",
                                "audio_url": f"/v1/audio/tts?text={quote(w0[0])}",
                                "payload": {
                                    "options": [w0[2], w1[2], w2[2], w3[2]],
                                    "answer_index": 0,
                                    "explanation": f"{w0[0]} ({w0[1]}): {w0[2]}",
                                },
                                "order_index": 1,
                            },
                            {
                                "id": f"{lid}_q2",
                                "lesson_id": lid,
                                "q_type": "pinyin_match",
                                "prompt_zh": w1[0],
                                "prompt_pinyin": "",
                                "prompt_vi": f"Chọn Pinyin đúng cho '{w1[2]}'",
                                "audio_url": f"/v1/audio/tts?text={quote(w1[0])}",
                                "payload": {
                                    "options": [w1[1], w0[1], w2[1], w3[1]],
                                    "answer_index": 0,
                                    "explanation": f"{w1[0]} đọc là {w1[1]}.",
                                },
                                "order_index": 2,
                            },
                            {
                                "id": f"{lid}_q3",
                                "lesson_id": lid,
                                "q_type": "matching",
                                "prompt_zh": "",
                                "prompt_pinyin": "",
                                "prompt_vi": "Nối các cặp từ Hán tự với nghĩa đúng",
                                "audio_url": None,
                                "payload": {
                                    "pairs": [
                                        {"left": w0[0], "right": w0[2]},
                                        {"left": w1[0], "right": w1[2]},
                                        {"left": w2[0], "right": w2[2]},
                                        {"left": w3[0], "right": w3[2]},
                                    ],
                                    "explanation": f"Hoàn thành ghép cặp từ vựng HSK {lv}!",
                                },
                                "order_index": 3,
                            },
                        ]
                    )

        db.commit()

    print(f"Bulk inserting {len(vocab_batch)} HSK 2-6 vocab items & {len(question_batch)} questions...")
    for i in range(0, len(vocab_batch), 500):
        db.bulk_insert_mappings(VocabItem, vocab_batch[i : i + 500])
        db.commit()
    for i in range(0, len(question_batch), 500):
        db.bulk_insert_mappings(Question, question_batch[i : i + 500])
        db.commit()

    return hsk_char_level


def main():
    migrate_existing_columns()
    db = SessionLocal()
    try:
        hsk_char_level = import_hsk2_to_6(db)
        import_makemeahanzi(db, hsk_char_level)
    finally:
        db.close()
    print("ALL FULL DATASETS IMPORTED SUCCESSFULLY!")


if __name__ == "__main__":
    main()
