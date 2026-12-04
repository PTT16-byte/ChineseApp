from sqlalchemy.orm import Session

from app.hsk1_data import HSK1_HANZI, HSK1_UNITS, audio_url_for
from app.models import Course, HanziChar, Lesson, Question, Section, Unit, VocabItem


def _upsert(db: Session, model, pk, **kwargs):
    obj = db.get(model, pk)
    if obj is None:
        key_col = list(model.__table__.primary_key.columns)[0].name
        obj = model(**{key_col: pk, **kwargs})
        db.add(obj)
    else:
        for k, v in kwargs.items():
            setattr(obj, k, v)
    return obj


def seed_initial_data(db: Session) -> bool:
    """
    Idempotent seed of the full 150-word HSK 1 Vietnamese curriculum:
    - 1 Course, 2 Sections, 10 Units, 30 Lessons, 150 Vocab, 20 Hanzi
    - Every vocab & question includes real /static/audio/<hash>.mp3 URL
    """
    _upsert(
        db,
        Course,
        "course_hsk1_vi",
        slug="hsk1-vi",
        title="Tiếng Trung HSK 1 (150 từ chuẩn)",
        description="Trọn bộ 150 từ vựng HSK 1 chia 10 chủ đề có phát âm chuẩn Bắc Kinh, ghép câu, nối cặp & viết Hán tự.",
        ui_lang="vi",
        level="HSK1",
        order_index=1,
        is_published=True,
    )

    _upsert(
        db,
        Section,
        "sec_hsk1_1",
        course_id="course_hsk1_vi",
        title="Phần 1: Nền tảng giao tiếp (HSK 1-I)",
        level_badge="HSK1 - I",
        order_index=1,
    )
    _upsert(
        db,
        Section,
        "sec_hsk1_2",
        course_id="course_hsk1_vi",
        title="Phần 2: Đời sống & Mở rộng (HSK 1-II)",
        level_badge="HSK1 - II",
        order_index=2,
    )

    all_words = [w for u in HSK1_UNITS for w in u["words"]]

    # Remove earlier v1.0 sample unit IDs so course tree shows clean 10-unit HSK1 curriculum
    for legacy_uid in ("unit_greetings", "unit_numbers", "unit_food", "unit_family"):
        old_u = db.get(Unit, legacy_uid)
        if old_u is not None:
            db.delete(old_u)
    db.flush()

    for u_idx, u in enumerate(HSK1_UNITS):
        uid = u["id"]
        _upsert(
            db,
            Unit,
            uid,
            section_id=u["section_id"],
            title=u["title"],
            subtitle=u["subtitle"],
            icon_key=u["icon_key"],
            is_premium=u["is_premium"],
            order_index=u["order_index"],
        )

        words = u["words"]
        # Register all 15 vocab items of this unit
        for w_idx, (zh, py, vi, ex_zh, ex_vi) in enumerate(words):
            vid = f"v_{u_idx + 1}_{w_idx + 1}"
            _upsert(
                db,
                VocabItem,
                vid,
                hanzi=zh,
                pinyin=py,
                meaning_vi=vi,
                meaning_en="",
                hsk_level=1,
                example_zh=ex_zh,
                example_pinyin="",
                example_vi=ex_vi,
                audio_url=audio_url_for(zh),
            )

        # Split unit's 15 words into 3 lessons: Part 1 (words 0..4), Part 2 (words 5..9), Review (words 10..14)
        chunks = [
            (f"{uid}_l1", f"{u['title']} — Bài 1", "standard", 20, 1, words[0:5]),
            (f"{uid}_l2", f"{u['title']} — Bài 2", "standard", 20, 2, words[5:10]),
            (f"{uid}_l3", f"Ôn tập: {u['title']}", "review", 25, 3, words[10:15]),
        ]

        for lid, ltitle, ltype, xp, lorder, chunk in chunks:
            _upsert(
                db,
                Lesson,
                lid,
                unit_id=uid,
                title=ltitle,
                lesson_type=ltype,
                xp_reward=xp,
                order_index=lorder,
            )

            # Build 5 rich interactive questions per lesson
            w0, w1, w2, w3, w4 = chunk[0], chunk[1], chunk[2], chunk[3], chunk[4]

            # Q0: Word Card with real MP3 audio
            _upsert(
                db,
                Question,
                f"{lid}_q0",
                lesson_id=lid,
                q_type="word_card",
                prompt_zh=w0[0],
                prompt_pinyin=w0[1],
                prompt_vi=w0[2],
                audio_url=audio_url_for(w0[0]),
                payload={
                    "example_zh": w0[3],
                    "example_pinyin": "",
                    "example_vi": w0[4],
                    "tip": f"Chạm nút Loa 🔊 để nghe giọng chuẩn Bắc Kinh hoặc 🐢 để nghe chậm.",
                },
                order_index=0,
            )

            # Q1: Multiple Choice (pick Vietnamese meaning)
            distractors_vi = [x[2] for x in chunk[1:4]]
            opts_vi = [w0[2]] + distractors_vi
            _upsert(
                db,
                Question,
                f"{lid}_q1",
                lesson_id=lid,
                q_type="multiple_choice",
                prompt_zh=w0[0],
                prompt_pinyin=w0[1],
                prompt_vi="Chọn nghĩa tiếng Việt đúng của từ trên",
                audio_url=audio_url_for(w0[0]),
                payload={
                    "options": opts_vi,
                    "answer_index": 0,
                    "explanation": f"{w0[0]} ({w0[1]}) = {w0[2]}. Ví dụ: {w0[3]}",
                },
                order_index=1,
            )

            # Q2: Pinyin Match
            opts_py = [w1[1], w2[1], w3[1], w4[1]]
            _upsert(
                db,
                Question,
                f"{lid}_q2",
                lesson_id=lid,
                q_type="pinyin_match",
                prompt_zh=w1[0],
                prompt_pinyin="",
                prompt_vi=f"Chọn phiên âm Pinyin đúng cho '{w1[2]}'",
                audio_url=audio_url_for(w1[0]),
                payload={
                    "options": opts_py,
                    "answer_index": 0,
                    "explanation": f"{w1[0]} đọc là {w1[1]} ({w1[2]}).",
                },
                order_index=2,
            )

            # Q3: Matching 4 pairs
            _upsert(
                db,
                Question,
                f"{lid}_q3",
                lesson_id=lid,
                q_type="matching",
                prompt_zh="",
                prompt_pinyin="",
                prompt_vi="Nối các cặp Hán tự với nghĩa tiếng Việt tương ứng",
                audio_url=None,
                payload={
                    "pairs": [
                        {"left": w1[0], "right": w1[2]},
                        {"left": w2[0], "right": w2[2]},
                        {"left": w3[0], "right": w3[2]},
                        {"left": w4[0], "right": w4[2]},
                    ],
                    "explanation": "Tuyệt vời! Bạn đã ghép đúng cả 4 cặp từ vựng.",
                },
                order_index=3,
            )

            # Q4: Multiple Choice Listening / Recall for w2
            other_vi = [w0[2], w1[2], w3[2]]
            _upsert(
                db,
                Question,
                f"{lid}_q4",
                lesson_id=lid,
                q_type="multiple_choice",
                prompt_zh=w2[0],
                prompt_pinyin=w2[1],
                prompt_vi="Nghe phát âm và chọn nghĩa đúng",
                audio_url=audio_url_for(w2[0]),
                payload={
                    "options": [other_vi[0], w2[2], other_vi[1], other_vi[2]],
                    "answer_index": 1,
                    "explanation": f"{w2[0]} ({w2[1]}) = {w2[2]}. Ví dụ: {w2[3]}",
                },
                order_index=4,
            )

    # Seed 20 core HSK 1 Hanzi
    for ch, py, vi, rad, strokes, decomp, hints in HSK1_HANZI:
        _upsert(
            db,
            HanziChar,
            ch,
            pinyin=py,
            meaning_vi=vi,
            radical=rad,
            stroke_count=strokes,
            hsk_level=1,
            decomposition=decomp,
            stroke_hints=hints,
        )

    db.commit()
    return True
