/**
 * EZWallet Zero-DB Anonymous Structural Signal Collector (Cloudflare Worker).
 *
 * - Validates strict Zero-PII payload schema (rejects any 4+ consecutive digits).
 * - Rate-limits per daily-rotating ephemeralBucket (max 5/day).
 * - Counts independent devices in Cloudflare KV (TTL 14 days).
 * - When quorum >= 5 unique devices is reached, opens an Issue in the private
 *   `ezwallet-rules` repository via GitHub REST API.
 */
export default {
  async fetch(request, env) {
    if (request.method !== 'POST') {
      return new Response('Method Not Allowed', { status: 405 });
    }

    const url = new URL(request.url);
    if (url.pathname !== '/v1/signals') {
      return new Response('Not Found', { status: 404 });
    }

    let body;
    try {
      const rawText = await request.text();
      if (rawText.length > 1024) {
        return jsonResp({ error: 'payload_too_large' }, 413);
      }
      body = JSON.parse(rawText);
    } catch {
      return jsonResp({ error: 'invalid_json' }, 400);
    }

    const {
      schemaVersion,
      packageName,
      direction,
      abstractTemplate,
      patternHash,
      ephemeralBucket,
    } = body || {};

    if (
      schemaVersion !== 1 ||
      typeof packageName !== 'string' ||
      packageName.length < 3 ||
      (direction !== 'expense' && direction !== 'income') ||
      typeof abstractTemplate !== 'string' ||
      abstractTemplate.length < 5 ||
      abstractTemplate.length > 320 ||
      typeof patternHash !== 'string' ||
      !/^[a-f0-9]{64}$/i.test(patternHash) ||
      typeof ephemeralBucket !== 'string' ||
      ephemeralBucket.length < 12
    ) {
      return jsonResp({ error: 'invalid_schema' }, 400);
    }

    // Server-side Layer 3 PII Guard: reject if 4+ consecutive digits remain.
    if (/\d{4,}/.test(abstractTemplate)) {
      return jsonResp({ error: 'pii_guard_rejected' }, 422);
    }

    const kv = env.RULES_QUORUM_KV;
    const today = new Date().toISOString().slice(0, 10);
    const rateKey = `rl:${today}:${ephemeralBucket}`;
    const currentCount = parseInt((await kv.get(rateKey)) || '0', 10);
    if (currentCount >= 5) {
      return jsonResp({ error: 'rate_limited' }, 429);
    }
    await kv.put(rateKey, String(currentCount + 1), { expirationTtl: 86400 });

    const quorumKey = `quorum:${patternHash}`;
    const existingRaw = await kv.get(quorumKey);
    const buckets = existingRaw ? new Set(JSON.parse(existingRaw)) : new Set();
    buckets.add(ephemeralBucket);

    const quorumThreshold = parseInt(env.QUORUM_THRESHOLD || '5', 10);
    await kv.put(quorumKey, JSON.stringify([...buckets]), {
      expirationTtl: 14 * 86400,
    });

    const createdKey = `issue_created:${patternHash}`;
    const alreadyCreated = await kv.get(createdKey);

    if (buckets.size >= quorumThreshold && !alreadyCreated && env.GITHUB_TOKEN && env.GITHUB_RULES_REPO) {
      const ghResp = await fetch(
        `https://api.github.com/repos/${env.GITHUB_RULES_REPO}/issues`,
        {
          method: 'POST',
          headers: {
            Authorization: `Bearer ${env.GITHUB_TOKEN}`,
            Accept: 'application/vnd.github+json',
            'User-Agent': 'ezwallet-rules-worker',
            'Content-Type': 'application/json',
          },
          body: JSON.stringify({
            title: `[Auto-Quorum] New pattern for ${packageName} (${direction})`,
            body: [
              `Quorum reached: **${buckets.size}** independent devices.`,
              '',
              `- **Package:** \`${packageName}\``,
              `- **Direction:** \`${direction}\``,
              `- **Pattern Hash:** \`${patternHash}\``,
              `- **Abstract Template (0-PII):**`,
              '```text',
              abstractTemplate,
              '```',
            ].join('\n'),
            labels: ['auto-quorum', 'rule-candidate'],
          }),
        }
      );

      if (ghResp.ok) {
        await kv.put(createdKey, '1', { expirationTtl: 90 * 86400 });
      }
    }

    return jsonResp({ ok: true, quorum: buckets.size }, 200);
  },
};

function jsonResp(data, status) {
  return new Response(JSON.stringify(data), {
    status,
    headers: { 'Content-Type': 'application/json' },
  });
}
