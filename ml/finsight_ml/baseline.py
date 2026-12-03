"""The baseline every model must beat: merchant lookup plus keyword rules.

It abstains (returns None) when nothing matches, which counts as wrong in
accuracy and F1, and is reported separately as coverage.
"""

from __future__ import annotations

from .names import keyword_category, rules

INCOME_HINTS = frozenset({"salary", "interest", "cashback"})


def _lookup() -> dict[str, str]:
    return {m["id"]: m["category"] for m in rules()["merchants"]}


def predict(merchant_norm: str, descriptor: str, direction: str) -> str | None:
    table = _lookup()
    if merchant_norm in table:
        return table[merchant_norm]
    hints = set(descriptor.split())
    if direction == "credit" and hints & INCOME_HINTS:
        return "income"
    # The same name-word rule the phone applies (shared/merchants.json).
    return keyword_category(merchant_norm)
