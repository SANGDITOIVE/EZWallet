import { promises as fs } from 'node:fs';
import path from 'node:path';

import { resolveDriveConfigFromEnvOrFile } from './config.js';
import { mergeSnapshotWithOps } from './hlc.js';
import type {
  AssetPackPrefs,
  DeltaOp,
  DriveFile,
  DriveStore,
  LedgerSnapshot,
  McpInboxPayload,
  NormalizedBudget,
  NormalizedPluginState,
  NormalizedStockConfig,
  NormalizedStockTrade,
  NormalizedTransaction,
  ReadThroughState,
} from './types.js';

const FRIENDLY_CATEGORY_NAMES: Record<string, string> = {
  coffee: 'Cà phê',
  food: 'Ăn uống',
  transport: 'Di chuyển',
  groceries: 'Siêu thị',
  bills: 'Hóa đơn',
  refund: 'Hoàn tiền',
  salary: 'Lương',
  other: 'Khác',
};

export class InMemoryDriveStore implements DriveStore {
  public snapshot: LedgerSnapshot | null = null;
  public readonly changelog: DriveFile[] = [];
  public readonly mcpInbox: DriveFile[] = [];
  private seq = 0;

  async readLatestSnapshot(): Promise<LedgerSnapshot | null> {
    return this.snapshot;
  }

  async listChangelogFiles(): Promise<DriveFile[]> {
    return [...this.changelog].sort((a, b) => a.name.localeCompare(b.name));
  }

  async listMcpInboxFiles(): Promise<DriveFile[]> {
    return [...this.mcpInbox].sort((a, b) => a.name.localeCompare(b.name));
  }

  async writeMcpInboxFile(fileName: string, jsonContent: string): Promise<void> {
    const existingIdx = this.mcpInbox.findIndex((f) => f.name === fileName);
    const file: DriveFile = {
      id: existingIdx >= 0 ? this.mcpInbox[existingIdx].id : `mcp_${++this.seq}`,
      name: fileName,
      modifiedTime: new Date().toISOString(),
      content: jsonContent,
    };
    if (existingIdx >= 0) {
      this.mcpInbox[existingIdx] = file;
    } else {
      this.mcpInbox.push(file);
    }
  }
}

/**
 * Local filesystem Drive mirror (`snapshots/`, `changelog/`, `mcp_inbox/`) for
 * offline CLI testing and verification without Google Drive network calls.
 */
export class LocalFsDriveStore implements DriveStore {
  constructor(private readonly rootDir: string) {}

  async readLatestSnapshot(): Promise<LedgerSnapshot | null> {
    const snapPath = path.join(this.rootDir, 'snapshots', 'latest_ledger.json');
    try {
      const raw = await fs.readFile(snapPath, 'utf8');
      return JSON.parse(raw) as LedgerSnapshot;
    } catch {
      return null;
    }
  }

  async listChangelogFiles(): Promise<DriveFile[]> {
    return this.readJsonDir(path.join(this.rootDir, 'changelog'));
  }

  async listMcpInboxFiles(): Promise<DriveFile[]> {
    return this.readJsonDir(path.join(this.rootDir, 'mcp_inbox'));
  }

  async writeMcpInboxFile(fileName: string, jsonContent: string): Promise<void> {
    const dir = path.join(this.rootDir, 'mcp_inbox');
    await fs.mkdir(dir, { recursive: true });
    await fs.writeFile(path.join(dir, fileName), jsonContent, 'utf8');
  }

  private async readJsonDir(dirPath: string): Promise<DriveFile[]> {
    try {
      const names = await fs.readdir(dirPath);
      const out: DriveFile[] = [];
      for (const name of names) {
        if (!name.endsWith('.json') || name.endsWith('.tmp.json')) continue;
        const full = path.join(dirPath, name);
        const stat = await fs.stat(full);
        const content = await fs.readFile(full, 'utf8');
        out.push({
          id: name,
          name,
          modifiedTime: stat.mtime.toISOString(),
          content,
        });
      }
      return out.sort((a, b) => a.name.localeCompare(b.name));
    } catch {
      return [];
    }
  }
}

export interface GoogleDriveClientConfig {
  accessToken?: string;
  refreshToken?: string;
  clientId?: string;
  clientSecret?: string;
}

/**
 * Google Drive API v3 client using Node native `fetch` (zero hardcoded credentials).
 */
export class GoogleDriveClient implements DriveStore {
  private cachedAccessToken: string | null;
  private tokenExpiresAtMs = 0;
  private cachedTree: Record<string, string> | null = null;

  constructor(private readonly config: GoogleDriveClientConfig) {
    this.cachedAccessToken = config.accessToken ?? null;
    if (this.cachedAccessToken) {
      this.tokenExpiresAtMs = Date.now() + 45 * 60 * 1000;
    }
  }

  static fromEnv(): GoogleDriveClient {
    return new GoogleDriveClient(resolveDriveConfigFromEnvOrFile());
  }

  private async getAccessToken(): Promise<string> {
    if (this.cachedAccessToken && Date.now() < this.tokenExpiresAtMs) {
      return this.cachedAccessToken;
    }
    if (!this.config.refreshToken || !this.config.clientId) {
      throw new Error(
        'Missing Google OAuth credentials: run `npm run auth` in mcp_server/ (saves ~/.ezwallet-mcp.json) or set GOOGLE_REFRESH_TOKEN + GOOGLE_CLIENT_ID.'
      );
    }
    const params = new URLSearchParams({
      grant_type: 'refresh_token',
      refresh_token: this.config.refreshToken,
      client_id: this.config.clientId,
    });
    if (this.config.clientSecret) {
      params.set('client_secret', this.config.clientSecret);
    }
    const res = await fetch('https://oauth2.googleapis.com/token', {
      method: 'POST',
      headers: { 'Content-Type': 'application/x-www-form-urlencoded' },
      body: params.toString(),
    });
    if (!res.ok) {
      const txt = await res.text();
      throw new Error(`OAuth token refresh failed (${res.status}): ${txt}`);
    }
    const body = (await res.json()) as {
      access_token: string;
      expires_in?: number;
    };
    this.cachedAccessToken = body.access_token;
    const ttlMs = ((body.expires_in ?? 3600) - 60) * 1000;
    this.tokenExpiresAtMs = Date.now() + Math.max(30_000, ttlMs);
    return this.cachedAccessToken;
  }

  private async ensureFolder(name: string, parentId?: string): Promise<string> {
    const token = await this.getAccessToken();
    const parentQuery = parentId ? ` and '${parentId}' in parents` : '';
    const q = `mimeType = 'application/vnd.google-apps.folder' and name = '${name}' and trashed = false${parentQuery}`;
    const listUrl = new URL('https://www.googleapis.com/drive/v3/files');
    listUrl.searchParams.set('q', q);
    listUrl.searchParams.set('fields', 'files(id,name)');
    listUrl.searchParams.set('spaces', 'drive');

    const listRes = await fetch(listUrl, {
      headers: { Authorization: `Bearer ${token}` },
    });
    if (!listRes.ok) {
      throw new Error(`Drive list folders failed: ${listRes.status}`);
    }
    const listJson = (await listRes.json()) as {
      files?: Array<{ id: string; name: string }>;
    };
    if (listJson.files && listJson.files.length > 0) {
      return listJson.files[0].id;
    }

    const createRes = await fetch('https://www.googleapis.com/drive/v3/files', {
      method: 'POST',
      headers: {
        Authorization: `Bearer ${token}`,
        'Content-Type': 'application/json; charset=UTF-8',
      },
      body: JSON.stringify({
        name,
        mimeType: 'application/vnd.google-apps.folder',
        ...(parentId ? { parents: [parentId] } : {}),
      }),
    });
    if (!createRes.ok) {
      throw new Error(`Drive create folder failed: ${createRes.status}`);
    }
    const created = (await createRes.json()) as { id: string };
    return created.id;
  }

  private async ensureTree(): Promise<Record<string, string>> {
    if (this.cachedTree) return this.cachedTree;
    const root = await this.ensureFolder('FinanceOS_Sync');
    const [snapshots, changelog, mcpInbox, mcpProcessed] = await Promise.all([
      this.ensureFolder('snapshots', root),
      this.ensureFolder('changelog', root),
      this.ensureFolder('mcp_inbox', root),
      this.ensureFolder('mcp_processed', root),
    ]);
    this.cachedTree = {
      root,
      snapshots,
      changelog,
      mcp_inbox: mcpInbox,
      mcp_processed: mcpProcessed,
    };
    return this.cachedTree;
  }

  private async listJsonFilesInFolder(folderId: string): Promise<DriveFile[]> {
    const token = await this.getAccessToken();
    const listUrl = new URL('https://www.googleapis.com/drive/v3/files');
    listUrl.searchParams.set('q', `'${folderId}' in parents and trashed = false`);
    listUrl.searchParams.set('fields', 'files(id,name,modifiedTime)');
    listUrl.searchParams.set('pageSize', '500');

    const res = await fetch(listUrl, {
      headers: { Authorization: `Bearer ${token}` },
    });
    if (!res.ok) {
      throw new Error(`Drive list files failed: ${res.status}`);
    }
    const json = (await res.json()) as {
      files?: Array<{ id: string; name: string; modifiedTime?: string }>;
    };
    const out: DriveFile[] = [];
    for (const f of json.files ?? []) {
      if (!f.name.endsWith('.json') || f.name.endsWith('.tmp.json')) continue;
      const contentRes = await fetch(
        `https://www.googleapis.com/drive/v3/files/${f.id}?alt=media`,
        { headers: { Authorization: `Bearer ${token}` } }
      );
      if (!contentRes.ok) {
        throw new Error(`Drive read file ${f.id} failed: ${contentRes.status}`);
      }
      out.push({
        id: f.id,
        name: f.name,
        modifiedTime: f.modifiedTime ?? new Date(0).toISOString(),
        content: await contentRes.text(),
      });
    }
    return out;
  }

  async readLatestSnapshot(): Promise<LedgerSnapshot | null> {
    const tree = await this.ensureTree();
    const files = await this.listJsonFilesInFolder(tree.snapshots);
    const matches = files
      .filter((f) => f.name === 'latest_ledger.json')
      .sort((a, b) => b.modifiedTime.localeCompare(a.modifiedTime));
    if (matches.length === 0) return null;
    return JSON.parse(matches[0].content) as LedgerSnapshot;
  }

  async listChangelogFiles(): Promise<DriveFile[]> {
    const tree = await this.ensureTree();
    return this.listJsonFilesInFolder(tree.changelog);
  }

  async listMcpInboxFiles(): Promise<DriveFile[]> {
    const tree = await this.ensureTree();
    return this.listJsonFilesInFolder(tree.mcp_inbox);
  }

  async writeMcpInboxFile(fileName: string, jsonContent: string): Promise<void> {
    const tree = await this.ensureTree();
    const token = await this.getAccessToken();
    const boundary = 'financeos_mcp_boundary_v1';
    const metadata = JSON.stringify({
      name: fileName,
      mimeType: 'application/json',
      parents: [tree.mcp_inbox],
    });
    const body =
      `--${boundary}\r\n` +
      `Content-Type: application/json; charset=UTF-8\r\n\r\n` +
      `${metadata}\r\n` +
      `--${boundary}\r\n` +
      `Content-Type: application/json; charset=UTF-8\r\n\r\n` +
      `${jsonContent}\r\n` +
      `--${boundary}--`;

    const res = await fetch(
      'https://www.googleapis.com/upload/drive/v3/files?uploadType=multipart',
      {
        method: 'POST',
        headers: {
          Authorization: `Bearer ${token}`,
          'Content-Type': `multipart/related; boundary=${boundary}`,
        },
        body,
      }
    );
    if (!res.ok) {
      const txt = await res.text();
      throw new Error(`Drive upload mcp_inbox failed (${res.status}): ${txt}`);
    }
  }
}

/**
 * Combines `snapshots/latest_ledger.json` + `changelog/*` (HLC LWW) + unconsumed
 * `mcp_inbox/*` with crash-window deduplication so MCP reads are always fresh.
 */
export class ReadThroughLedgerReader {
  constructor(private readonly store: DriveStore) {}

  async loadState(): Promise<ReadThroughState> {
    const [baseSnap, changelogFiles, mcpFiles] = await Promise.all([
      this.store.readLatestSnapshot(),
      this.store.listChangelogFiles(),
      this.store.listMcpInboxFiles(),
    ]);

    const ops: DeltaOp[] = [];
    for (const file of changelogFiles) {
      try {
        ops.push(JSON.parse(file.content) as DeltaOp);
      } catch {
        // Ignore single corrupted changelog file cleanly
      }
    }

    const merged = mergeSnapshotWithOps(baseSnap, ops);
    const knownIdempotencyKeys = new Set<string>();
    const knownEntityIds = new Set<string>();

    const transactions: NormalizedTransaction[] = [];
    const pendingItems: NormalizedTransaction[] = [];
    const walletMap = new Map<string, string>();
    const categoryMap = new Map<string, string>();
    const budgets: NormalizedBudget[] = [];
    const stockConfigs: NormalizedStockConfig[] = [];
    const stockTrades: NormalizedStockTrade[] = [];
    const plugins: NormalizedPluginState[] = [];
    let assetPackPrefs: AssetPackPrefs = {
      activeIconPack: '',
      activeFontPack: '',
    };

    for (const rec of Object.values(merged.entities)) {
      const d = rec.data ?? {};
      const key = typeof d.idempotency_key === 'string' ? d.idempotency_key : null;
      const dedupe = typeof d.dedupe_hash === 'string' ? d.dedupe_hash : null;
      if (key) knownIdempotencyKeys.add(key);
      if (dedupe && rec.entity_type === 'pending_transaction') {
        knownIdempotencyKeys.add(dedupe);
      }
      knownEntityIds.add(rec.entity_id);

      if (rec.deleted) continue;

      switch (rec.entity_type) {
        case 'wallet': {
          const name = String(d.name ?? '').trim();
          if (name) walletMap.set(rec.entity_id, name);
          break;
        }
        case 'category': {
          const name = String(d.name ?? '').trim();
          if (name) categoryMap.set(rec.entity_id, name);
          break;
        }
        case 'budget': {
          budgets.push({
            id: rec.entity_id,
            name: String(d.name ?? 'Ngân sách'),
            limitMinor: Math.round(Number(d.amount_minor ?? 0)),
            startDate: String(d.start_date ?? ''),
            endDate: String(d.end_date ?? ''),
            walletFks: Array.isArray(d.wallet_fks)
              ? d.wallet_fks.map(String)
              : [],
            categoryFks: Array.isArray(d.category_fks)
              ? d.category_fks.map(String)
              : [],
            categoryFksExclude: Array.isArray(d.category_fks_exclude)
              ? d.category_fks_exclude.map(String)
              : [],
            income: d.income === true,
            archived: d.archived === true,
          });
          break;
        }
        case 'transaction': {
          const tx = normalizeLedgerRecord(rec.entity_id, d, 'confirmed', 'ledger');
          if (tx) {
            transactions.push(tx);
            if (!walletMap.has(tx.walletId)) {
              walletMap.set(
                tx.walletId,
                tx.walletId === '0' ? 'Ví chính VNĐ' : tx.walletId
              );
            }
            if (!categoryMap.has(tx.categoryId)) {
              categoryMap.set(
                tx.categoryId,
                FRIENDLY_CATEGORY_NAMES[tx.categoryId] ?? tx.categoryId
              );
            }
          }
          break;
        }
        case 'pending_transaction': {
          if (String(d.status ?? 'pending') !== 'pending') break;
          const p = normalizePendingRecord(rec.entity_id, d);
          if (p) {
            pendingItems.push(p);
            if (!walletMap.has(p.walletId)) {
              walletMap.set(
                p.walletId,
                p.walletId === '0' ? 'Ví chính VNĐ' : p.walletId
              );
            }
            if (!categoryMap.has(p.categoryId)) {
              categoryMap.set(
                p.categoryId,
                FRIENDLY_CATEGORY_NAMES[p.categoryId] ?? p.categoryId
              );
            }
          }
          break;
        }
        case 'wallet_stock_config': {
          stockConfigs.push({
            walletPk: String(d.wallet_pk ?? rec.entity_id),
            accountType: String(d.account_type ?? 'securities'),
            ...(d.broker_brand_id
              ? { brokerBrandId: String(d.broker_brand_id) }
              : {}),
            buyFeeRatePct: Number(d.buy_fee_rate_pct ?? 0.15),
            sellFeeRatePct: Number(d.sell_fee_rate_pct ?? 0.15),
            sellTaxRatePct: Number(d.sell_tax_rate_pct ?? 0.1),
            deleted: d.deleted === true,
          });
          break;
        }
        case 'stock_trade': {
          if (d.deleted === true) break;
          stockTrades.push({
            id: String(d.id ?? rec.entity_id),
            walletFk: String(d.wallet_fk ?? ''),
            symbol: String(d.symbol ?? '').toUpperCase(),
            side: String(d.side ?? 'buy').toLowerCase(),
            quantity: Math.round(Number(d.quantity ?? 0)),
            priceVnd: Math.round(Number(d.price_vnd ?? 0)),
            grossAmountVnd: Math.round(Number(d.gross_amount_vnd ?? 0)),
            feeVnd: Math.round(Number(d.fee_vnd ?? 0)),
            taxVnd: Math.round(Number(d.tax_vnd ?? 0)),
            executedAt: String(d.executed_at ?? ''),
            deleted: d.deleted === true,
          });
          break;
        }
        case 'installed_plugin': {
          plugins.push({
            id: String(d.plugin_id ?? rec.entity_id),
            name: String(d.name ?? rec.entity_id),
            version: String(d.active_version ?? ''),
            enabled: d.enabled !== false,
            state: String(d.install_state ?? 'active'),
            official: d.is_official_signed === true,
          });
          break;
        }
        case 'app_prefs': {
          if (rec.entity_id === 'asset_packs') {
            assetPackPrefs = {
              activeIconPack: String(d.active_icon_pack_id ?? ''),
              activeFontPack: String(d.active_font_pack_id ?? ''),
            };
          }
          break;
        }
      }
    }

    // Overlay unconsumed mcp_inbox payloads directly for true Read-Through freshness
    for (const file of mcpFiles) {
      let raw: Partial<McpInboxPayload>;
      try {
        raw = JSON.parse(file.content) as Partial<McpInboxPayload>;
      } catch {
        continue;
      }
      const key = String(raw.idempotency_key ?? '').trim();
      const entityId = String(raw.entity_id ?? (key ? `mcp_${key}` : file.id));
      if (
        (key && knownIdempotencyKeys.has(key)) ||
        knownEntityIds.has(entityId)
      ) {
        // Already ingested by Flutter into changelog/snapshot (crash-window dedupe)
        continue;
      }
      const amountMinor = Math.round(Number(raw.amount_minor ?? 0));
      if (amountMinor <= 0) continue;

      const mode = raw.mode === 'direct' ? 'direct' : 'pending';
      const direction =
        raw.direction === 'income' || raw.direction === 'transfer'
          ? raw.direction
          : 'expense';
      const isRefund = raw.is_refund === true;
      const isTransfer = direction === 'transfer';
      const isIncome = direction === 'income' || isRefund;
      const walletId = raw.wallet_id ? String(raw.wallet_id) : '0';
      const categoryId = raw.category_id
        ? String(raw.category_id)
        : isRefund
          ? 'refund'
          : 'other';

      if (!walletMap.has(walletId)) {
        walletMap.set(walletId, walletId === '0' ? 'Ví chính VNĐ' : walletId);
      }
      if (!categoryMap.has(categoryId)) {
        categoryMap.set(
          categoryId,
          FRIENDLY_CATEGORY_NAMES[categoryId] ?? categoryId
        );
      }

      const item: NormalizedTransaction = {
        id: entityId,
        title: String(raw.merchant_or_title ?? 'MCP Entry'),
        amountMinor,
        isIncome,
        isTransfer,
        isRefund,
        direction: isTransfer ? 'transfer' : isIncome ? 'income' : 'expense',
        walletId,
        categoryId,
        occurredAt: String(raw.occurred_at ?? raw.created_at ?? new Date().toISOString()),
        note: String(raw.note ?? ''),
        status: mode === 'direct' ? 'confirmed' : 'pending',
        source: 'mcp',
      };

      if (key) knownIdempotencyKeys.add(key);
      knownEntityIds.add(entityId);

      if (mode === 'direct') {
        transactions.push(item);
      } else {
        pendingItems.push(item);
      }
    }

    if (walletMap.size === 0) {
      walletMap.set('0', 'Ví chính VNĐ');
    }

    const wallets = [...walletMap.entries()]
      .map(([id, name]) => ({ id, name }))
      .sort((a, b) => a.name.localeCompare(b.name));
    const categories = [...categoryMap.entries()]
      .map(([id, name]) => ({ id, name }))
      .sort((a, b) => a.name.localeCompare(b.name));

    return {
      snapshot: merged,
      transactions,
      pendingItems,
      wallets,
      categories,
      budgets,
      stockConfigs,
      stockTrades,
      plugins,
      assetPackPrefs,
      knownIdempotencyKeys,
      knownEntityIds,
    };
  }
}

function normalizeLedgerRecord(
  id: string,
  d: Record<string, unknown>,
  status: 'confirmed' | 'pending',
  source: string
): NormalizedTransaction | null {
  const rawMinor = d.amount_minor != null
    ? Number(d.amount_minor)
    : d.amount != null
      ? Math.abs(Number(d.amount))
      : 0;
  const amountMinor = Math.round(Math.abs(rawMinor));
  if (amountMinor <= 0) return null;

  const exclude = Array.isArray(d.budget_fks_exclude)
    ? d.budget_fks_exclude.map(String)
    : [];
  const paired = d.paired_transaction_fk
    ? String(d.paired_transaction_fk).trim()
    : '';
  const directionStr = String(d.direction ?? 'expense');
  const isTransfer =
    paired.length > 0 ||
    directionStr === 'transfer' ||
    exclude.includes('transfer_excluded');
  const isIncome =
    directionStr === 'income' ||
    d.income === true ||
    (d.amount != null && Number(d.amount) > 0);
  const categoryId = String(d.category_fk ?? d.category_id ?? 'other');
  const note = String(d.note ?? '');
  const isRefund =
    !isTransfer &&
    isIncome &&
    (categoryId === 'refund' ||
      note.startsWith('[Hoàn tiền]') ||
      exclude.includes('refund_credit'));

  return {
    id,
    title: String(d.name ?? d.merchant_or_title ?? 'Giao dịch'),
    amountMinor,
    isIncome,
    isTransfer,
    isRefund,
    direction: isTransfer ? 'transfer' : isIncome ? 'income' : 'expense',
    walletId: String(d.wallet_fk ?? d.wallet_id ?? '0'),
    categoryId,
    occurredAt: String(
      d.occurred_at ?? d.date_created ?? new Date().toISOString()
    ),
    note,
    status,
    source,
  };
}

function normalizePendingRecord(
  id: string,
  d: Record<string, unknown>
): NormalizedTransaction | null {
  const amountMinor = Math.round(Number(d.amount_minor ?? 0));
  if (amountMinor < 0) return null;
  const directionStr = String(d.direction ?? 'expense');
  const paired = d.paired_pending_id ? String(d.paired_pending_id).trim() : '';
  const isTransfer = paired.length > 0 || directionStr === 'transfer';
  const isIncome = directionStr === 'income';
  const categoryId = String(d.suggested_category_id ?? 'other');
  const note = String(d.sanitized_snippet ?? '');
  const isRefund =
    !isTransfer &&
    isIncome &&
    (categoryId === 'refund' || note.startsWith('[Hoàn tiền]'));

  return {
    id,
    title: String(d.merchant_or_title ?? 'Pending'),
    amountMinor,
    isIncome,
    isTransfer,
    isRefund,
    direction: isTransfer ? 'transfer' : isIncome ? 'income' : 'expense',
    walletId: String(d.suggested_wallet_id ?? '0'),
    categoryId,
    occurredAt: String(d.occurred_at ?? d.created_at ?? new Date().toISOString()),
    note,
    status: 'pending',
    source: String(d.source ?? 'notification'),
  };
}
