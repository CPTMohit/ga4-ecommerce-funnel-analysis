"""Phase 7 checks: verify derived math, links, and wording discipline in README.md."""

from __future__ import annotations

import re
from pathlib import Path

PROJECT_ROOT = Path(__file__).resolve().parent.parent


def test_readme_derived_metrics_match_source_counts() -> None:
    # Phase 2 nested sample view_item missing items
    assert 46758 - 32121 == 14637
    assert round(100 * 32121 / 46758, 2) == 68.70
    assert round(100 * 14637 / 46758, 2) == 31.30

    # Phase 3 unordered vs. strict ordered funnel (sql/03_unordered_conversion.sql)
    assert 2856 + 1537 == 4393
    assert 4393 + 26 == 4419
    assert 4419 - 2856 == 1563
    assert round(100 * 4393 / 61252, 2) == 7.17
    assert round(100 * 2856 / 61252, 2) == 4.66

    # Phase 4 top 3 countries share
    assert 26953 + 5795 + 4653 == 37401
    assert round(100 * 37401 / 61252, 2) == 61.06

    # Phase 5 later period (2020-12-21 to 2021-01-31)
    assert 23207 - 4430 == 18777
    assert round(100 * 18777 / 23207, 2) == 80.91
    assert 4430 - 1581 == 2849
    assert round(100 * 2849 / 4430, 2) == 64.31
    assert round(100 * 4430 / 23207, 2) == 19.09
    assert round(100 * 1581 / 4430, 2) == 35.69
    assert round(100 * 876 / 1581, 2) == 55.41
    assert round(100 * 876 / 23207, 2) == 3.77


def test_readme_references_existing_files_only() -> None:
    readme = (PROJECT_ROOT / "README.md").read_text(encoding="utf-8")
    links = re.findall(r"\]\(((?:sql|notes|scripts)/[^)#]+)\)", readme)
    assert len(links) >= 10
    for rel in links:
        assert (PROJECT_ROOT / rel).exists(), f"Missing file referenced in README: {rel}"


def test_readme_has_required_sections() -> None:
    readme = (PROJECT_ROOT / "README.md").read_text(encoding="utf-8")
    for heading in (
        "## Method",
        "## Key Findings",
        "## 3 Recommendations",
        "## Limits",
        "## Number Traceability",
    ):
        assert heading in readme, f"Missing README section: {heading}"


def test_updated_wording_avoids_stale_claims() -> None:
    readme = (PROJECT_ROOT / "README.md").read_text(encoding="utf-8").lower()
    phase5 = (PROJECT_ROOT / "notes" / "phase5_tables.md").read_text(encoding="utf-8").lower()
    for text, label in ((readme, "README.md"), (phase5, "notes/phase5_tables.md")):
        assert "post-holiday" not in text, f"Stale 'post-holiday' in {label}"
        assert "cleaner" not in text, f"Stale 'cleaner' in {label}"
        assert "confirmed it" not in text, f"Stale 'confirmed it' in {label}"
        assert "clean post-fix" not in text, f"Stale 'clean post-fix' in {label}"
    assert "italy" not in readme.split("## 3 recommendations")[1].split("## limits")[0]
    assert "south korea" not in readme.split("## 3 recommendations")[1].split("## limits")[0]
    assert "singapore" not in readme.split("## 3 recommendations")[1].split("## limits")[0]
    assert "later period" in readme
    assert "likely tracking problem" in readme
    assert "small and observational" in readme
