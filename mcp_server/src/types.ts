export interface DeltaOp {
  op_id: string;
  device_id: string;
  entity_type: string;
  entity_id: string;
  op_type: 'upsert' | 'delete';
  payload: Record<string, unknown>;
  hlc_timestamp: string;
}

export interface SyncEntityRecord {
  entity_type: string;
  entity_id: string;
  hlc_timestamp: string;
  op_id: string;
  deleted: boolean;
  data: Record<string, unknown>;
}

export interface LedgerSnapshot {
  version: number;
  compacted_at: string;
  last_hlc: string;
  entities: Record<string, SyncEntityRecord>;
}

export interface DriveFile {
  id: string;
  name: string;
  modifiedTime: string;
  content: string;
}

export interface McpInboxPayload {
  idempotency_key: string;
  entity_id: string;
  mode: 'pending' | 'direct';
  merchant_or_title: string;
  amount_minor: number;
  direction: 'expense' | 'income' | 'transfer';
  wallet_id?: string;
  category_id?: string;
  occurred_at: string;
  created_at: string;
  note?: string;
  is_refund?: boolean;
}

export interface DriveStore {
  readLatestSnapshot(): Promise<LedgerSnapshot | null>;
  listChangelogFiles(): Promise<DriveFile[]>;
  listMcpInboxFiles(): Promise<DriveFile[]>;
  writeMcpInboxFile(fileName: string, jsonContent: string): Promise<void>;
}

export interface NormalizedTransaction {
  id: string;
  title: string;
  amountMinor: number;
  isIncome: boolean;
  isTransfer: boolean;
  isRefund: boolean;
  direction: 'expense' | 'income' | 'transfer';
  walletId: string;
  categoryId: string;
  occurredAt: string;
  note: string;
  status: 'confirmed' | 'pending';
  source: string;
}

export interface NormalizedBudget {
  id: string;
  name: string;
  limitMinor: number;
  startDate: string;
  endDate: string;
  walletFks: string[];
  categoryFks: string[];
  categoryFksExclude: string[];
  income: boolean;
  archived: boolean;
}

export interface NormalizedStockConfig {
  walletPk: string;
  accountType: string;
  brokerBrandId?: string;
  buyFeeRatePct: number;
  sellFeeRatePct: number;
  sellTaxRatePct: number;
  deleted: boolean;
}

export interface NormalizedStockTrade {
  id: string;
  walletFk: string;
  symbol: string;
  side: string;
  quantity: number;
  priceVnd: number;
  grossAmountVnd: number;
  feeVnd: number;
  taxVnd: number;
  executedAt: string;
  deleted: boolean;
}

export interface NormalizedPluginState {
  id: string;
  name: string;
  version: string;
  enabled: boolean;
  state: string;
  official: boolean;
}

export interface AssetPackPrefs {
  activeIconPack: string;
  activeFontPack: string;
}

export interface NormalizedPluginStorageEntry {
  pluginId: string;
  storageKey: string;
  valueJson: string;
}

export interface ReadThroughState {
  snapshot: LedgerSnapshot;
  transactions: NormalizedTransaction[];
  pendingItems: NormalizedTransaction[];
  wallets: Array<{ id: string; name: string }>;
  categories: Array<{ id: string; name: string }>;
  budgets: NormalizedBudget[];
  stockConfigs: NormalizedStockConfig[];
  stockTrades: NormalizedStockTrade[];
  plugins: NormalizedPluginState[];
  pluginStorage: NormalizedPluginStorageEntry[];
  assetPackPrefs: AssetPackPrefs;
  knownIdempotencyKeys: Set<string>;
  knownEntityIds: Set<string>;
}
