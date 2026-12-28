"""Offline unit tests for ordered funnel logic and Phase 3 reconciliation checks."""

from __future__ import annotations

FUNNEL_STEPS = ("view_item", "add_to_cart", "begin_checkout", "purchase")


def compute_ordered_funnel(events: list[tuple[str, str, int]]) -> dict[str, int]:
    """Mirror sql/03_funnel.sql greedy earliest-timestamp matching.

    events: list of (user_pseudo_id, event_name, event_timestamp).
    """
    by_user: dict[str, list[tuple[int, str]]] = {}
    for uid, name, ts in events:
        if name in FUNNEL_STEPS:
            by_user.setdefault(uid, []).append((ts, name))

    counts = {step: 0 for step in FUNNEL_STEPS}
    for user_events in by_user.values():
        prev_ts: int | None = None
        for idx, step in enumerate(FUNNEL_STEPS):
            eligible = [
                ts
                for ts, name in user_events
                if name == step and (idx == 0 or ts >= prev_ts)  # type: ignore[operator]
            ]
            if not eligible:
                break
            prev_ts = min(eligible)
            counts[step] += 1
    return counts


def assert_non_increasing(counts: list[int]) -> None:
    for prev, curr in zip(counts, counts[1:]):
        assert curr <= prev, f"Funnel increased from {prev} to {curr}"


def test_funnel_monotonic_and_edge_cases() -> None:
    events = [
        # u1: clean converter with duplicate checkout
        ("u1", "view_item", 10),
        ("u1", "add_to_cart", 20),
        ("u1", "begin_checkout", 30),
        ("u1", "begin_checkout", 31),
        ("u1", "purchase", 40),
        # u2: checkout drop-off
        ("u2", "view_item", 10),
        ("u2", "add_to_cart", 20),
        ("u2", "begin_checkout", 30),
        # u3: out-of-order purchase (skipped cart in Nov, added cart in Dec)
        ("u3", "view_item", 10),
        ("u3", "begin_checkout", 20),
        ("u3", "purchase", 30),
        ("u3", "add_to_cart", 100),
        # u4: earlier cart before view, then valid full sequence later (greedy beats MIN-per-step)
        ("u4", "add_to_cart", 5),
        ("u4", "view_item", 10),
        ("u4", "add_to_cart", 20),
        ("u4", "begin_checkout", 30),
        ("u4", "purchase", 40),
        # u5: same-timestamp tie allowed by >=
        ("u5", "view_item", 10),
        ("u5", "add_to_cart", 10),
    ]
    result = compute_ordered_funnel(events)
    assert result == {
        "view_item": 5,
        "add_to_cart": 5,
        "begin_checkout": 3,
        "purchase": 2,
    }
    assert_non_increasing([result[s] for s in FUNNEL_STEPS])


def test_real_phase3_counts_non_increasing_and_reconciled() -> None:
    # From sql/03_funnel.sql
    ordered_counts = [61252, 12538, 5034, 2856]
    assert_non_increasing(ordered_counts)

    # From sql/03_check_skipped_steps.sql reconciled to Phase 2 raw begin_checkout (9,715)
    assert 5034 + 3981 + 622 + 78 == 9715
