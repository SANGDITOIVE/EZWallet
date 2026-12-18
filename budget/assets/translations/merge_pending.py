#!/usr/bin/env python3
"""Merge pending translation fragments into generated/en.json and generated/vi.json.

Reads all *.json files in assets/translations/pending/ (each shaped
{"en": {...}, "vi": {...}}) and merges them into assets/translations/generated/en.json
and assets/translations/generated/vi.json.

Usage:
    python assets/translations/merge_pending.py [--force] [--dry-run]
"""

from __future__ import annotations

import argparse
import json
import re
import sys
import unicodedata
from pathlib import Path

PLACEHOLDER_RE = re.compile(r"\{[a-zA-Z0-9_]*\}|%[sdif]")


def extract_placeholders(text: str) -> list[str]:
    return sorted(PLACEHOLDER_RE.findall(text))


def load_json(path: Path) -> dict:
    with open(path, "r", encoding="utf-8-sig") as f:
        data = json.load(f)
    if not isinstance(data, dict):
        raise ValueError(f"{path} must contain a JSON object at top level")
    return data


def write_json(path: Path, data: dict[str, str]) -> None:
    content = json.dumps(data, indent=2, ensure_ascii=False) + "\n"
    path.write_text(content, encoding="utf-8")


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(
        description="Merge pending/*.json translations into generated/en.json and generated/vi.json."
    )
    parser.add_argument(
        "--force",
        action="store_true",
        help="Overwrite existing keys in generated/en.json and generated/vi.json when values differ.",
    )
    parser.add_argument(
        "--dry-run",
        action="store_true",
        help="Preview changes and conflicts without modifying generated/*.json.",
    )
    args = parser.parse_args(argv)

    translations_dir = Path(__file__).resolve().parent
    pending_dir = translations_dir / "pending"
    generated_dir = translations_dir / "generated"
    en_path = generated_dir / "en.json"
    vi_path = generated_dir / "vi.json"

    if not en_path.exists() or not vi_path.exists():
        print(f"ERROR: Expected {en_path} and {vi_path} to exist.", file=sys.stderr)
        return 1

    en_data: dict[str, str] = load_json(en_path)
    vi_data: dict[str, str] = load_json(vi_path)

    if not pending_dir.exists():
        print(f"Pending directory does not exist: {pending_dir} (nothing to merge)")
        return 0

    pending_files = sorted(pending_dir.glob("*.json"))
    if not pending_files:
        print(f"No pending *.json files found in {pending_dir} (nothing to merge)")
        return 0

    added_en = 0
    added_vi = 0
    overwritten_en = 0
    overwritten_vi = 0
    skipped_same = 0
    conflicts: list[str] = []
    warnings: list[str] = []
    seen_pending_sources: dict[str, dict[str, tuple[str, str]]] = {"en": {}, "vi": {}}

    for pfile in pending_files:
        try:
            payload = load_json(pfile)
        except Exception as exc:
            print(f"ERROR: Failed to parse {pfile.name}: {exc}", file=sys.stderr)
            return 1

        en_block = payload.get("en", {})
        vi_block = payload.get("vi", {})
        if not isinstance(en_block, dict) or not isinstance(vi_block, dict):
            print(
                f"ERROR: {pfile.name} must have dict 'en' and 'vi' keys.",
                file=sys.stderr,
            )
            return 1

        en_only = sorted(set(en_block.keys()) - set(vi_block.keys()))
        vi_only = sorted(set(vi_block.keys()) - set(en_block.keys()))
        if en_only:
            warnings.append(f"{pfile.name}: keys in 'en' missing from 'vi': {en_only}")
        if vi_only:
            warnings.append(f"{pfile.name}: keys in 'vi' missing from 'en': {vi_only}")

        for lang, block, target in (
            ("en", en_block, en_data),
            ("vi", vi_block, vi_data),
        ):
            for key, raw_val in block.items():
                if not isinstance(raw_val, str):
                    warnings.append(
                        f"{pfile.name} [{lang}] key {key!r}: non-string value ({type(raw_val).__name__}), skipped"
                    )
                    continue
                val = unicodedata.normalize("NFC", raw_val)

                # Track cross-file pending collisions
                if key in seen_pending_sources[lang]:
                    prev_file, prev_val = seen_pending_sources[lang][key]
                    if prev_val != val:
                        conflicts.append(
                            f"PENDING COLLISION [{lang}] {key!r}: {prev_file} ({prev_val!r}) vs {pfile.name} ({val!r})"
                        )
                seen_pending_sources[lang][key] = (pfile.name, val)

                if key not in target:
                    target[key] = val
                    if lang == "en":
                        added_en += 1
                    else:
                        added_vi += 1
                elif target[key] == val:
                    skipped_same += 1
                else:
                    if args.force:
                        conflicts.append(
                            f"OVERWRITTEN [{lang}] {key!r} from {pfile.name}: {target[key]!r} -> {val!r}"
                        )
                        target[key] = val
                        if lang == "en":
                            overwritten_en += 1
                        else:
                            overwritten_vi += 1
                    else:
                        conflicts.append(
                            f"CONFLICT (kept existing) [{lang}] {key!r} from {pfile.name}: existing={target[key]!r} vs pending={val!r}"
                        )

    # Validate placeholder parity across merged result
    placeholder_mismatches = 0
    for key in sorted(set(en_data.keys()) & set(vi_data.keys())):
        pe = extract_placeholders(en_data[key])
        pv = extract_placeholders(vi_data[key])
        if pe != pv:
            placeholder_mismatches += 1
            warnings.append(
                f"PLACEHOLDER MISMATCH {key!r}: en={pe} ({en_data[key]!r}) vs vi={pv} ({vi_data[key]!r})"
            )

    missing_vi = sorted(set(en_data.keys()) - set(vi_data.keys()))
    missing_en = sorted(set(vi_data.keys()) - set(en_data.keys()))
    if missing_vi:
        warnings.append(f"Keys in en.json missing from vi.json after merge ({len(missing_vi)}): {missing_vi[:10]}")
    if missing_en:
        warnings.append(f"Keys in vi.json missing from en.json after merge ({len(missing_en)}): {missing_en[:10]}")

    if not args.dry_run:
        write_json(en_path, en_data)
        write_json(vi_path, vi_data)

    mode = "DRY RUN" if args.dry_run else "MERGED"
    print(f"=== {mode}: {len(pending_files)} pending file(s) processed ===")
    print(f"Pending files : {', '.join(p.name for p in pending_files)}")
    print(f"en.json total : {len(en_data)} (added={added_en}, overwritten={overwritten_en})")
    print(f"vi.json total : {len(vi_data)} (added={added_vi}, overwritten={overwritten_vi})")
    print(f"Unchanged dup : {skipped_same}")
    print(f"Conflicts     : {len(conflicts)}")
    for c in conflicts:
        print(f"  - {c}")
    print(f"Warnings      : {len(warnings)}")
    for w in warnings:
        print(f"  ! {w}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
