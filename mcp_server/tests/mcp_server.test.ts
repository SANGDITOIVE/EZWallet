import assert from 'node:assert/strict';
import fs from 'node:fs';
import os from 'node:os';
import path from 'node:path';
import test from 'node:test';

import {
  resolveDriveConfigFromEnvOrFile,
  saveMcpCredentials,
} from '../src/config.js';
import { InMemoryDriveStore, ReadThroughLedgerReader } from '../src/driveClient.js';
import { createFinanceTools } from '../src/tools.js';

test('Read-through add_expense (pending + direct) immediately reflects in get_spending_summary', async () => {
  const store = new InMemoryDriveStore();
  let fakeNow = new Date('2026-12-17T10:00:00.000Z');
  const tools = createFinanceTools(store, () => fakeNow);

  // Default mode='pending' updates pending_expense & effective_expense while confirmed expense stays 0
  const pendingRes = await tools.add_expense({
    title: 'Bún bò Huế',
    amount_minor: 65000,
    category_id: 'food',
    wallet_id: '0',
  });
  assert.equal(pendingRes.status, 'queued');
  assert.equal(pendingRes.mode, 'pending');

  const summary1 = await tools.get_spending_summary({ period: 'month' });
  assert.equal(summary1.expense, 0);
  assert.equal(summary1.pending_expense, 65000);
  assert.equal(summary1.pending_count, 1);
  assert.equal(summary1.effective_expense, 65000);

  // mode='direct' updates confirmed expense immediately without waiting for app open
  fakeNow = new Date('2026-12-17T10:05:00.000Z');
  const directRes = await tools.add_expense({
    title: 'Highlands Coffee',
    amount_minor: 55000,
    mode: 'direct',
    category_id: 'coffee',
    wallet_id: '0',
  });
  assert.equal(directRes.status, 'queued');
  assert.equal(directRes.mode, 'direct');

  const summary2 = await tools.get_spending_summary({ period: 'month' });
  assert.equal(summary2.expense, 55000);
  assert.equal(summary2.pending_expense, 65000);
  assert.equal(summary2.effective_expense, 120000);
});

test('Idempotency prevents duplicate writes within 60s even across a minute boundary', async () => {
  const store = new InMemoryDriveStore();
  let fakeNow = new Date('2026-12-17T10:00:59.500Z');
  const tools = createFinanceTools(store, () => fakeNow);

  const first = await tools.add_expense({
    title: 'Phở Thìn',
    amount_minor: 80000,
  });
  assert.equal(first.status, 'queued');

  fakeNow = new Date('2026-12-17T10:01:02.000Z');
  const second = await tools.add_expense({
    title: 'Phở Thìn',
    amount_minor: 80000,
  });
  assert.equal(second.status, 'duplicate');
  assert.equal(store.mcpInbox.length, 1);
});

test('Crash-window dedupe prevents double-counting when entry exists in both changelog and mcp_inbox', async () => {
  const store = new InMemoryDriveStore();
  const fakeNow = new Date('2026-12-17T11:00:00.000Z');
  const tools = createFinanceTools(store, () => fakeNow);

  const added = await tools.add_expense({
    title: 'GrabCar',
    amount_minor: 95000,
    mode: 'pending',
  });
  const key = String(added.idempotency_key);
  const entityId = String(added.entity_id);

  // Simulate Flutter consumed item into changelog before mcp_inbox file was moved
  store.changelog.push({
    id: 'chg_1',
    name: `phone_a_0001760000000000-00001-phone_a_op1.json`,
    modifiedTime: fakeNow.toISOString(),
    content: JSON.stringify({
      op_id: 'op1',
      device_id: 'phone_a',
      entity_type: 'pending_transaction',
      entity_id: entityId,
      op_type: 'upsert',
      hlc_timestamp: '0001765969200000-00001-phone_a',
      payload: {
        id: entityId,
        merchant_or_title: 'GrabCar',
        amount_minor: 95000,
        direction: 'expense',
        dedupe_hash: key,
        status: 'pending',
        occurred_at: fakeNow.toISOString(),
      },
    }),
  });

  const reader = new ReadThroughLedgerReader(store);
  const state = await reader.loadState();
  assert.equal(state.pendingItems.length, 1);

  const summary = await tools.get_spending_summary({ period: 'month' });
  assert.equal(summary.pending_expense, 95000);
  assert.equal(summary.pending_count, 1);
});

test('HLC LWW merge, delete tombstones, transfer exclusion, and refund deduction match Flutter rules', async () => {
  const store = new InMemoryDriveStore();
  const fakeNow = new Date('2026-12-17T12:00:00.000Z');
  const tools = createFinanceTools(store, () => fakeNow);

  store.snapshot = {
    version: 1,
    compacted_at: '2026-12-01T00:00:00.000Z',
    last_hlc: '0001764547200000-00001-phone_a',
    entities: {
      'wallet:bidv': {
        entity_type: 'wallet',
        entity_id: 'bidv',
        hlc_timestamp: '0001764547200000-00001-phone_a',
        op_id: 'op_w1',
        deleted: false,
        data: { wallet_pk: 'bidv', name: 'BIDV' },
      },
      'category:food': {
        entity_type: 'category',
        entity_id: 'food',
        hlc_timestamp: '0001764547200000-00001-phone_a',
        op_id: 'op_c1',
        deleted: false,
        data: { category_pk: 'food', name: 'Ăn uống' },
      },
      'transaction:tx_old': {
        entity_type: 'transaction',
        entity_id: 'tx_old',
        hlc_timestamp: '0001764547200000-00001-phone_a',
        op_id: 'op_t0',
        deleted: false,
        data: {
          name: 'Cơm cũ',
          amount_minor: 50000,
          direction: 'expense',
          category_fk: 'food',
          wallet_fk: 'bidv',
          occurred_at: '2026-12-05T12:00:00.000Z',
        },
      },
      'transaction:tx_del': {
        entity_type: 'transaction',
        entity_id: 'tx_del',
        hlc_timestamp: '0001764547200000-00002-phone_a',
        op_id: 'op_td',
        deleted: false,
        data: {
          name: 'Giao dịch xóa',
          amount_minor: 999000,
          direction: 'expense',
          category_fk: 'food',
          wallet_fk: 'bidv',
          occurred_at: '2026-12-06T12:00:00.000Z',
        },
      },
    },
  };

  store.changelog.push(
    // Update tx_old via newer HLC
    {
      id: 'chg_u',
      name: 'c1.json',
      modifiedTime: fakeNow.toISOString(),
      content: JSON.stringify({
        op_id: 'op_u1',
        device_id: 'web_b',
        entity_type: 'transaction',
        entity_id: 'tx_old',
        op_type: 'upsert',
        hlc_timestamp: '0001765547200000-00001-web_b',
        payload: {
          name: 'Cơm mới',
          amount_minor: 200000,
          direction: 'expense',
          category_fk: 'food',
          wallet_fk: 'bidv',
          occurred_at: '2026-12-05T12:00:00.000Z',
        },
      }),
    },
    // Delete tx_del
    {
      id: 'chg_d',
      name: 'c2.json',
      modifiedTime: fakeNow.toISOString(),
      content: JSON.stringify({
        op_id: 'op_d1',
        device_id: 'web_b',
        entity_type: 'transaction',
        entity_id: 'tx_del',
        op_type: 'delete',
        hlc_timestamp: '0001765547200000-00002-web_b',
        payload: {},
      }),
    },
    // Refund -40k on food
    {
      id: 'chg_r',
      name: 'c3.json',
      modifiedTime: fakeNow.toISOString(),
      content: JSON.stringify({
        op_id: 'op_r1',
        device_id: 'phone_a',
        entity_type: 'transaction',
        entity_id: 'tx_ref',
        op_type: 'upsert',
        hlc_timestamp: '0001765547200000-00003-phone_a',
        payload: {
          name: 'Hoàn tiền món',
          amount_minor: 40000,
          direction: 'income',
          category_fk: 'food',
          wallet_fk: 'bidv',
          budget_fks_exclude: ['refund_credit'],
          note: '[Hoàn tiền] Grab',
          occurred_at: '2026-12-07T12:00:00.000Z',
        },
      }),
    },
    // Internal transfer excluded from spending & income
    {
      id: 'chg_tr',
      name: 'c4.json',
      modifiedTime: fakeNow.toISOString(),
      content: JSON.stringify({
        op_id: 'op_tr1',
        device_id: 'phone_a',
        entity_type: 'transaction',
        entity_id: 'tx_tr',
        op_type: 'upsert',
        hlc_timestamp: '0001765547200000-00004-phone_a',
        payload: {
          name: 'Chuyển MoMo',
          amount_minor: 500000,
          direction: 'expense',
          category_fk: 'other',
          wallet_fk: 'bidv',
          paired_transaction_fk: 'tx_tr_in',
          budget_fks_exclude: ['transfer_excluded'],
          occurred_at: '2026-12-08T12:00:00.000Z',
        },
      }),
    },
    // Budget 600k for Dec 1..30
    {
      id: 'chg_b',
      name: 'c5.json',
      modifiedTime: fakeNow.toISOString(),
      content: JSON.stringify({
        op_id: 'op_b1',
        device_id: 'phone_a',
        entity_type: 'budget',
        entity_id: 'b_food',
        op_type: 'upsert',
        hlc_timestamp: '0001765547200000-00005-phone_a',
        payload: {
          budget_pk: 'b_food',
          name: 'Ngân sách Ăn uống',
          amount_minor: 600000,
          start_date: '2026-12-01T00:00:00.000Z',
          end_date: '2026-12-30T23:59:59.000Z',
          category_fks: ['food'],
          income: false,
          archived: false,
        },
      }),
    }
  );

  const summary = await tools.get_spending_summary({ period: 'month' });
  assert.equal(summary.expense, 160000); // 200k - 40k refund; tx_del deleted; tx_tr excluded
  assert.equal(summary.refund, 40000);
  assert.equal(summary.income, 0);

  const budgetsRes = (await tools.search_budgets({ query: 'ăn uống' })) as {
    budgets: Array<Record<string, unknown>>;
  };
  assert.equal(budgetsRes.budgets.length, 1);
  assert.equal(budgetsRes.budgets[0].spent, 160000);
  assert.equal(budgetsRes.budgets[0].remaining, 440000);

  const catalog = (await tools.get_wallets_and_categories({})) as {
    wallets: Array<Record<string, unknown>>;
    categories: Array<Record<string, unknown>>;
  };
  for (const w of catalog.wallets) {
    assert.deepEqual(Object.keys(w).sort(), ['id', 'name']);
  }
  for (const c of catalog.categories) {
    assert.deepEqual(Object.keys(c).sort(), ['id', 'name']);
  }
});

test('get_spending_summary stays strictly < 1500 bytes on 200 transactions & 25 categories, and query_transactions defaults limit=20', async () => {
  const store = new InMemoryDriveStore();
  const fakeNow = new Date('2026-12-17T12:00:00.000Z');
  const entities: LedgerSnapshotEntities = {};

  for (let i = 0; i < 200; i++) {
    const catId = `category_${i % 25}`;
    entities[`category:${catId}`] = {
      entity_type: 'category',
      entity_id: catId,
      hlc_timestamp: '0001764547200000-00001-phone_a',
      op_id: `op_c_${i}`,
      deleted: false,
      data: {
        category_pk: catId,
        name: `Danh mục chi tiêu dài ${i % 25}`,
      },
    };
    entities[`transaction:tx_${i}`] = {
      entity_type: 'transaction',
      entity_id: `tx_${i}`,
      hlc_timestamp: '0001764547200000-00001-phone_a',
      op_id: `op_t_${i}`,
      deleted: false,
      data: {
        name: `Giao dịch siêu dài test payload limit #${i}`,
        amount_minor: 50000 + i * 1000,
        direction: 'expense',
        category_fk: catId,
        wallet_fk: '0',
        occurred_at: '2026-12-10T12:00:00.000Z',
      },
    };
  }

  store.snapshot = {
    version: 1,
    compacted_at: '2026-12-01T00:00:00.000Z',
    last_hlc: '0001764547200000-00001-phone_a',
    entities,
  };

  const tools = createFinanceTools(store, () => fakeNow);
  const summary = await tools.get_spending_summary({ period: 'month' });
  const byteSize = Buffer.byteLength(JSON.stringify(summary), 'utf8');
  assert.ok(byteSize < 1500, `Expected < 1500 bytes, got ${byteSize}`);

  const queried = await tools.query_transactions({});
  assert.equal(queried.total_count, 200);
  assert.equal(queried.returned, 20);
});

type LedgerSnapshotEntities = NonNullable<
  InMemoryDriveStore['snapshot']
>['entities'];

test('Zod validation rejects negative amount, fractional VND, and empty title', async () => {
  const store = new InMemoryDriveStore();
  const tools = createFinanceTools(store);

  await assert.rejects(() =>
    tools.add_expense({ title: 'Test', amount_minor: -100 })
  );
  await assert.rejects(() =>
    tools.add_expense({ title: 'Test', amount_minor: 12.5 })
  );
  await assert.rejects(() =>
    tools.add_expense({ title: '   ', amount_minor: 50000 })
  );
});

test('Credentials loader reads saved ~/.ezwallet-mcp.json fallback and prefers env vars', () => {
  const tmpDir = fs.mkdtempSync(path.join(os.tmpdir(), 'ezwallet-mcp-'));
  const cfgPath = path.join(tmpDir, 'creds.json');
  try {
    saveMcpCredentials(
      {
        clientId: 'file-client-id',
        clientSecret: 'file-secret',
        refreshToken: 'file-refresh',
      },
      cfgPath
    );

    const prevId = process.env.GOOGLE_CLIENT_ID;
    const prevSecret = process.env.GOOGLE_CLIENT_SECRET;
    const prevRefresh = process.env.GOOGLE_REFRESH_TOKEN;
    delete process.env.GOOGLE_CLIENT_ID;
    delete process.env.GOOGLE_CLIENT_SECRET;
    delete process.env.GOOGLE_REFRESH_TOKEN;

    try {
      const fromFile = resolveDriveConfigFromEnvOrFile(cfgPath);
      assert.equal(fromFile.clientId, 'file-client-id');
      assert.equal(fromFile.clientSecret, 'file-secret');
      assert.equal(fromFile.refreshToken, 'file-refresh');

      process.env.GOOGLE_REFRESH_TOKEN = 'env-refresh';
      const mixed = resolveDriveConfigFromEnvOrFile(cfgPath);
      assert.equal(mixed.clientId, 'file-client-id');
      assert.equal(mixed.refreshToken, 'env-refresh');
    } finally {
      if (prevId !== undefined) process.env.GOOGLE_CLIENT_ID = prevId;
      else delete process.env.GOOGLE_CLIENT_ID;
      if (prevSecret !== undefined) process.env.GOOGLE_CLIENT_SECRET = prevSecret;
      else delete process.env.GOOGLE_CLIENT_SECRET;
      if (prevRefresh !== undefined) process.env.GOOGLE_REFRESH_TOKEN = prevRefresh;
      else delete process.env.GOOGLE_REFRESH_TOKEN;
    }
  } finally {
    fs.rmSync(tmpDir, { recursive: true, force: true });
  }
});

test('get_stock_portfolio computes weighted cost basis, fees, taxes, and realized P&L', async () => {
  const store = new InMemoryDriveStore();
  store.snapshot = {
    version: 1,
    compacted_at: '2026-12-20T00:00:00.000Z',
    last_hlc: '0001766000000000-00003-devA',
    entities: {
      'wallet_stock_config:sec1': {
        entity_type: 'wallet_stock_config',
        entity_id: 'sec1',
        hlc_timestamp: '0001766000000000-00001-devA',
        op_id: 'op1',
        deleted: false,
        data: { wallet_pk: 'sec1', account_type: 'securities', buy_fee_rate_pct: 0.15 },
      },
      'stock_trade:t1': {
        entity_type: 'stock_trade',
        entity_id: 't1',
        hlc_timestamp: '0001766000000000-00002-devA',
        op_id: 'op2',
        deleted: false,
        data: {
          id: 't1',
          wallet_fk: 'sec1',
          symbol: 'FPT',
          side: 'buy',
          quantity: 100,
          price_vnd: 100000,
          gross_amount_vnd: 10000000,
          fee_vnd: 15000,
          tax_vnd: 0,
          executed_at: '2026-12-01T02:00:00.000Z',
          deleted: false,
        },
      },
      'stock_trade:t2': {
        entity_type: 'stock_trade',
        entity_id: 't2',
        hlc_timestamp: '0001766000000000-00003-devA',
        op_id: 'op3',
        deleted: false,
        data: {
          id: 't2',
          wallet_fk: 'sec1',
          symbol: 'FPT',
          side: 'sell',
          quantity: 40,
          price_vnd: 120000,
          gross_amount_vnd: 4800000,
          fee_vnd: 7200,
          tax_vnd: 4800,
          executed_at: '2026-12-10T02:00:00.000Z',
          deleted: false,
        },
      },
    },
  };

  const tools = createFinanceTools(store);
  const portfolio = await tools.get_stock_portfolio({ symbol: 'fpt' });
  assert.equal(portfolio.wallet_count, 1);
  const holdings = portfolio.holdings as Array<Record<string, unknown>>;
  assert.equal(holdings.length, 1);
  assert.equal(holdings[0].symbol, 'FPT');
  assert.equal(holdings[0].quantity, 60);
  assert.equal(holdings[0].fees_vnd, 22200);
  assert.equal(holdings[0].taxes_vnd, 4800);
  assert.ok(Number(holdings[0].realized_pnl_vnd) > 700000);
});

test('list_plugins_state returns installed plugins and active asset pack prefs', async () => {
  const store = new InMemoryDriveStore();
  store.snapshot = {
    version: 1,
    compacted_at: '2026-12-20T00:00:00.000Z',
    last_hlc: '0001766000000000-00002-devA',
    entities: {
      'installed_plugin:icon-pack-pro-3d': {
        entity_type: 'installed_plugin',
        entity_id: 'icon-pack-pro-3d',
        hlc_timestamp: '0001766000000000-00001-devA',
        op_id: 'op1',
        deleted: false,
        data: {
          plugin_id: 'icon-pack-pro-3d',
          name: 'Pro 3D Icons',
          active_version: '1.0.0',
          enabled: true,
          install_state: 'active',
          is_official_signed: true,
        },
      },
      'app_prefs:asset_packs': {
        entity_type: 'app_prefs',
        entity_id: 'asset_packs',
        hlc_timestamp: '0001766000000000-00002-devA',
        op_id: 'op2',
        deleted: false,
        data: {
          active_icon_pack_id: 'icon-pack-pro-3d',
          active_font_pack_id: 'font-pack-dm-sans',
        },
      },
    },
  };

  const tools = createFinanceTools(store);
  const res = await tools.list_plugins_state();
  assert.equal(res.active_icon_pack, 'icon-pack-pro-3d');
  assert.equal(res.active_font_pack, 'font-pack-dm-sans');
  const plugins = res.plugins as Array<Record<string, unknown>>;
  assert.equal(plugins.length, 1);
  assert.equal(plugins[0].id, 'icon-pack-pro-3d');
  assert.equal(plugins[0].official, true);
});

test('get_cashflow_forecast projects synced plugin_storage events and detects deficit', async () => {
  const store = new InMemoryDriveStore();
  const fakeNow = new Date('2027-01-02T00:00:00.000Z');
  store.snapshot = {
    version: 1,
    compacted_at: fakeNow.toISOString(),
    last_hlc: '0001798848000000-00001-devA',
    entities: {
      'transaction:tx_open': {
        entity_type: 'transaction',
        entity_id: 'tx_open',
        hlc_timestamp: '0001798848000000-00001-devA',
        op_id: 'op_open',
        deleted: false,
        data: {
          name: 'Opening balance',
          amount_minor: 10_000_000,
          direction: 'income',
          wallet_fk: '0',
          category_fk: 'salary',
          occurred_at: '2026-12-28T00:00:00.000Z',
        },
      },
      'plugin_storage:ezwallet-core-cashflow::ev:trip_1': {
        entity_type: 'plugin_storage',
        entity_id: 'ezwallet-core-cashflow::ev:trip_1',
        hlc_timestamp: '0001798848000000-00002-devA',
        op_id: 'op_ev1',
        deleted: false,
        data: {
          plugin_id: 'ezwallet-core-cashflow',
          storage_key: 'ev:trip_1',
          value_json: JSON.stringify({
            id: 'trip_1',
            title: 'Tet Trip',
            amountMinor: 7_000_000,
            isIncome: false,
            date: '2027-01-22T00:00:00.000Z',
            recurrence: 'none',
            source: 'manual',
          }),
        },
      },
      'plugin_storage:ezwallet-core-cashflow::ev:rent_1': {
        entity_type: 'plugin_storage',
        entity_id: 'ezwallet-core-cashflow::ev:rent_1',
        hlc_timestamp: '0001798848000000-00003-devA',
        op_id: 'op_ev2',
        deleted: false,
        data: {
          plugin_id: 'ezwallet-core-cashflow',
          storage_key: 'ev:rent_1',
          value_json: JSON.stringify({
            id: 'rent_1',
            title: 'Rent',
            amountMinor: 5_000_000,
            isIncome: false,
            date: '2027-01-05T00:00:00.000Z',
            recurrence: 'monthly',
            source: 'manual',
          }),
        },
      },
    },
  };

  const tools = createFinanceTools(store, () => fakeNow);
  const res = await tools.get_cashflow_forecast({ horizon_days: 30 });
  assert.equal(res.starting_balance, 10_000_000);
  assert.equal(res.total_outflow, 12_000_000);
  assert.equal(res.ending_balance, -2_000_000);
  assert.equal(res.has_deficit, true);
  assert.equal(res.first_deficit_date, '2027-01-22');
});

test('get_tax_deduction_summary aggregates synced tax tags by year/quarter', async () => {
  const store = new InMemoryDriveStore();
  const fakeNow = new Date('2027-04-10T00:00:00.000Z');
  store.snapshot = {
    version: 1,
    compacted_at: fakeNow.toISOString(),
    last_hlc: '0001798848000000-00001-devA',
    entities: {
      'transaction:tx_1': {
        entity_type: 'transaction',
        entity_id: 'tx_1',
        hlc_timestamp: '0001798848000000-00001-devA',
        op_id: 'op1',
        deleted: false,
        data: {
          name: 'Laptop freelance',
          amount_minor: 20_000_000,
          direction: 'expense',
          category_fk: 'work',
          occurred_at: '2027-01-15T00:00:00.000Z',
        },
      },
      'transaction:tx_2': {
        entity_type: 'transaction',
        entity_id: 'tx_2',
        hlc_timestamp: '0001798848000000-00002-devA',
        op_id: 'op2',
        deleted: false,
        data: {
          name: 'Taxi client',
          amount_minor: 500_000,
          direction: 'expense',
          category_fk: 'transport',
          occurred_at: '2027-02-01T00:00:00.000Z',
        },
      },
      'transaction:tx_3': {
        entity_type: 'transaction',
        entity_id: 'tx_3',
        hlc_timestamp: '0001798848000000-00003-devA',
        op_id: 'op3',
        deleted: false,
        data: {
          name: 'Health insurance',
          amount_minor: 3_000_000,
          direction: 'expense',
          category_fk: 'other',
          occurred_at: '2027-04-02T00:00:00.000Z',
        },
      },
      'plugin_storage:ezwallet-core-tax::tx:tx_1': {
        entity_type: 'plugin_storage',
        entity_id: 'ezwallet-core-tax::tx:tx_1',
        hlc_timestamp: '0001798848000000-00004-devA',
        op_id: 'op4',
        deleted: false,
        data: {
          plugin_id: 'ezwallet-core-tax',
          storage_key: 'tx:tx_1',
          value_json: 'business_expense',
        },
      },
      'plugin_storage:ezwallet-core-tax::tx:tx_2': {
        entity_type: 'plugin_storage',
        entity_id: 'ezwallet-core-tax::tx:tx_2',
        hlc_timestamp: '0001798848000000-00005-devA',
        op_id: 'op5',
        deleted: false,
        data: {
          plugin_id: 'ezwallet-core-tax',
          storage_key: 'tx:tx_2',
          value_json: 'company_reimbursable',
        },
      },
      'plugin_storage:ezwallet-core-tax::tx:tx_3': {
        entity_type: 'plugin_storage',
        entity_id: 'ezwallet-core-tax::tx:tx_3',
        hlc_timestamp: '0001798848000000-00006-devA',
        op_id: 'op6',
        deleted: false,
        data: {
          plugin_id: 'ezwallet-core-tax',
          storage_key: 'tx:tx_3',
          value_json: 'tax_deductible',
        },
      },
    },
  };

  const tools = createFinanceTools(store, () => fakeNow);
  const q1 = await tools.get_tax_deduction_summary({
    year: 2027,
    quarter: 1,
    estimated_pit_rate: 0.1,
  });
  assert.equal(q1.count, 2);
  assert.equal(q1.total_business, 20_000_000);
  assert.equal(q1.total_reimbursable, 500_000);
  assert.equal(q1.total_deductible, 0);
  assert.equal(q1.grand_total, 20_500_000);
  assert.equal(q1.estimated_pit_savings, 2_000_000);

  const fullYear = await tools.get_tax_deduction_summary({ year: 2027 });
  assert.equal(fullYear.count, 3);
  assert.equal(fullYear.total_deductible, 3_000_000);
  assert.equal(fullYear.estimated_pit_savings, 2_300_000);
});
