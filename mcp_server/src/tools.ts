import type { McpServer } from '@modelcontextprotocol/sdk/server/mcp.js';
import { z } from 'zod';

import {
  auditSubscriptions,
  computeCashFlowForecast,
  computeIdempotencyKey,
  exportAiContextMarkdown,
  findRecentDuplicate,
  getStockPortfolio,
  getWalletsAndCategories,
  listPendingSwipes,
  listPluginsState,
  queryTransactions,
  searchBudgets,
  summarizeSpending,
  summarizeTaxDeductions,
  type SummaryPeriod,
} from './aggregator.js';
import { ReadThroughLedgerReader } from './driveCore.js';
import type { DriveStore, McpInboxPayload } from './types.js';

export const AddExpenseShape = {
  title: z.string().trim().min(1).max(120),
  amount_minor: z.number().int().positive().max(1_000_000_000_000),
  direction: z.enum(['expense', 'income', 'transfer']).optional().default('expense'),
  mode: z.enum(['pending', 'direct']).optional().default('pending'),
  wallet_id: z.string().trim().min(1).max(80).optional(),
  category_id: z.string().trim().min(1).max(80).optional(),
  occurred_at: z.string().datetime({ offset: true }).optional(),
  note: z.string().max(300).optional(),
  is_refund: z.boolean().optional().default(false),
};

export const QueryTransactionsShape = {
  from: z.string().optional(),
  to: z.string().optional(),
  wallet_id: z.string().optional(),
  category_id: z.string().optional(),
  direction: z.enum(['expense', 'income', 'transfer']).optional(),
  include_pending: z.boolean().optional().default(false),
  limit: z.number().int().min(1).max(50).optional().default(20),
  offset: z.number().int().min(0).optional().default(0),
};

export const GetSpendingSummaryShape = {
  period: z.enum(['day', 'week', 'month', 'year', 'all']).optional().default('month'),
  wallet_id: z.string().optional(),
  category_id: z.string().optional(),
  from: z.string().optional(),
  to: z.string().optional(),
};

export const ListPendingSwipesShape = {
  limit: z.number().int().min(1).max(50).optional().default(20),
};

export const GetWalletsAndCategoriesShape = {};

export const SearchBudgetsShape = {
  query: z.string().max(80).optional(),
  wallet_id: z.string().optional(),
};

export const GetStockPortfolioShape = {
  wallet_id: z.string().optional(),
  symbol: z.string().max(20).optional(),
};

export const ListPluginsStateShape = {};

export const GetSubscriptionsAuditShape = {
  lookback_days: z.number().int().min(30).max(365).optional().default(180),
};

export const ExportAiContextMarkdownShape = {
  days: z.number().int().min(7).max(365).optional().default(30),
  hide_notes: z.boolean().optional().default(false),
};

export const GetCashflowForecastShape = {
  horizon_days: z.number().int().min(7).max(90).optional().default(30),
};

export const GetTaxDeductionSummaryShape = {
  year: z.number().int().min(2000).max(2100).optional(),
  quarter: z.number().int().min(1).max(4).optional(),
  estimated_pit_rate: z.number().min(0).max(0.5).optional().default(0.1),
};

export const AddExpenseSchema = z.object(AddExpenseShape);
export const QueryTransactionsSchema = z.object(QueryTransactionsShape);
export const GetSpendingSummarySchema = z.object(GetSpendingSummaryShape);
export const ListPendingSwipesSchema = z.object(ListPendingSwipesShape);
export const GetWalletsAndCategoriesSchema = z.object(GetWalletsAndCategoriesShape);
export const SearchBudgetsSchema = z.object(SearchBudgetsShape);
export const GetStockPortfolioSchema = z.object(GetStockPortfolioShape);
export const ListPluginsStateSchema = z.object(ListPluginsStateShape);
export const GetSubscriptionsAuditSchema = z.object(GetSubscriptionsAuditShape);
export const ExportAiContextMarkdownSchema = z.object(ExportAiContextMarkdownShape);
export const GetCashflowForecastSchema = z.object(GetCashflowForecastShape);
export const GetTaxDeductionSummarySchema = z.object(GetTaxDeductionSummaryShape);

export interface FinanceToolHandlers {
  add_expense(rawArgs: unknown): Promise<Record<string, unknown>>;
  query_transactions(rawArgs: unknown): Promise<Record<string, unknown>>;
  get_spending_summary(rawArgs: unknown): Promise<Record<string, unknown>>;
  list_pending_swipes(rawArgs: unknown): Promise<Record<string, unknown>>;
  get_wallets_and_categories(rawArgs: unknown): Promise<Record<string, unknown>>;
  search_budgets(rawArgs: unknown): Promise<Record<string, unknown>>;
  get_stock_portfolio(rawArgs?: unknown): Promise<Record<string, unknown>>;
  list_plugins_state(rawArgs?: unknown): Promise<Record<string, unknown>>;
  get_subscriptions_audit(rawArgs?: unknown): Promise<Record<string, unknown>>;
  export_ai_context_markdown(rawArgs?: unknown): Promise<Record<string, unknown>>;
  get_cashflow_forecast(rawArgs?: unknown): Promise<Record<string, unknown>>;
  get_tax_deduction_summary(rawArgs?: unknown): Promise<Record<string, unknown>>;
}

export function createFinanceTools(
  store: DriveStore,
  nowFn: () => Date = () => new Date()
): FinanceToolHandlers {
  const reader = new ReadThroughLedgerReader(store);

  return {
    async add_expense(rawArgs: unknown) {
      const input = AddExpenseSchema.parse(rawArgs);
      const now = nowFn();
      const occurredAtIso = input.occurred_at ?? now.toISOString();
      const idempotencyKey = computeIdempotencyKey({
        amountMinor: input.amount_minor,
        title: input.title,
        occurredAtIso,
        direction: input.direction,
        mode: input.mode,
      });
      const entityId = `mcp_${idempotencyKey}`;

      // 1. Check existing mcp_inbox files for exact key OR 60s cross-minute duplicate
      const inboxFiles = await store.listMcpInboxFiles();
      const existingInbox: Partial<McpInboxPayload>[] = [];
      for (const f of inboxFiles) {
        try {
          existingInbox.push(JSON.parse(f.content) as Partial<McpInboxPayload>);
        } catch {
          // Ignore malformed external entry
        }
      }

      const recentDup = findRecentDuplicate(existingInbox, {
        idempotencyKey,
        amountMinor: input.amount_minor,
        title: input.title,
        direction: input.direction,
        mode: input.mode,
        nowMs: now.getTime(),
      });
      if (recentDup) {
        return {
          status: 'duplicate',
          idempotency_key: recentDup.idempotency_key ?? idempotencyKey,
          entity_id: recentDup.entity_id ?? entityId,
          mode: recentDup.mode ?? input.mode,
        };
      }

      // 2. Also check already synced snapshot + changelog for prior consumption
      const state = await reader.loadState();
      if (
        state.knownIdempotencyKeys.has(idempotencyKey) ||
        state.knownEntityIds.has(entityId)
      ) {
        return {
          status: 'duplicate',
          idempotency_key: idempotencyKey,
          entity_id: entityId,
          mode: input.mode,
        };
      }

      const payload: McpInboxPayload = {
        idempotency_key: idempotencyKey,
        entity_id: entityId,
        mode: input.mode,
        merchant_or_title: input.title,
        amount_minor: input.amount_minor,
        direction: input.direction,
        ...(input.wallet_id ? { wallet_id: input.wallet_id } : {}),
        ...(input.category_id ? { category_id: input.category_id } : {}),
        occurred_at: occurredAtIso,
        created_at: now.toISOString(),
        ...(input.note ? { note: input.note } : {}),
        ...(input.is_refund ? { is_refund: true } : {}),
      };

      await store.writeMcpInboxFile(
        `${idempotencyKey}.json`,
        JSON.stringify(payload)
      );

      return {
        status: 'queued',
        idempotency_key: idempotencyKey,
        entity_id: entityId,
        mode: input.mode,
        amount_minor: input.amount_minor,
      };
    },

    async query_transactions(rawArgs: unknown) {
      const input = QueryTransactionsSchema.parse(rawArgs ?? {});
      const state = await reader.loadState();
      return queryTransactions(state, {
        from: input.from,
        to: input.to,
        walletId: input.wallet_id,
        categoryId: input.category_id,
        direction: input.direction,
        includePending: input.include_pending,
        limit: input.limit,
        offset: input.offset,
      });
    },

    async get_spending_summary(rawArgs: unknown) {
      const input = GetSpendingSummarySchema.parse(rawArgs ?? {});
      const state = await reader.loadState();
      return summarizeSpending(
        state,
        {
          period: input.period as SummaryPeriod,
          walletId: input.wallet_id,
          categoryId: input.category_id,
          from: input.from,
          to: input.to,
        },
        nowFn()
      );
    },

    async list_pending_swipes(rawArgs: unknown) {
      const input = ListPendingSwipesSchema.parse(rawArgs ?? {});
      const state = await reader.loadState();
      return listPendingSwipes(state, input.limit);
    },

    async get_wallets_and_categories(rawArgs: unknown) {
      GetWalletsAndCategoriesSchema.parse(rawArgs ?? {});
      const state = await reader.loadState();
      return getWalletsAndCategories(state);
    },

    async search_budgets(rawArgs: unknown) {
      const input = SearchBudgetsSchema.parse(rawArgs ?? {});
      const state = await reader.loadState();
      return searchBudgets(
        state,
        { query: input.query, walletId: input.wallet_id },
        nowFn()
      );
    },

    async get_stock_portfolio(rawArgs: unknown = {}) {
      const input = GetStockPortfolioSchema.parse(rawArgs ?? {});
      const state = await reader.loadState();
      return getStockPortfolio(state, {
        walletId: input.wallet_id,
        symbol: input.symbol,
      });
    },

    async list_plugins_state(rawArgs: unknown = {}) {
      ListPluginsStateSchema.parse(rawArgs ?? {});
      const state = await reader.loadState();
      return listPluginsState(state);
    },

    async get_subscriptions_audit(rawArgs: unknown = {}) {
      const input = GetSubscriptionsAuditSchema.parse(rawArgs ?? {});
      const state = await reader.loadState();
      return auditSubscriptions(state, { lookbackDays: input.lookback_days }, nowFn());
    },

    async export_ai_context_markdown(rawArgs: unknown = {}) {
      const input = ExportAiContextMarkdownSchema.parse(rawArgs ?? {});
      const state = await reader.loadState();
      return exportAiContextMarkdown(
        state,
        { days: input.days, hideNotes: input.hide_notes },
        nowFn()
      );
    },

    async get_cashflow_forecast(rawArgs: unknown = {}) {
      const input = GetCashflowForecastSchema.parse(rawArgs ?? {});
      const state = await reader.loadState();
      return computeCashFlowForecast(
        state,
        { horizonDays: input.horizon_days },
        nowFn()
      );
    },

    async get_tax_deduction_summary(rawArgs: unknown = {}) {
      const input = GetTaxDeductionSummarySchema.parse(rawArgs ?? {});
      const state = await reader.loadState();
      return summarizeTaxDeductions(
        state,
        {
          year: input.year,
          quarter: input.quarter,
          estimatedPitRate: input.estimated_pit_rate,
        },
        nowFn()
      );
    },
  };
}

function asCompactTextResult(data: Record<string, unknown>) {
  return {
    content: [{ type: 'text' as const, text: JSON.stringify(data) }],
  };
}

export function registerFinanceTools(
  server: McpServer,
  store: DriveStore,
  nowFn: () => Date = () => new Date()
): void {
  const handlers = createFinanceTools(store, nowFn);

  server.registerTool(
    'add_expense',
    {
      description:
        'Add a VND expense/income entry via Drive mcp_inbox (defaults to pending swipe review; idempotent within 60s).',
      inputSchema: AddExpenseSchema,
    },
    async (args) => asCompactTextResult(await handlers.add_expense(args))
  );

  server.registerTool(
    'query_transactions',
    {
      description:
        'Query ledger transactions (max 50, default 20) excluding internal transfers unless filtered.',
      inputSchema: QueryTransactionsSchema,
    },
    async (args) => asCompactTextResult(await handlers.query_transactions(args))
  );

  server.registerTool(
    'get_spending_summary',
    {
      description:
        'Get compact (<1.5KB JSON) accounting-correct spending summary computed server-side across snapshot + changelog + mcp_inbox.',
      inputSchema: GetSpendingSummarySchema,
    },
    async (args) =>
      asCompactTextResult(await handlers.get_spending_summary(args))
  );

  server.registerTool(
    'list_pending_swipes',
    {
      description:
        'List pending items waiting in Tinder swipe inbox across Drive and mcp_inbox.',
      inputSchema: ListPendingSwipesSchema,
    },
    async (args) =>
      asCompactTextResult(await handlers.list_pending_swipes(args))
  );

  server.registerTool(
    'get_wallets_and_categories',
    {
      description:
        'List compact {id, name} pairs for all wallets and categories.',
      inputSchema: GetWalletsAndCategoriesSchema,
    },
    async (args) =>
      asCompactTextResult(await handlers.get_wallets_and_categories(args))
  );

  server.registerTool(
    'search_budgets',
    {
      description:
        'Search active expense budgets with remaining VND, % used, remaining days and daily burn rate.',
      inputSchema: SearchBudgetsSchema,
    },
    async (args) => asCompactTextResult(await handlers.search_budgets(args))
  );

  server.registerTool(
    'get_stock_portfolio',
    {
      description:
        'Compute securities holdings, weighted average cost basis (VND), fees/taxes, and realized P&L from synced stock trades.',
      inputSchema: GetStockPortfolioSchema,
    },
    async (args) =>
      asCompactTextResult(await handlers.get_stock_portfolio(args))
  );

  server.registerTool(
    'list_plugins_state',
    {
      description:
        'List installed EZWallet plugins and active icon/font pack plugin IDs.',
      inputSchema: ListPluginsStateSchema,
    },
    async (args) =>
      asCompactTextResult(await handlers.list_plugins_state(args))
  );

  server.registerTool(
    'get_subscriptions_audit',
    {
      description:
        'Audit recurring subscriptions (cadence, monthly/annualized burn, >=10% price creep) in compact <1.5KB JSON.',
      inputSchema: GetSubscriptionsAuditSchema,
    },
    async (args) =>
      asCompactTextResult(await handlers.get_subscriptions_audit(args))
  );

  server.registerTool(
    'export_ai_context_markdown',
    {
      description:
        'Export a compact (<1.5KB) Markdown AI context pack with summary, wallets, categories, subscriptions, and recent transactions.',
      inputSchema: ExportAiContextMarkdownSchema,
    },
    async (args) =>
      asCompactTextResult(await handlers.export_ai_context_markdown(args))
  );

  server.registerTool(
    'get_cashflow_forecast',
    {
      description:
        'Project 7-90 day cash flow balance from confirmed transactions, synced custom events, and recurring subscriptions with deficit detection.',
      inputSchema: GetCashflowForecastSchema,
    },
    async (args) =>
      asCompactTextResult(await handlers.get_cashflow_forecast(args))
  );

  server.registerTool(
    'get_tax_deduction_summary',
    {
      description:
        'Summarize transactions tagged as tax_deductible, company_reimbursable, or business_expense for a year/quarter with estimated PIT savings.',
      inputSchema: GetTaxDeductionSummarySchema,
    },
    async (args) =>
      asCompactTextResult(await handlers.get_tax_deduction_summary(args))
  );
}
