import { createHash } from 'node:crypto';

import type {
  McpInboxPayload,
  NormalizedTransaction,
  ReadThroughState,
} from './types.js';

export type SummaryPeriod = 'day' | 'week' | 'month' | 'year' | 'all';

export function normalizeTitle(raw: string): string {
  return raw
    .toLowerCase()
    .replace(/\s+/g, ' ')
    .replace(
      /[^a-z0-9àáạảãâầấậẩẫăằắặẳẵèéẹẻẽêềếệểễìíịỉĩòóọỏõôồốộổỗơờớợởỡùúụủũưừứựửữỳýỵỷỹđ\s]/g,
      ''
    )
    .trim();
}

export function computeIdempotencyKey(params: {
  amountMinor: number;
  title: string;
  occurredAtIso: string;
  direction: string;
  mode: string;
}): string {
  const ms = Date.parse(params.occurredAtIso);
  const minuteBucket = Number.isFinite(ms) ? Math.floor(ms / 60_000) : 0;
  const payload = `${params.amountMinor}|${normalizeTitle(params.title)}|${minuteBucket}|${params.direction}|${params.mode}`;
  return createHash('sha256').update(payload).digest('hex').slice(0, 32);
}

/**
 * Prevents duplicate writes across retries within 60 seconds (including `:59` -> `:01` cross-minute retries).
 */
export function findRecentDuplicate(
  inboxItems: Partial<McpInboxPayload>[],
  params: {
    idempotencyKey: string;
    amountMinor: number;
    title: string;
    direction: string;
    mode: string;
    nowMs: number;
  }
): Partial<McpInboxPayload> | null {
  const normTarget = normalizeTitle(params.title);
  for (const item of inboxItems) {
    if (item.idempotency_key === params.idempotencyKey) {
      return item;
    }
    const createdMs = item.created_at ? Date.parse(item.created_at) : NaN;
    if (!Number.isFinite(createdMs)) continue;
    if (Math.abs(params.nowMs - createdMs) > 60_000) continue;

    if (
      Math.round(Number(item.amount_minor ?? 0)) === params.amountMinor &&
      normalizeTitle(String(item.merchant_or_title ?? '')) === normTarget &&
      String(item.direction ?? 'expense') === params.direction &&
      String(item.mode ?? 'pending') === params.mode
    ) {
      return item;
    }
  }
  return null;
}

export function resolvePeriodWindow(
  period: SummaryPeriod,
  now: Date,
  customFrom?: string,
  customTo?: string
): { fromMs: number; toMs: number; fromIso: string; toIso: string } {
  if (customFrom || customTo) {
    const f = customFrom ? Date.parse(customFrom) : 0;
    const t = customTo ? Date.parse(customTo) : Date.now() + 86_400_000;
    return {
      fromMs: Number.isFinite(f) ? f : 0,
      toMs: Number.isFinite(t) ? t : now.getTime(),
      fromIso: new Date(Number.isFinite(f) ? f : 0).toISOString(),
      toIso: new Date(Number.isFinite(t) ? t : now.getTime()).toISOString(),
    };
  }

  const y = now.getFullYear();
  const m = now.getMonth();
  const d = now.getDate();

  let start: Date;
  let end: Date;
  switch (period) {
    case 'day':
      start = new Date(y, m, d, 0, 0, 0, 0);
      end = new Date(y, m, d, 23, 59, 59, 999);
      break;
    case 'week': {
      const weekday = now.getDay() === 0 ? 7 : now.getDay(); // Mon=1..Sun=7
      start = new Date(y, m, d - (weekday - 1), 0, 0, 0, 0);
      end = new Date(
        start.getFullYear(),
        start.getMonth(),
        start.getDate() + 6,
        23,
        59,
        59,
        999
      );
      break;
    }
    case 'year':
      start = new Date(y, 0, 1, 0, 0, 0, 0);
      end = new Date(y, 11, 31, 23, 59, 59, 999);
      break;
    case 'all':
      start = new Date(0);
      end = new Date(y + 10, 11, 31, 23, 59, 59, 999);
      break;
    case 'month':
    default:
      start = new Date(y, m, 1, 0, 0, 0, 0);
      end = new Date(y, m + 1, 0, 23, 59, 59, 999);
      break;
  }

  return {
    fromMs: start.getTime(),
    toMs: end.getTime(),
    fromIso: start.toISOString(),
    toIso: end.toISOString(),
  };
}

export function summarizeSpending(
  state: ReadThroughState,
  opts: {
    period?: SummaryPeriod;
    walletId?: string;
    categoryId?: string;
    from?: string;
    to?: string;
  },
  now = new Date()
): Record<string, unknown> {
  const period: SummaryPeriod = opts.period ?? 'month';
  const window = resolvePeriodWindow(period, now, opts.from, opts.to);
  const catNames = new Map(state.categories.map((c) => [c.id, c.name]));

  let income = 0;
  let grossExpense = 0;
  let refund = 0;

  const catGross = new Map<string, number>();
  const catRefund = new Map<string, number>();

  for (const tx of state.transactions) {
    if (tx.isTransfer) continue;
    if (opts.walletId && tx.walletId !== opts.walletId) continue;
    if (opts.categoryId && tx.categoryId !== opts.categoryId) continue;
    const ms = Date.parse(tx.occurredAt);
    if (!Number.isFinite(ms) || ms < window.fromMs || ms > window.toMs) continue;

    if (tx.isRefund) {
      refund += tx.amountMinor;
      if (tx.categoryId && tx.categoryId !== 'refund') {
        catRefund.set(
          tx.categoryId,
          (catRefund.get(tx.categoryId) ?? 0) + tx.amountMinor
        );
      }
    } else if (tx.isIncome) {
      income += tx.amountMinor;
    } else {
      grossExpense += tx.amountMinor;
      catGross.set(
        tx.categoryId,
        (catGross.get(tx.categoryId) ?? 0) + tx.amountMinor
      );
    }
  }

  const expense = Math.max(0, grossExpense - refund);
  const net = income - expense;

  let pendingExpense = 0;
  let pendingCount = 0;
  for (const p of state.pendingItems) {
    if (p.isTransfer) continue;
    if (opts.walletId && p.walletId !== opts.walletId) continue;
    if (opts.categoryId && p.categoryId !== opts.categoryId) continue;
    const ms = Date.parse(p.occurredAt);
    if (!Number.isFinite(ms) || ms < window.fromMs || ms > window.toMs) continue;

    pendingCount++;
    if (!p.isIncome) {
      pendingExpense += p.amountMinor;
    }
  }

  const catEntries = [...catGross.entries()]
    .map(([catId, gross]) => ({
      cat: catId,
      name: (catNames.get(catId) ?? catId).slice(0, 24),
      amt: Math.max(0, gross - (catRefund.get(catId) ?? 0)),
    }))
    .filter((c) => c.amt > 0)
    .sort((a, b) => b.amt - a.amt);

  let topCategories = catEntries.slice(0, 8);
  if (catEntries.length > 8) {
    const otherAmt = catEntries
      .slice(8)
      .reduce((sum, item) => sum + item.amt, 0);
    if (otherAmt > 0) {
      topCategories.push({ cat: '_other', name: 'Khác (gộp)', amt: otherAmt });
    }
  }

  const payload: Record<string, unknown> = {
    period,
    from: window.fromIso.slice(0, 10),
    to: window.toIso.slice(0, 10),
    currency: 'VND',
    income,
    expense,
    refund,
    net,
    pending_expense: pendingExpense,
    pending_count: pendingCount,
    effective_expense: expense + pendingExpense,
    top_categories: topCategories,
  };

  // Enforce strict < 1.5 KB compact JSON guarantee for minimal LLM token consumption
  while (
    Buffer.byteLength(JSON.stringify(payload), 'utf8') >= 1500 &&
    topCategories.length > 0
  ) {
    topCategories = topCategories.slice(0, topCategories.length - 1);
    payload.top_categories = topCategories;
  }

  return payload;
}

export function queryTransactions(
  state: ReadThroughState,
  opts: {
    from?: string;
    to?: string;
    walletId?: string;
    categoryId?: string;
    direction?: 'expense' | 'income' | 'transfer';
    includePending?: boolean;
    limit?: number;
    offset?: number;
  }
): Record<string, unknown> {
  const pool: NormalizedTransaction[] = opts.includePending
    ? [...state.transactions, ...state.pendingItems]
    : [...state.transactions];

  const fromMs = opts.from ? Date.parse(opts.from) : Number.NEGATIVE_INFINITY;
  const toMs = opts.to ? Date.parse(opts.to) : Number.POSITIVE_INFINITY;

  const filtered = pool.filter((tx) => {
    if (opts.walletId && tx.walletId !== opts.walletId) return false;
    if (opts.categoryId && tx.categoryId !== opts.categoryId) return false;
    if (opts.direction && tx.direction !== opts.direction) return false;
    const ms = Date.parse(tx.occurredAt);
    if (Number.isFinite(fromMs) && ms < fromMs) return false;
    if (Number.isFinite(toMs) && ms > toMs) return false;
    return true;
  });

  filtered.sort((a, b) => Date.parse(b.occurredAt) - Date.parse(a.occurredAt));

  const limit = Math.min(50, Math.max(1, opts.limit ?? 20));
  const offset = Math.max(0, opts.offset ?? 0);
  const sliced = filtered.slice(offset, offset + limit);

  return {
    total_count: filtered.length,
    returned: sliced.length,
    offset,
    items: sliced.map((tx) => ({
      id: tx.id,
      t: tx.title.slice(0, 60),
      amt: tx.amountMinor,
      dir: tx.direction,
      cat: tx.categoryId,
      wal: tx.walletId,
      dt: tx.occurredAt.slice(0, 16),
      status: tx.status,
    })),
  };
}

export function listPendingSwipes(
  state: ReadThroughState,
  limit = 20
): Record<string, unknown> {
  const clamped = Math.min(50, Math.max(1, limit));
  const sorted = [...state.pendingItems].sort(
    (a, b) => Date.parse(b.occurredAt) - Date.parse(a.occurredAt)
  );
  const sliced = sorted.slice(0, clamped);
  return {
    total_pending: sorted.length,
    items: sliced.map((p) => ({
      id: p.id,
      src: p.source,
      t: p.title.slice(0, 60),
      amt: p.amountMinor,
      dir: p.direction,
      cat: p.categoryId,
      wal: p.walletId,
      dt: p.occurredAt.slice(0, 16),
    })),
  };
}

export function getWalletsAndCategories(
  state: ReadThroughState
): Record<string, unknown> {
  return {
    wallets: state.wallets.map((w) => ({ id: w.id, name: w.name })),
    categories: state.categories.map((c) => ({ id: c.id, name: c.name })),
  };
}

export function searchBudgets(
  state: ReadThroughState,
  opts: { query?: string; walletId?: string },
  now = new Date()
): Record<string, unknown> {
  const queryNorm = opts.query ? normalizeTitle(opts.query) : '';
  const anchorDayMs = Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate());
  const msPerDay = 86_400_000;

  const out: Array<Record<string, unknown>> = [];
  for (const b of state.budgets) {
    if (b.archived || b.income || b.limitMinor <= 0) continue;
    if (queryNorm && !normalizeTitle(b.name).includes(queryNorm)) continue;
    if (
      opts.walletId &&
      b.walletFks.length > 0 &&
      !b.walletFks.includes(opts.walletId)
    ) {
      continue;
    }

    const sDate = new Date(b.startDate);
    const eDate = new Date(b.endDate);
    const startMs = Date.UTC(sDate.getUTCFullYear(), sDate.getUTCMonth(), sDate.getUTCDate());
    const endDayMs = Date.UTC(eDate.getUTCFullYear(), eDate.getUTCMonth(), eDate.getUTCDate());
    const endInclusiveMs = endDayMs + msPerDay - 1;

    let gross = 0;
    let ref = 0;
    for (const tx of state.transactions) {
      if (tx.isTransfer) continue;
      if (tx.isIncome && !tx.isRefund) continue;
      if (opts.walletId && tx.walletId !== opts.walletId) continue;
      const ms = Date.parse(tx.occurredAt);
      if (!Number.isFinite(ms) || ms < startMs || ms > endInclusiveMs) continue;
      if (b.walletFks.length > 0 && !b.walletFks.includes(tx.walletId)) continue;
      if (b.categoryFks.length > 0 && !b.categoryFks.includes(tx.categoryId)) {
        continue;
      }
      if (b.categoryFksExclude.includes(tx.categoryId)) continue;

      if (tx.isRefund) {
        ref += tx.amountMinor;
      } else {
        gross += tx.amountMinor;
      }
    }

    const spent = Math.max(0, gross - ref);
    const remaining = Math.max(0, b.limitMinor - spent);
    const totalDays = Math.max(1, Math.round((endDayMs - startMs) / msPerDay) + 1);
    const rawElapsed = Math.round((anchorDayMs - startMs) / msPerDay) + 1;
    const elapsedDays = Math.min(totalDays, Math.max(1, rawElapsed));
    const daysLeft = Math.max(0, totalDays - elapsedDays);
    const burnRate = Math.round(spent / elapsedDays);
    const pct = Math.round((spent / b.limitMinor) * 100);

    out.push({
      id: b.id,
      name: b.name.slice(0, 48),
      limit: b.limitMinor,
      spent,
      remaining,
      pct,
      days_left: daysLeft,
      burn_rate: burnRate,
    });
  }

  return { budgets: out };
}

export function getStockPortfolio(
  state: ReadThroughState,
  opts: { walletId?: string; symbol?: string } = {}
): Record<string, unknown> {
  const targetSymbol = opts.symbol ? opts.symbol.trim().toUpperCase() : '';
  const activeWallets = new Set<string>();
  const trades = state.stockTrades
    .filter((t) => {
      if (t.deleted) return false;
      if (opts.walletId && t.walletFk !== opts.walletId) return false;
      if (targetSymbol && t.symbol !== targetSymbol) return false;
      return t.symbol.length > 0 && t.quantity > 0;
    })
    .sort((a, b) => Date.parse(a.executedAt) - Date.parse(b.executedAt));

  interface Pos {
    wallet_fk: string;
    symbol: string;
    quantity: number;
    cost_basis_vnd: number;
    total_fees_vnd: number;
    total_taxes_vnd: number;
    realized_pnl_vnd: number;
  }

  const byKey = new Map<string, Pos>();
  for (const t of trades) {
    activeWallets.add(t.walletFk);
    const key = `${t.walletFk}::${t.symbol}`;
    const pos = byKey.get(key) ?? {
      wallet_fk: t.walletFk,
      symbol: t.symbol,
      quantity: 0,
      cost_basis_vnd: 0,
      total_fees_vnd: 0,
      total_taxes_vnd: 0,
      realized_pnl_vnd: 0,
    };
    const gross =
      t.grossAmountVnd > 0 ? t.grossAmountVnd : t.quantity * t.priceVnd;
    pos.total_fees_vnd += t.feeVnd;
    pos.total_taxes_vnd += t.taxVnd;

    if (t.side === 'buy') {
      pos.quantity += t.quantity;
      pos.cost_basis_vnd += gross + t.feeVnd;
    } else if (t.side === 'sell') {
      const avgCost = pos.quantity > 0 ? pos.cost_basis_vnd / pos.quantity : 0;
      const soldQty = Math.min(t.quantity, pos.quantity);
      const removedCost = Math.round(avgCost * soldQty);
      const proceeds = gross - t.feeVnd - t.taxVnd;
      pos.realized_pnl_vnd += proceeds - removedCost;
      pos.quantity = Math.max(0, pos.quantity - soldQty);
      pos.cost_basis_vnd = Math.max(0, pos.cost_basis_vnd - removedCost);
    } else if (t.side === 'dividend_stock' || t.side === 'bonus') {
      pos.quantity += t.quantity;
    }
    byKey.set(key, pos);
  }

  const holdings = [...byKey.values()]
    .filter((p) => p.quantity > 0 || p.realized_pnl_vnd !== 0)
    .map((p) => ({
      wallet_fk: p.wallet_fk,
      symbol: p.symbol,
      quantity: p.quantity,
      avg_cost_vnd: p.quantity > 0 ? Math.round(p.cost_basis_vnd / p.quantity) : 0,
      cost_basis_vnd: Math.round(p.cost_basis_vnd),
      fees_vnd: p.total_fees_vnd,
      taxes_vnd: p.total_taxes_vnd,
      realized_pnl_vnd: Math.round(p.realized_pnl_vnd),
    }))
    .sort((a, b) => b.cost_basis_vnd - a.cost_basis_vnd);

  const totalCostVnd = holdings.reduce((sum, h) => sum + h.cost_basis_vnd, 0);
  const totalRealizedPnlVnd = holdings.reduce(
    (sum, h) => sum + h.realized_pnl_vnd,
    0
  );

  return {
    wallet_count: activeWallets.size,
    total_cost_vnd: totalCostVnd,
    total_realized_pnl_vnd: totalRealizedPnlVnd,
    holdings,
  };
}

export function listPluginsState(
  state: ReadThroughState
): Record<string, unknown> {
  return {
    active_icon_pack: state.assetPackPrefs.activeIconPack,
    active_font_pack: state.assetPackPrefs.activeFontPack,
    plugins: [...state.plugins]
      .sort((a, b) => a.name.localeCompare(b.name))
      .map((p) => ({
        id: p.id,
        name: p.name,
        version: p.version,
        enabled: p.enabled,
        state: p.state,
        official: p.official,
      })),
  };
}

export function auditSubscriptions(
  state: ReadThroughState,
  opts: { lookbackDays?: number } = {},
  now = new Date()
): Record<string, unknown> {
  const lookbackDays = Math.min(365, Math.max(30, opts.lookbackDays ?? 180));
  const cutoffMs = now.getTime() - lookbackDays * 86_400_000;

  const groups = new Map<string, { title: string; items: { ms: number; amt: number }[] }>();
  for (const tx of state.transactions) {
    if (tx.isTransfer || tx.isIncome || tx.isRefund) continue;
    const ms = Date.parse(tx.occurredAt);
    if (!Number.isFinite(ms) || ms < cutoffMs) continue;
    const key = normalizeTitle(tx.title).replace(/\b\d+\b/g, '').replace(/\s+/g, ' ').trim();
    if (key.length < 2) continue;
    const g = groups.get(key) ?? { title: tx.title, items: [] };
    g.items.push({ ms, amt: tx.amountMinor });
    groups.set(key, g);
  }

  const detected: Array<{
    name: string;
    cadence: 'weekly' | 'monthly';
    latest_vnd: number;
    monthly_vnd: number;
    annual_vnd: number;
    price_creep_pct?: number;
    count: number;
  }> = [];

  for (const g of groups.values()) {
    if (g.items.length < 2) continue;
    g.items.sort((a, b) => a.ms - b.ms);
    let weekly = 0;
    let monthly = 0;
    for (let i = 1; i < g.items.length; i++) {
      const days = (g.items[i].ms - g.items[i - 1].ms) / 86_400_000;
      if (days >= 6 && days <= 8) weekly++;
      else if (days >= 27 && days <= 33) monthly++;
    }
    if (weekly === 0 && monthly === 0) continue;
    const cadence = monthly >= weekly ? 'monthly' : 'weekly';
    const latest = g.items[g.items.length - 1].amt;
    const prev = g.items[g.items.length - 2].amt;
    const monthlyVnd = Math.round(cadence === 'weekly' ? latest * (52 / 12) : latest);
    const creepPct = prev > 0 ? Math.round(((latest - prev) / prev) * 1000) / 10 : 0;
    detected.push({
      name: g.title.slice(0, 28),
      cadence,
      latest_vnd: latest,
      monthly_vnd: monthlyVnd,
      annual_vnd: monthlyVnd * 12,
      ...(creepPct >= 10 ? { price_creep_pct: creepPct } : {}),
      count: g.items.length,
    });
  }

  detected.sort((a, b) => b.monthly_vnd - a.monthly_vnd);
  const totalMonthly = detected.reduce((s, d) => s + d.monthly_vnd, 0);
  let trimmed = detected.slice(0, 10);
  const payload: Record<string, unknown> = {
    lookback_days: lookbackDays,
    monthly_burn_vnd: totalMonthly,
    annual_burn_vnd: totalMonthly * 12,
    detected_count: detected.length,
    price_creep_count: detected.filter((d) => (d.price_creep_pct ?? 0) >= 10).length,
    subscriptions: trimmed,
  };
  while (
    Buffer.byteLength(JSON.stringify(payload), 'utf8') >= 1500 &&
    trimmed.length > 0
  ) {
    trimmed = trimmed.slice(0, trimmed.length - 1);
    payload.subscriptions = trimmed;
  }
  return payload;
}

export function exportAiContextMarkdown(
  state: ReadThroughState,
  opts: { days?: number; hideNotes?: boolean } = {},
  now = new Date()
): Record<string, unknown> {
  const days = Math.min(365, Math.max(7, opts.days ?? 30));
  const hideNotes = opts.hideNotes === true;
  const fromIso = new Date(now.getTime() - days * 86_400_000).toISOString();
  const summary = summarizeSpending(
    state,
    { period: 'all', from: fromIso, to: now.toISOString() },
    now
  );
  const subs = auditSubscriptions(state, { lookbackDays: Math.max(180, days) }, now);
  const lines = [
    `# EZWallet (${days}d)`,
    `In:${summary.income} Out:${summary.expense} Net:${summary.net} VND`,
    `Subs:${subs.detected_count} (${subs.monthly_burn_vnd}/mo)`,
    `Notes:${hideNotes ? 'hidden' : 'included'}`,
    '',
    '## Top Cats',
  ];
  const topCats = (summary.top_categories as Array<{ name: string; amt: number }>) ?? [];
  for (const c of topCats.slice(0, 6)) {
    lines.push(`- ${c.name}: ${c.amt}`);
  }
  lines.push('', '## Wallets');
  for (const w of state.wallets.slice(0, 6)) {
    lines.push(`- ${w.name.slice(0, 20)}`);
  }
  lines.push('', '## Recent');
  const cutoffMs = now.getTime() - days * 86_400_000;
  const recent = state.transactions
    .filter((t) => !t.isTransfer && Date.parse(t.occurredAt) >= cutoffMs)
    .sort((a, b) => Date.parse(b.occurredAt) - Date.parse(a.occurredAt))
    .slice(0, 12);
  for (const t of recent) {
    const sign = t.isIncome ? '+' : '-';
    const notePart = !hideNotes && t.note ? ` (${t.note.slice(0, 24)})` : '';
    const line = `- ${t.occurredAt.slice(5, 10)} ${t.title.slice(0, 20)} ${sign}${t.amountMinor}${notePart}`;
    if (Buffer.byteLength(lines.join('\n') + '\n' + line, 'utf8') > 1300) break;
    lines.push(line);
  }
  const markdown = lines.join('\n');
  return {
    days,
    notes_hidden: hideNotes,
    bytes: Buffer.byteLength(markdown, 'utf8'),
    markdown,
  };
}

interface CashFlowStoredEvent {
  id?: string;
  title?: string;
  amountMinor?: number;
  isIncome?: boolean;
  date?: string;
  note?: string;
  source?: string;
  recurrence?: string;
}

function toIsoDate(d: Date): string {
  const y = d.getUTCFullYear();
  const m = String(d.getUTCMonth() + 1).padStart(2, '0');
  const day = String(d.getUTCDate()).padStart(2, '0');
  return `${y}-${m}-${day}`;
}

function startOfUtcDay(d: Date): Date {
  return new Date(Date.UTC(d.getUTCFullYear(), d.getUTCMonth(), d.getUTCDate()));
}

/**
 * Projects daily balance across 7..90 days using confirmed ledger balance,
 * synced `ezwallet-core-cashflow` custom events (single & monthly), and
 * detected recurring monthly subscriptions.
 */
export function computeCashFlowForecast(
  state: ReadThroughState,
  params: { horizonDays?: number } = {},
  now = new Date()
): Record<string, unknown> {
  const horizonDays = Math.min(90, Math.max(7, Math.round(params.horizonDays ?? 30)));
  const start = startOfUtcDay(now);
  const startMs = start.getTime();
  const endMs = startMs + horizonDays * 86_400_000;

  let startingBalance = 0;
  for (const tx of state.transactions) {
    if (tx.isTransfer || tx.status !== 'confirmed') continue;
    startingBalance += tx.isIncome ? tx.amountMinor : -tx.amountMinor;
  }

  const upcoming: Array<{
    date: string;
    title: string;
    amount_minor: number;
    direction: 'income' | 'expense';
    source: string;
    sortMs: number;
  }> = [];

  // 1) Custom events synced via plugin_storage (`ezwallet-core-cashflow` / `ev:*`)
  for (const entry of state.pluginStorage) {
    if (
      entry.pluginId !== 'ezwallet-core-cashflow' ||
      !entry.storageKey.startsWith('ev:')
    ) {
      continue;
    }
    let ev: CashFlowStoredEvent;
    try {
      ev = JSON.parse(entry.valueJson) as CashFlowStoredEvent;
    } catch {
      continue;
    }
    const title = String(ev.title ?? '').trim();
    const amountMinor = Math.round(Math.abs(Number(ev.amountMinor ?? 0)));
    if (!title || amountMinor <= 0 || !ev.date) continue;

    const parsed = new Date(ev.date);
    if (Number.isNaN(parsed.getTime())) continue;
    const isIncome = ev.isIncome === true;
    const recurrence = ev.recurrence === 'monthly' ? 'monthly' : 'none';

    if (recurrence === 'monthly') {
      const dom = parsed.getUTCDate();
      for (let mOffset = -1; mOffset <= 4; mOffset++) {
        const y = start.getUTCFullYear();
        const m = start.getUTCMonth() + mOffset;
        const maxDay = new Date(Date.UTC(y, m + 1, 0)).getUTCDate();
        const occ = new Date(Date.UTC(y, m, Math.min(dom, maxDay)));
        const occMs = occ.getTime();
        if (occMs >= startMs && occMs <= endMs) {
          upcoming.push({
            date: toIsoDate(occ),
            title: title.slice(0, 40),
            amount_minor: amountMinor,
            direction: isIncome ? 'income' : 'expense',
            source: ev.source === 'ics' ? 'ics_monthly' : 'custom_monthly',
            sortMs: occMs,
          });
        }
      }
    } else {
      const occ = startOfUtcDay(parsed);
      const occMs = occ.getTime();
      if (occMs >= startMs && occMs <= endMs) {
        upcoming.push({
          date: toIsoDate(occ),
          title: title.slice(0, 40),
          amount_minor: amountMinor,
          direction: isIncome ? 'income' : 'expense',
          source: ev.source === 'ics' ? 'ics' : 'custom',
          sortMs: occMs,
        });
      }
    }
  }

  // 2) Recurring monthly subscriptions detected from history (not already duplicated)
  const subsAudit = auditSubscriptions(state, { lookbackDays: 180 }, now);
  const subsList = (subsAudit.subscriptions as Array<{
    name: string;
    cadence: string;
    latest_vnd: number;
  }>) ?? [];
  const existingTitles = new Set(upcoming.map((u) => normalizeTitle(u.title)));
  const lastTxByNormTitle = new Map<string, number>();
  for (const tx of state.transactions) {
    if (tx.isTransfer || tx.isIncome) continue;
    const norm = normalizeTitle(tx.title).slice(0, 28);
    const ms = Date.parse(tx.occurredAt);
    if (!Number.isFinite(ms)) continue;
    const prev = lastTxByNormTitle.get(norm) ?? 0;
    if (ms > prev) lastTxByNormTitle.set(norm, ms);
  }

  for (const sub of subsList) {
    if (sub.cadence !== 'monthly') continue;
    const norm = normalizeTitle(sub.name);
    if (existingTitles.has(norm)) continue;
    const lastMs = lastTxByNormTitle.get(norm);
    if (!lastMs) continue;
    const lastDate = startOfUtcDay(new Date(lastMs));
    let next = new Date(
      Date.UTC(lastDate.getUTCFullYear(), lastDate.getUTCMonth() + 1, lastDate.getUTCDate())
    );
    let safety = 0;
    while (next.getTime() < startMs && safety < 12) {
      next = new Date(
        Date.UTC(next.getUTCFullYear(), next.getUTCMonth() + 1, next.getUTCDate())
      );
      safety++;
    }
    while (next.getTime() <= endMs && safety < 24) {
      upcoming.push({
        date: toIsoDate(next),
        title: sub.name.slice(0, 40),
        amount_minor: Math.round(sub.latest_vnd),
        direction: 'expense',
        source: 'subscription',
        sortMs: next.getTime(),
      });
      next = new Date(
        Date.UTC(next.getUTCFullYear(), next.getUTCMonth() + 1, next.getUTCDate())
      );
      safety++;
    }
  }

  upcoming.sort((a, b) => a.sortMs - b.sortMs || a.title.localeCompare(b.title));

  let runningBalance = startingBalance;
  let totalInflow = 0;
  let totalOutflow = 0;
  let lowestBalance = startingBalance;
  let firstDeficitDate: string | null = null;

  for (const item of upcoming) {
    if (item.direction === 'income') {
      totalInflow += item.amount_minor;
      runningBalance += item.amount_minor;
    } else {
      totalOutflow += item.amount_minor;
      runningBalance -= item.amount_minor;
    }
    if (runningBalance < lowestBalance) lowestBalance = runningBalance;
    if (runningBalance < 0 && firstDeficitDate === null) {
      firstDeficitDate = item.date;
    }
  }

  return {
    horizon_days: horizonDays,
    starting_balance: startingBalance,
    total_inflow: totalInflow,
    total_outflow: totalOutflow,
    ending_balance: runningBalance,
    lowest_balance: lowestBalance,
    has_deficit: firstDeficitDate !== null || runningBalance < 0,
    first_deficit_date: firstDeficitDate,
    upcoming_count: upcoming.length,
    upcoming_items: upcoming.slice(0, 25).map(({ sortMs: _, ...rest }) => rest),
  };
}

/**
 * Summarizes tax & deduction tagged transactions synced via `plugin_storage`
 * (`ezwallet-core-tax` / `tx:<transactionPk>`).
 */
export function summarizeTaxDeductions(
  state: ReadThroughState,
  params: { year?: number; quarter?: number; estimatedPitRate?: number } = {},
  now = new Date()
): Record<string, unknown> {
  const targetYear = params.year ?? now.getUTCFullYear();
  const quarter =
    params.quarter != null && params.quarter >= 1 && params.quarter <= 4
      ? params.quarter
      : null;
  const pitRate =
    params.estimatedPitRate != null
      ? Math.min(0.5, Math.max(0, params.estimatedPitRate))
      : 0.1;

  const tagMap = new Map<string, string>();
  for (const entry of state.pluginStorage) {
    if (
      entry.pluginId !== 'ezwallet-core-tax' ||
      !entry.storageKey.startsWith('tx:')
    ) {
      continue;
    }
    const txPk = entry.storageKey.slice(3).trim();
    const rawTag = entry.valueJson.trim().toLowerCase().replace(/^"|"$/g, '');
    if (
      txPk &&
      (rawTag === 'tax_deductible' ||
        rawTag === 'company_reimbursable' ||
        rawTag === 'business_expense')
    ) {
      tagMap.set(txPk, rawTag);
    }
  }

  const catNames = new Map(state.categories.map((c) => [c.id, c.name]));
  let totalDeductible = 0;
  let totalReimbursable = 0;
  let totalBusiness = 0;
  const items: Array<{
    date: string;
    title: string;
    category: string;
    tag: string;
    amount_minor: number;
  }> = [];

  for (const tx of state.transactions) {
    const tag = tagMap.get(tx.id);
    if (!tag) continue;
    const d = new Date(tx.occurredAt);
    if (Number.isNaN(d.getTime()) || d.getUTCFullYear() !== targetYear) continue;
    if (quarter !== null) {
      const q = Math.floor(d.getUTCMonth() / 3) + 1;
      if (q !== quarter) continue;
    }
    const amt = Math.round(Math.abs(tx.amountMinor));
    if (tag === 'tax_deductible') totalDeductible += amt;
    else if (tag === 'company_reimbursable') totalReimbursable += amt;
    else if (tag === 'business_expense') totalBusiness += amt;

    items.push({
      date: toIsoDate(d),
      title: tx.title.slice(0, 40),
      category: catNames.get(tx.categoryId) ?? tx.categoryId,
      tag,
      amount_minor: amt,
    });
  }

  items.sort((a, b) => b.date.localeCompare(a.date));
  const grandTotal = totalDeductible + totalReimbursable + totalBusiness;
  const estimatedPitSavings = Math.round((totalDeductible + totalBusiness) * pitRate);

  return {
    year: targetYear,
    quarter,
    total_deductible: totalDeductible,
    total_reimbursable: totalReimbursable,
    total_business: totalBusiness,
    grand_total: grandTotal,
    estimated_pit_rate: pitRate,
    estimated_pit_savings: estimatedPitSavings,
    count: items.length,
    items: items.slice(0, 30),
  };
}
