#!/usr/bin/env python3
"""
Validates vn_bank_rules.json (schema + ReDoS < 5ms benchmark on 2000-char input)
and emits rules_manifest.json with SHA-256 checksum for Cloudflare R2 CDN.
"""
import hashlib
import json
import re
import sys
import time
from pathlib import Path


def check_regex(pattern: str, label: str) -> None:
    compiled = re.compile(pattern, re.IGNORECASE)
    noisy = ("a1,234.567 " * 185) + " -99,000 VND tai TestStore"
    t0 = time.perf_counter()
    compiled.search(noisy)
    elapsed_ms = (time.perf_counter() - t0) * 1000.0
    if elapsed_ms > 5.0:
        raise RuntimeError(
            f"ReDoS guard failed for {label}: {elapsed_ms:.2f}ms > 5.0ms"
        )


def main() -> int:
    if len(sys.argv) < 3:
        print("Usage: validate_and_sign_rules.py <vn_bank_rules.json> <out_manifest.json> [rules_public_url]")
        return 1

    rules_path = Path(sys.argv[1])
    manifest_path = Path(sys.argv[2])
    rules_url = sys.argv[3] if len(sys.argv) > 3 else "REPLACE_WITH_R2_PUBLIC_URL/vn_bank_rules.json"

    raw_bytes = rules_path.read_bytes()
    data = json.loads(raw_bytes.decode("utf-8"))

    assert data.get("schemaVersion") == 1, "schemaVersion must be 1"
    assert isinstance(data.get("rulesVersion"), int), "rulesVersion must be int"

    check_regex(data["globalSignedAmountRegex"], "globalSignedAmountRegex")
    check_regex(data["globalUnsignedAmountRegex"], "globalUnsignedAmountRegex")
    for idx, pat in enumerate(data.get("globalBalanceExcludePatterns", [])):
        check_regex(pat, f"globalBalanceExcludePatterns[{idx}]")
    for src in data.get("sources", []):
        for tpl in src.get("templates", []):
            check_regex(tpl["amountRegex"], f"{src['id']}.{tpl['templateId']}.amountRegex")
            if tpl.get("merchantRegex"):
                check_regex(tpl["merchantRegex"], f"{src['id']}.{tpl['templateId']}.merchantRegex")

    digest = hashlib.sha256(raw_bytes).hexdigest()
    manifest = {
        "schemaVersion": data["schemaVersion"],
        "rulesVersion": data["rulesVersion"],
        "minAppBuild": data.get("minAppBuild", 2459),
        "rulesUrl": rules_url,
        "sha256": digest,
    }
    manifest_path.write_text(json.dumps(manifest, indent=2) + "\n", encoding="utf-8")
    print(f"OK: validated {len(data.get('sources', []))} sources, sha256={digest}")
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
