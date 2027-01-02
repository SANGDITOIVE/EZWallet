/**
 * Pure Web Crypto API helpers (AES-256-GCM sealed tokens, constant-time compare,
 * PKCE S256 verification). Works identically on Cloudflare Workers and Node 22.
 */

const textEncoder = new TextEncoder();
const textDecoder = new TextDecoder();

export function bytesToBase64Url(bytes: Uint8Array): string {
  let binary = '';
  for (let i = 0; i < bytes.length; i++) {
    binary += String.fromCharCode(bytes[i]);
  }
  return btoa(binary).replace(/\+/g, '-').replace(/\//g, '_').replace(/=+$/, '');
}

export function base64UrlToBytes(input: string): Uint8Array<ArrayBuffer> {
  const padded =
    input.replace(/-/g, '+').replace(/_/g, '/') +
    '='.repeat((4 - (input.length % 4)) % 4);
  const binary = atob(padded);
  const out = new Uint8Array(new ArrayBuffer(binary.length));
  for (let i = 0; i < binary.length; i++) {
    out[i] = binary.charCodeAt(i);
  }
  return out;
}

export function randomBase64Url(byteLength = 24): string {
  const buf = new Uint8Array(new ArrayBuffer(byteLength));
  crypto.getRandomValues(buf);
  return bytesToBase64Url(buf);
}

async function sha256Bytes(
  input: Uint8Array<ArrayBuffer>
): Promise<Uint8Array<ArrayBuffer>> {
  const digest = await crypto.subtle.digest('SHA-256', input);
  return new Uint8Array(digest);
}

export async function timingSafeEqualStr(a: string, b: string): Promise<boolean> {
  const [hashA, hashB] = await Promise.all([
    sha256Bytes(new Uint8Array(textEncoder.encode(a))),
    sha256Bytes(new Uint8Array(textEncoder.encode(b))),
  ]);
  let diff = 0;
  for (let i = 0; i < hashA.length; i++) {
    diff |= hashA[i] ^ hashB[i];
  }
  return diff === 0;
}

export async function verifyPkceS256(
  codeVerifier: string,
  expectedChallenge: string
): Promise<boolean> {
  if (!codeVerifier || !expectedChallenge) return false;
  if (codeVerifier.length < 43 || codeVerifier.length > 128) return false;
  const hash = await sha256Bytes(new Uint8Array(textEncoder.encode(codeVerifier)));
  const computed = bytesToBase64Url(hash);
  return timingSafeEqualStr(computed, expectedChallenge);
}

async function deriveAesGcmKey(masterSecret: string): Promise<CryptoKey> {
  const trimmed = masterSecret.trim();
  if (!trimmed) {
    throw new Error('TOKEN_ENCRYPTION_KEY is not configured');
  }
  const keyBytes = await sha256Bytes(new Uint8Array(textEncoder.encode(trimmed)));
  return crypto.subtle.importKey(
    'raw',
    keyBytes,
    { name: 'AES-GCM', length: 256 },
    false,
    ['encrypt', 'decrypt']
  );
}

const TOKEN_PREFIX = 'ezw1';

export async function encryptSealedToken<T extends Record<string, unknown>>(
  payload: T,
  masterSecret: string
): Promise<string> {
  const key = await deriveAesGcmKey(masterSecret);
  const iv = crypto.getRandomValues(new Uint8Array(12));
  const plaintext = textEncoder.encode(JSON.stringify(payload));
  const ciphertext = new Uint8Array(
    await crypto.subtle.encrypt({ name: 'AES-GCM', iv }, key, plaintext)
  );
  return `${TOKEN_PREFIX}.${bytesToBase64Url(iv)}.${bytesToBase64Url(ciphertext)}`;
}

export async function decryptSealedToken<T extends Record<string, unknown>>(
  token: string,
  masterSecret: string,
  nowMs: number = Date.now()
): Promise<T | null> {
  if (!token || typeof token !== 'string') return null;
  const parts = token.split('.');
  if (parts.length !== 3 || parts[0] !== TOKEN_PREFIX) return null;
  try {
    const iv = base64UrlToBytes(parts[1]);
    const ciphertext = base64UrlToBytes(parts[2]);
    if (iv.length !== 12 || ciphertext.length < 16) return null;
    const key = await deriveAesGcmKey(masterSecret);
    const plaintext = await crypto.subtle.decrypt(
      { name: 'AES-GCM', iv },
      key,
      ciphertext
    );
    const parsed = JSON.parse(textDecoder.decode(plaintext)) as T;
    if (!parsed || typeof parsed !== 'object') return null;
    if (typeof parsed.exp === 'number' && nowMs > parsed.exp) {
      return null;
    }
    return parsed;
  } catch {
    return null;
  }
}
