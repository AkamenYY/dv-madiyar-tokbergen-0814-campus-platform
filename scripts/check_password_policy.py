"""CI gate: the password policy of the variant must reject weak and accept strong passwords.

Variant: password_min_length=13, password_require_symbol=no.
Exit code 1 (blocks the PR) if any example gets the wrong verdict.
"""

import os
import sys

sys.path.insert(0, os.path.join(os.path.dirname(__file__), ".."))

from app.security import check_password  # noqa: E402

MIN_LENGTH = int(os.environ.get("PASSWORD_MIN_LENGTH", "13"))
REQUIRE_SYMBOL = os.environ.get("PASSWORD_REQUIRE_SYMBOL", "false").lower() in ("1", "true", "yes")

WEAK = [
    "password",  # common
    "Password123",  # 11 chars, too short
    "guestlectures2026",  # no upper case
    "GUESTLECTURES2026",  # no lower case
    "GuestLecturesNarxoz",  # no digit
    "Short1Aa",  # too short
]

STRONG = [
    "GuestLect2026",  # exactly 13 chars, no symbol: allowed by the variant
    "GuestLectures2026Narxoz",
    "Str0ng!Passw0rd#2026",  # symbols are allowed, just not required
]


def main() -> int:
    failed = 0
    print(f"policy: min_length={MIN_LENGTH} require_symbol={REQUIRE_SYMBOL}")
    for pw, expected in [(p, False) for p in WEAK] + [(p, True) for p in STRONG]:
        result = check_password(pw, MIN_LENGTH, REQUIRE_SYMBOL)
        ok = result["ok"] is expected
        failed += not ok
        verdict = "accepted" if result["ok"] else "rejected"
        failed_rules = [name for name, passed in result["rules"].items() if not passed]
        print(f"{'PASS' if ok else 'FAIL'}  {len(pw):>2} chars  {verdict:<8}  failed rules: {failed_rules or '-'}")
    if failed:
        print(f"{failed} example(s) got the wrong verdict", file=sys.stderr)
        return 1
    print("password policy gate passed")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
