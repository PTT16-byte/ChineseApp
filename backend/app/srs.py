from datetime import datetime, timedelta, timezone


def compute_next_srs(
    ease_factor: float,
    interval_days: int,
    repetitions: int,
    lapses: int,
    rating: int,
) -> tuple[float, int, int, int, datetime]:
    """
    SM-2 spaced repetition scheduler with 4-button UX:
      rating 1 = Again (Quên)
      rating 2 = Hard  (Khó)
      rating 3 = Good  (Nhớ)
      rating 4 = Easy  (Rất dễ)
    """
    now = datetime.now(timezone.utc)
    ease_factor = 2.5 if ease_factor is None else ease_factor
    interval_days = 0 if interval_days is None else interval_days
    repetitions = 0 if repetitions is None else repetitions
    lapses = 0 if lapses is None else lapses

    if rating <= 1:
        repetitions = 0
        lapses += 1
        interval_days = 1
        ease_factor = max(1.3, ease_factor - 0.2)
        due_at = now + timedelta(minutes=10)
        return round(ease_factor, 2), interval_days, repetitions, lapses, due_at

    if rating == 2:
        ease_factor = max(1.3, ease_factor - 0.15)
        interval_days = max(1, int(round(interval_days * 1.2))) if repetitions > 0 else 1
        repetitions += 1
    elif rating == 3:
        if repetitions == 0:
            interval_days = 1
        elif repetitions == 1:
            interval_days = 6
        else:
            interval_days = max(1, int(round(interval_days * ease_factor)))
        repetitions += 1
    else:  # rating >= 4
        ease_factor = min(3.0, ease_factor + 0.15)
        if repetitions == 0:
            interval_days = 4
        elif repetitions == 1:
            interval_days = 10
        else:
            interval_days = max(2, int(round(interval_days * ease_factor * 1.3)))
        repetitions += 1

    due_at = now + timedelta(days=interval_days)
    return round(ease_factor, 2), interval_days, repetitions, lapses, due_at
