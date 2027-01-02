#!/usr/bin/env python3
"""
Deterministic packer and ECDSA P-256 (SHA256withECDSA) signer for official
EZWallet plugins using JBR Java so signatures match Android JCA exactly.

Usage:
  python sign_official_plugins.py --init-key
  python sign_official_plugins.py
"""

from __future__ import annotations

import argparse
import hashlib
import json
import os
import subprocess
import sys
import tempfile
import zipfile
from datetime import datetime, timezone
from pathlib import Path

JAVA_BIN = r"D:\Applications\ANDROIDSTUDIO\jbr\bin\java.exe"
JAVAC_BIN = r"D:\Applications\ANDROIDSTUDIO\jbr\bin\javac.exe"

SCRIPT_DIR = Path(__file__).resolve().parent
BUDGET_DIR = SCRIPT_DIR.parent
REPO_ROOT = BUDGET_DIR.parent

PRIVATE_KEY_FILE = BUDGET_DIR / "android" / "ezwallet-plugin-signing-private.pkcs8.b64"
PUBLIC_KEY_FILE = SCRIPT_DIR / "official_plugin_public_key.spki.b64"

SAMPLES_DIR = BUDGET_DIR / "plugin_samples"
OFFICIAL_PLUGIN_DIRS = [
    ("split_bill_group", "2026-12-27"),
    ("compound_fire_planner", "2026-12-27"),
    ("impulse_buy_blocker", "2026-12-27"),
    ("loan_installment_lab", "2026-12-27"),
    ("vn_salary_tax_calc", "2027-01-02"),
    ("elastic_income_jars", "2027-01-02"),
    ("financial_health_wrapped", "2026-12-27"),
    ("vehicle_utility_tracker", "2026-12-27"),
    ("gold_savings_vault", "2026-12-27"),
    ("crypto_price_tracker", "2026-12-27"),
    ("offline_sandbox_demo", "2026-12-27"),
    ("icon_pack_classic_color", "2026-12-27"),
    ("icon_pack_pro_3d", "2026-12-27"),
    ("icon_pack_festive_fun", "2026-12-27"),
    ("decor_ginger_cat", "2026-12-27"),
    ("icon_pack_material_symbols", "2026-12-27"),
    ("font_pack_dm_sans", "2026-12-27"),
    ("font_pack_metropolis", "2026-12-27"),
    ("font_pack_roboto_condensed", "2026-12-27"),
    ("fina_map", "2026-12-28"),
    ("ai_copilot", "2027-01-01"),
]

OUTPUT_DIR = REPO_ROOT / "plugins"
PACKAGES_DIR = OUTPUT_DIR / "packages"
REGISTRY_FILE = OUTPUT_DIR / "registry.json"

DOWNLOAD_BASE_URL = (
    "https://raw.githubusercontent.com/SANGDITOIVE/EZWallet/main/plugins/packages"
)

JAVA_HELPER_SOURCE = r"""
import java.io.IOException;
import java.nio.file.Files;
import java.nio.file.Paths;
import java.security.KeyFactory;
import java.security.KeyPair;
import java.security.KeyPairGenerator;
import java.security.PrivateKey;
import java.security.PublicKey;
import java.security.Signature;
import java.security.spec.ECGenParameterSpec;
import java.security.spec.PKCS8EncodedKeySpec;
import java.security.spec.X509EncodedKeySpec;
import java.util.Base64;

public class EcTool {
    public static void main(String[] args) throws Exception {
        if (args.length < 1) {
            System.err.println("Missing command");
            System.exit(2);
        }
        String cmd = args[0];
        if ("keygen".equals(cmd)) {
            KeyPairGenerator kpg = KeyPairGenerator.getInstance("EC");
            kpg.initialize(new ECGenParameterSpec("secp256r1"));
            KeyPair kp = kpg.generateKeyPair();
            String privB64 = Base64.getEncoder().encodeToString(kp.getPrivate().getEncoded());
            String pubB64 = Base64.getEncoder().encodeToString(kp.getPublic().getEncoded());
            Files.writeString(Paths.get(args[1]), privB64);
            Files.writeString(Paths.get(args[2]), pubB64);
            System.out.println("KEYGEN_OK");
        } else if ("sign".equals(cmd)) {
            String privB64 = Files.readString(Paths.get(args[1])).trim().replaceAll("\\s+", "");
            byte[] data = Files.readAllBytes(Paths.get(args[2]));
            byte[] privBytes = Base64.getDecoder().decode(privB64);
            KeyFactory kf = KeyFactory.getInstance("EC");
            PrivateKey privKey = kf.generatePrivate(new PKCS8EncodedKeySpec(privBytes));
            Signature sig = Signature.getInstance("SHA256withECDSA");
            sig.initSign(privKey);
            sig.update(data);
            byte[] sigBytes = sig.sign();
            System.out.println(Base64.getEncoder().encodeToString(sigBytes));
        } else if ("verify".equals(cmd)) {
            String pubB64 = Files.readString(Paths.get(args[1])).trim().replaceAll("\\s+", "");
            byte[] data = Files.readAllBytes(Paths.get(args[2]));
            byte[] sigBytes = Base64.getDecoder().decode(args[3].trim().replaceAll("\\s+", ""));
            byte[] pubBytes = Base64.getDecoder().decode(pubB64);
            KeyFactory kf = KeyFactory.getInstance("EC");
            PublicKey pubKey = kf.generatePublic(new X509EncodedKeySpec(pubBytes));
            Signature sig = Signature.getInstance("SHA256withECDSA");
            sig.initVerify(pubKey);
            sig.update(data);
            boolean ok = sig.verify(sigBytes);
            System.out.println(ok ? "VERIFY_OK" : "VERIFY_FAIL");
            if (!ok) System.exit(1);
        } else {
            System.err.println("Unknown command: " + cmd);
            System.exit(2);
        }
    }
}
"""


class JavaEcTool:
    def __init__(self, tmp_dir: Path):
        self.tmp_dir = tmp_dir
        java_file = tmp_dir / "EcTool.java"
        java_file.write_text(JAVA_HELPER_SOURCE, encoding="utf-8")
        res = subprocess.run(
            [JAVAC_BIN, str(java_file)],
            capture_output=True,
            text=True,
            check=False,
        )
        if res.returncode != 0:
            raise RuntimeError(f"javac failed:\n{res.stderr}\n{res.stdout}")

    def _run(self, *args: str) -> str:
        res = subprocess.run(
            [JAVA_BIN, "-cp", str(self.tmp_dir), "EcTool", *args],
            capture_output=True,
            text=True,
            check=False,
        )
        if res.returncode != 0:
            raise RuntimeError(
                f"EcTool {' '.join(args[:1])} failed:\n{res.stderr}\n{res.stdout}"
            )
        return res.stdout.strip()

    def keygen(self, priv_path: Path, pub_path: Path) -> None:
        self._run("keygen", str(priv_path), str(pub_path))

    def sign_bytes(self, priv_path: Path, payload: bytes) -> str:
        payload_file = self.tmp_dir / "payload.bin"
        payload_file.write_bytes(payload)
        return self._run("sign", str(priv_path), str(payload_file))

    def verify_bytes(self, pub_path: Path, payload: bytes, sig_b64: str) -> bool:
        payload_file = self.tmp_dir / "verify_payload.bin"
        payload_file.write_bytes(payload)
        out = self._run("verify", str(pub_path), str(payload_file), sig_b64)
        return out == "VERIFY_OK"


def compute_package_sha256(file_map: dict[str, bytes]) -> str:
    """Exact mirror of PluginPackageValidator.computeFileMapSha256."""
    buf = []
    for key in sorted(file_map.keys()):
        digest = hashlib.sha256(file_map[key]).hexdigest()
        buf.append(f"{key}:{digest}\n")
    return hashlib.sha256("".join(buf).encode("utf-8")).hexdigest()


def build_deterministic_zip(source_dir: Path, out_zip: Path) -> tuple[str, str, dict]:
    file_map: dict[str, bytes] = {}
    for file_path in sorted(source_dir.rglob("*")):
        if not file_path.is_file():
            continue
        rel = file_path.relative_to(source_dir).as_posix()
        file_map[rel] = file_path.read_bytes()

    if "manifest.json" not in file_map:
        raise FileNotFoundError(f"Missing manifest.json in {source_dir}")

    manifest = json.loads(file_map["manifest.json"].decode("utf-8"))
    package_sha256 = compute_package_sha256(file_map)

    out_zip.parent.mkdir(parents=True, exist_ok=True)
    with zipfile.ZipFile(out_zip, "w", compression=zipfile.ZIP_DEFLATED, compresslevel=9) as zf:
        for rel in sorted(file_map.keys()):
            zi = zipfile.ZipInfo(filename=rel, date_time=(2026, 1, 1, 0, 0, 0))
            zi.compress_type = zipfile.ZIP_DEFLATED
            zi.create_system = 3  # Unix
            zi.external_attr = 0o100644 << 16  # Regular file (never symlink)
            zf.writestr(zi, file_map[rel])

    archive_bytes = out_zip.read_bytes()
    archive_sha256 = hashlib.sha256(archive_bytes).hexdigest()
    return archive_sha256, package_sha256, manifest


def build_release_signing_payload(
    plugin_id: str,
    version: str,
    archive_sha256: str,
    package_sha256: str,
    permissions: list[str],
    network_domains: list[str],
) -> str:
    sorted_perms = ",".join(sorted(set(p.strip() for p in permissions if p.strip())))
    sorted_domains = ",".join(
        sorted(set(d.strip().lower() for d in network_domains if d.strip()))
    )
    return (
        f"v1|release|{plugin_id}|{version}|{archive_sha256}|"
        f"{package_sha256}|{sorted_perms}|{sorted_domains}"
    )


def canonical_json(obj: object) -> str:
    return json.dumps(obj, sort_keys=True, separators=(",", ":"), ensure_ascii=False)


def main() -> int:
    parser = argparse.ArgumentParser()
    parser.add_argument(
        "--init-key",
        action="store_true",
        help="Generate a new ECDSA P-256 keypair if the private key does not exist.",
    )
    args = parser.parse_args()

    if not Path(JAVA_BIN).is_file() or not Path(JAVAC_BIN).is_file():
        print(f"ERROR: Java tools not found at {JAVA_BIN}", file=sys.stderr)
        return 1

    with tempfile.TemporaryDirectory(prefix="ezwallet_ec_") as tmp:
        ec = JavaEcTool(Path(tmp))

        if args.init_key:
            if PRIVATE_KEY_FILE.exists():
                print(
                    f"Private key already exists at {PRIVATE_KEY_FILE}; keeping existing key."
                )
            else:
                PRIVATE_KEY_FILE.parent.mkdir(parents=True, exist_ok=True)
                PUBLIC_KEY_FILE.parent.mkdir(parents=True, exist_ok=True)
                ec.keygen(PRIVATE_KEY_FILE, PUBLIC_KEY_FILE)
                print(f"Generated ECDSA P-256 keypair.")
                print(f"  Private key saved (gitignored): {PRIVATE_KEY_FILE}")
                print(f"  Public key saved (SPKI Base64): {PUBLIC_KEY_FILE}")
            return 0

        if not PRIVATE_KEY_FILE.is_file() or not PUBLIC_KEY_FILE.is_file():
            print(
                "ERROR: Missing signing keypair. Run with --init-key first.",
                file=sys.stderr,
            )
            return 1

        PACKAGES_DIR.mkdir(parents=True, exist_ok=True)
        entries = []

        for folder_name, reviewed_at in OFFICIAL_PLUGIN_DIRS:
            src_dir = SAMPLES_DIR / folder_name
            if not src_dir.is_dir():
                raise FileNotFoundError(f"Plugin sample folder not found: {src_dir}")

            manifest_preview = json.loads(
                (src_dir / "manifest.json").read_text(encoding="utf-8")
            )
            plugin_id = manifest_preview["id"]
            version = manifest_preview["version"]
            out_name = f"{plugin_id}-{version}.ezplugin"
            out_zip = PACKAGES_DIR / out_name

            archive_sha256, package_sha256, manifest = build_deterministic_zip(
                src_dir, out_zip
            )

            permissions = sorted(set(manifest.get("permissions", [])))
            network_domains = sorted(
                set(d.strip().lower() for d in manifest.get("networkDomains", []) if d.strip())
            )
            signing_payload = build_release_signing_payload(
                plugin_id=plugin_id,
                version=version,
                archive_sha256=archive_sha256,
                package_sha256=package_sha256,
                permissions=permissions,
                network_domains=network_domains,
            ).encode("utf-8")
            signature_b64 = ec.sign_bytes(PRIVATE_KEY_FILE, signing_payload)

            if not ec.verify_bytes(PUBLIC_KEY_FILE, signing_payload, signature_b64):
                raise RuntimeError(f"Self-verify failed for {plugin_id}@{version}")

            entry_obj = {
                "id": plugin_id,
                "name": manifest["name"],
                "version": version,
                "description": manifest.get("description", ""),
                "author": manifest.get("author", "EZWallet Official"),
                "reviewedAt": reviewed_at,
                "permissions": permissions,
                "networkDomains": network_domains,
                "downloadUrl": f"{DOWNLOAD_BASE_URL}/{out_name}",
                "archiveSha256": archive_sha256,
                "packageSha256": package_sha256,
                "sizeBytes": out_zip.stat().st_size,
                "signature": signature_b64,
            }
            if manifest.get("kind") and manifest.get("kind") != "app":
                entry_obj["kind"] = manifest["kind"]
            entries.append(entry_obj)
            print(
                f"Packed & verified: {out_name} ({out_zip.stat().st_size} bytes) "
                f"archiveSha256={archive_sha256[:12]}..."
            )

        payload = {
            "schemaVersion": 1,
            "generatedAt": datetime.now(timezone.utc).strftime("%Y-%m-%dT%H:%M:%SZ"),
            "revokedPlugins": [],
            "plugins": entries,
        }
        canonical_payload_bytes = canonical_json(payload).encode("utf-8")
        registry_sig = ec.sign_bytes(PRIVATE_KEY_FILE, canonical_payload_bytes)

        if not ec.verify_bytes(PUBLIC_KEY_FILE, canonical_payload_bytes, registry_sig):
            raise RuntimeError("Self-verify failed for registry.json")

        registry_doc = {
            "payload": payload,
            "signature": registry_sig,
        }
        REGISTRY_FILE.parent.mkdir(parents=True, exist_ok=True)
        REGISTRY_FILE.write_text(
            json.dumps(registry_doc, ensure_ascii=False, indent=2) + "\n",
            encoding="utf-8",
        )
        print(f"Wrote & verified registry: {REGISTRY_FILE}")

    return 0


if __name__ == "__main__":
    raise SystemExit(main())
