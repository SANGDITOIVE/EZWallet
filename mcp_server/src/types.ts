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

export interface ReadThroughState {
  snapshot: LedgerSnapshot;
  transactions: NormalizedTransaction[];
  pendingItems: NormalizedTransaction[];
  wallets: Array<{ id: string; name: string }>;
  categories: Array<{ id: string; name: string }>;
  budgets: NormalizedBudget[];
  knownIdempotencyKeys: Set<string>;
  knownEntityIds: Set<string>;
}
