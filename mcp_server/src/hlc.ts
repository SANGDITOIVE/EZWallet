import type { DeltaOp, LedgerSnapshot, SyncEntityRecord } from './types.js';

export interface ParsedHlc {
  wallTimeMs: number;
  counter: number;
  deviceId: string;
}

/**
 * Parses `<16-digit ms>-<5-digit counter>-<deviceId>` identically to Flutter `HlcTimestamp.parse`.
 */
export function parseHlc(raw: string): ParsedHlc {
  const firstDash = raw.indexOf('-');
  const secondDash = raw.indexOf('-', firstDash + 1);
  if (firstDash <= 0 || secondDash <= firstDash) {
    throw new Error(`Invalid HLC timestamp: ${raw}`);
  }
  const wallTimeMs = Number.parseInt(raw.substring(0, firstDash), 10);
  const counter = Number.parseInt(raw.substring(firstDash + 1, secondDash), 10);
  if (!Number.isFinite(wallTimeMs) || !Number.isFinite(counter)) {
    throw new Error(`Invalid HLC numbers: ${raw}`);
  }
  return {
    wallTimeMs,
    counter,
    deviceId: raw.substring(secondDash + 1),
  };
}

export function compareHlc(aRaw: string, bRaw: string): number {
  const a = parseHlc(aRaw);
  const b = parseHlc(bRaw);
  if (a.wallTimeMs !== b.wallTimeMs) {
    return a.wallTimeMs - b.wallTimeMs;
  }
  if (a.counter !== b.counter) {
    return a.counter - b.counter;
  }
  if (a.deviceId === b.deviceId) return 0;
  return a.deviceId < b.deviceId ? -1 : 1;
}

/**
 * Deterministic LWW tie-break matching `SyncEntityRecord.winsOver`:
 * compares `hlc_timestamp`, then `op_id`.
 */
export function winsOver(
  candidate: Pick<SyncEntityRecord, 'hlc_timestamp' | 'op_id'>,
  existing: Pick<SyncEntityRecord, 'hlc_timestamp' | 'op_id'>
): boolean {
  const cmp = compareHlc(candidate.hlc_timestamp, existing.hlc_timestamp);
  if (cmp !== 0) return cmp > 0;
  if (candidate.op_id === existing.op_id) return false;
  return candidate.op_id > existing.op_id;
}

export function mergeSnapshotWithOps(
  base: LedgerSnapshot | null,
  ops: DeltaOp[]
): LedgerSnapshot {
  const entities: Record<string, SyncEntityRecord> = {
    ...(base?.entities ?? {}),
  };
  let lastHlc = base?.last_hlc ?? '';

  for (const op of ops) {
    const key = `${op.entity_type}:${op.entity_id}`;
    const candidate: SyncEntityRecord = {
      entity_type: op.entity_type,
      entity_id: op.entity_id,
      hlc_timestamp: op.hlc_timestamp,
      op_id: op.op_id,
      deleted: op.op_type === 'delete',
      data: op.payload ?? {},
    };
    const existing = entities[key];
    if (!existing || winsOver(candidate, existing)) {
      entities[key] = candidate;
    }
    if (!lastHlc || compareHlc(op.hlc_timestamp, lastHlc) > 0) {
      lastHlc = op.hlc_timestamp;
    }
  }

  return {
    version: base?.version ?? 1,
    compacted_at: base?.compacted_at ?? new Date(0).toISOString(),
    last_hlc: lastHlc,
    entities,
  };
}
