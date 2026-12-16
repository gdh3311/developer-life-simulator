"""Bilingual text check (roadmap M8: "한국어와 영어에서 선택 의미 … 일치").

Scans GDScript for Korean/English pairs — t("ko", "en"), L(...), LL(...), tr(...) and
{"ko": "...", "en": "..."} — and reports pairs where:
  hangul-in-en   the English side contains Hangul
  empty          one side is empty and the other isn't
  untranslated   the Korean side has no Hangul but is long prose (likely English left in place)
  placeholders   %d / %s / %.1f counts differ between the two sides (a format() crash risk)
Usage: python tools/check_text.py [--strict]   (--strict exits 1 when anything is found)
"""
import re
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[1]
STR = r'"((?:[^"\\]|\\.)*)"'
PAIR_CALL = re.compile(r'\b(?:t|L|LL|tr)\(\s*' + STR + r'\s*,\s*' + STR + r'\s*\)', re.S)
PAIR_DICT = re.compile(r'"ko"\s*:\s*' + STR + r'\s*,\s*"en"\s*:\s*' + STR, re.S)
HANGUL = re.compile(r'[가-힣]')
# No space flag and no %c: prose like "10% daily" or "10% coupon" is a literal percent, not a template.
PLACEHOLDER = re.compile(r'%(?:[-+0#]*\d*(?:\.\d+)?)[dsfxX]')
## The language toggle shows the other language's name on purpose.
ALLOWED_HANGUL_EN = {'한국어'}


def placeholders(s: str) -> list:
    return sorted(PLACEHOLDER.findall(s.replace('%%', '')))


def scan(path: Path) -> list:
    text = path.read_text(encoding='utf-8')
    issues = []
    for rx in (PAIR_CALL, PAIR_DICT):
        for m in rx.finditer(text):
            ko, en = m.group(1), m.group(2)
            line = text.count('\n', 0, m.start()) + 1
            where = f'{path.relative_to(ROOT).as_posix()}:{line}'
            if HANGUL.search(en) and en not in ALLOWED_HANGUL_EN:
                issues.append(('hangul-in-en', where, en[:80]))
            if bool(ko.strip()) != bool(en.strip()):
                issues.append(('empty', where, (ko or en)[:80]))
            if not HANGUL.search(ko) and len(ko) > 40 and ' ' in ko and ko != en:
                issues.append(('untranslated', where, ko[:80]))
            if placeholders(ko) != placeholders(en):
                issues.append(('placeholders', where, f'{placeholders(ko)} vs {placeholders(en)}: {en[:60]}'))
    return issues


def main() -> int:
    issues = []
    for folder in ('scripts', 'tests'):
        for path in sorted((ROOT / folder).rglob('*.gd')):
            issues += scan(path)
    for kind, where, sample in issues:
        print(f'{kind:13} {where}  {sample}')
    print(f'{len(issues)} issue(s)')
    return 1 if issues and '--strict' in sys.argv else 0


if __name__ == '__main__':
    sys.exit(main())
