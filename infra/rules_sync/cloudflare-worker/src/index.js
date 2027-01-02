/**
 * EZWallet Zero-DB Anonymous Structural Signal Collector & OTA Rules Host
 * (Cloudflare Worker + KV — Option 1 unified architecture, no R2 required).
 *
 * Routes:
 * - GET  /health            -> liveness check
 * - GET  /v1/rules/manifest -> serves `rules:manifest` JSON from KV (edge cached)
 * - GET  /v1/rules          -> serves `rules:pack` JSON from KV (edge cached)
 * - POST /v1/signals        -> collects 0-PII structural signals, rate-limits
 *                              per daily-rotating ephemeralBucket (max 5/day),
 *                              tracks quorum in KV (TTL 14d), saves candidate
 *                              records when quorum >= threshold (TTL 180d),
 *                              and optionally opens a GitHub Issue if configured.
 */
export default {
  async fetch(request, env) {
    const url = new URL(request.url);
    const method = request.method.toUpperCase();

    if (url.pathname === '/health') {
      if (method !== 'GET' && method !== 'HEAD') {
        return new Response('Method Not Allowed', { status: 405 });
      }
      return jsonResp({ ok: true, service: 'ezwallet-rules-signals' }, 200);
    }

    if (url.pathname === '/v1/rules/manifest') {
      if (method !== 'GET' && method !== 'HEAD') {
        return new Response('Method Not Allowed', { status: 405 });
      }
      const raw = await env.RULES_QUORUM_KV.get('rules:manifest', { type: 'text' });
      if (!raw) {
        return jsonResp({ error: 'manifest_not_published' }, 404);
      }
      return new Response(method === 'HEAD' ? null : raw, {
        status: 200,
        headers: {
          'Content-Type': 'application/json; charset=utf-8',
          'Cache-Control': 'public, max-age=3600',
        },
      });
    }

    if (url.pathname === '/v1/rules') {
      if (method !== 'GET' && method !== 'HEAD') {
        return new Response('Method Not Allowed', { status: 405 });
      }
      const raw = await env.RULES_QUORUM_KV.get('rules:pack', { type: 'text' });
      if (!raw) {
        return jsonResp({ error: 'rules_not_published' }, 404);
      }
      return new Response(method === 'HEAD' ? null : raw, {
        status: 200,
        headers: {
          'Content-Type': 'application/json; charset=utf-8',
          'Cache-Control': 'public, max-age=3600',
        },
      });
    }

    if (url.pathname !== '/v1/signals') {
      return new Response('Not Found', { status: 404 });
    }

    if (method !== 'POST') {
      return new Response('Method Not Allowed', { status: 405 });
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
    const nowIso = new Date().toISOString();
    const today = nowIso.slice(0, 10);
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

    if (buckets.size >= quorumThreshold) {
      const candidateKey = `candidate:${patternHash}`;
      const existingCandidateRaw = await kv.get(candidateKey);
      let firstSeenAt = nowIso;
      let status = 'pending';
      if (existingCandidateRaw) {
        try {
          const prev = JSON.parse(existingCandidateRaw);
          if (typeof prev.firstSeenAt === 'string') {
            firstSeenAt = prev.firstSeenAt;
          }
          if (typeof prev.status === 'string') {
            status = prev.status;
          }
        } catch {
          // Overwrite malformed entry cleanly.
        }
      }
      await kv.put(
        candidateKey,
        JSON.stringify({
          patternHash,
          packageName,
          direction,
          abstractTemplate,
          quorumCount: buckets.size,
          firstSeenAt,
          lastSeenAt: nowIso,
          status,
        }),
        { expirationTtl: 180 * 86400 }
      );
      console.log(
        JSON.stringify({
          event: 'quorum_reached',
          packageName,
          direction,
          quorumCount: buckets.size,
          patternHash,
        })
      );
    }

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
    headers: { 'Content-Type': 'application/json; charset=utf-8' },
  });
}
