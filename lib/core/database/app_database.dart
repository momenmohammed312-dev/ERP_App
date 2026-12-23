import 'dart:convert';
import 'dart:developer';

import 'package:drift/drift.dart';
import 'package:uuid/uuid.dart';

import 'package:pos_offline_desktop/core/database/dao/customer_container_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/customer_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/credit_payments_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/expense_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/invoice_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/ledger_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/product_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/purchase_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/sales_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/supplier_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/day_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/enhanced_purchase_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/inventory_movement_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/purchase_budget_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/audit_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/user_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/staff_management_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/cash_session_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/notifications_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/invoice_payments_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/damaged_items_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/sales_returns_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/return_refunds_dao.dart';
import 'package:pos_offline_desktop/core/database/tables/audit_log_table.dart';
import 'package:pos_offline_desktop/core/database/tables/categories_table.dart';
import 'package:pos_offline_desktop/core/database/tables/customer_containers_table.dart';
import 'package:pos_offline_desktop/core/database/tables/customer_table.dart';
import 'package:pos_offline_desktop/core/database/tables/credit_payments_table.dart';
import 'package:pos_offline_desktop/core/database/tables/employees_table.dart';
import 'package:pos_offline_desktop/core/database/tables/invoice_items_table.dart';
import 'package:pos_offline_desktop/core/database/tables/invoice_table.dart';
import 'package:pos_offline_desktop/core/database/tables/ledger_transactions_table.dart';
import 'package:pos_offline_desktop/core/database/tables/product_table.dart';
import 'package:pos_offline_desktop/core/database/tables/purchase_table.dart';
import 'package:pos_offline_desktop/core/database/tables/purchase_items_table.dart';
import 'package:pos_offline_desktop/core/database/tables/sales_table.dart';
import 'package:pos_offline_desktop/core/database/tables/supplier_table.dart';
import 'package:pos_offline_desktop/core/database/tables/expenses_table.dart';
import 'package:pos_offline_desktop/core/database/tables/users_table.dart';
import 'package:pos_offline_desktop/core/database/tables/day_table.dart';
import 'package:pos_offline_desktop/core/database/tables/enhanced_purchase_tables.dart';
import 'package:pos_offline_desktop/core/database/tables/inventory_movements_table.dart';
import 'package:pos_offline_desktop/core/database/tables/purchase_returns_tables.dart';
import 'package:pos_offline_desktop/core/database/tables/purchase_orders_tables.dart';
import 'package:pos_offline_desktop/core/database/tables/purchase_budget_tables.dart';
import 'package:pos_offline_desktop/core/database/tables/staff_management_tables.dart';
import 'package:pos_offline_desktop/core/database/tables/user_activity_log_table.dart';
import 'package:pos_offline_desktop/core/database/tables/cash_session_table.dart';
import 'package:pos_offline_desktop/core/database/tables/notifications_table.dart';
import 'package:pos_offline_desktop/core/database/tables/invoice_payments_table.dart';
import 'package:pos_offline_desktop/core/database/tables/damaged_items_table.dart';
import 'package:pos_offline_desktop/core/database/tables/sales_returns_table.dart';
import 'package:pos_offline_desktop/core/database/tables/return_refunds_table.dart';
import 'package:pos_offline_desktop/core/database/tables/attendance_device_tables.dart';
import 'package:pos_offline_desktop/core/database/tables/attendance_settings_table.dart';
import 'package:pos_offline_desktop/core/database/tables/vegetable_shipments_table.dart';
import 'package:pos_offline_desktop/core/database/tables/empty_barnika_tracking_table.dart';
import 'package:pos_offline_desktop/core/database/tables/sync_queue_table.dart';
import 'package:pos_offline_desktop/core/database/dao/attendance_device_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/sync_queue_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/vegetable_shipment_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/empty_barnika_tracking_dao.dart';
import 'package:pos_offline_desktop/core/database/tables/cash_custody_tables.dart';
import 'package:pos_offline_desktop/core/database/dao/custody_dao.dart';
import 'package:pos_offline_desktop/core/database/tables/manufacturing_tables.dart';
import 'package:pos_offline_desktop/core/database/tables/manufacturing_orders_table.dart';
import 'package:pos_offline_desktop/core/database/tables/manufacturing_cost_components_table.dart';
import 'package:pos_offline_desktop/core/database/dao/bom_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/manufacturing_order_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/manufacturing_cost_component_dao.dart';
import 'package:pos_offline_desktop/core/database/tables/manufacturing_scrap_table.dart';
import 'package:pos_offline_desktop/core/database/dao/manufacturing_scrap_dao.dart';
import 'package:pos_offline_desktop/core/database/tables/customer_material_receipts_table.dart';
import 'package:pos_offline_desktop/core/database/dao/customer_material_receipt_dao.dart';
import 'package:pos_offline_desktop/core/database/tables/manufacturing_deliveries_table.dart';
import 'package:pos_offline_desktop/core/database/dao/manufacturing_delivery_dao.dart';
import 'package:pos_offline_desktop/core/database/tables/manufacturing_stages_table.dart';
import 'package:pos_offline_desktop/core/database/dao/manufacturing_stage_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/consumption_record_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/stage_yield_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/external_operation_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/reconciliation_dao.dart';
import 'package:pos_offline_desktop/core/database/tables/consumption_record.dart';
import 'package:pos_offline_desktop/core/database/tables/stage_yield.dart';
import 'package:pos_offline_desktop/core/database/tables/external_operation_records.dart';
import 'package:pos_offline_desktop/core/database/tables/routing_tables.dart';
import 'package:pos_offline_desktop/core/database/tables/manufacturing_costing_tables.dart';
import 'package:pos_offline_desktop/core/database/tables/manufacturing_inspections_table.dart';
import 'package:pos_offline_desktop/core/database/dao/routing_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/manufacturing_costing_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/manufacturing_inspection_dao.dart';
import 'customer_status_fix.dart';
import 'customer_opening_balance_fix.dart';
import 'supplier_ledger_backfill.dart';
import 'package:pos_offline_desktop/core/utils/security_utils.dart';
import 'package:pos_offline_desktop/core/database/tables/product_variants_table.dart';
import 'package:pos_offline_desktop/core/database/dao/product_variant_dao.dart';
import 'package:pos_offline_desktop/core/database/tables/accounts_table.dart';
import 'package:pos_offline_desktop/core/database/tables/journal_entries_table.dart';
import 'package:pos_offline_desktop/core/database/tables/journal_lines_table.dart';
import 'package:pos_offline_desktop/core/database/tables/partners_table.dart';
import 'package:pos_offline_desktop/core/database/tables/equity_transactions_table.dart';
import 'package:pos_offline_desktop/core/database/tables/monthly_attendance_summary_table.dart';
import 'package:pos_offline_desktop/core/database/dao/accounts_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/journal_dao.dart';
import 'package:pos_offline_desktop/core/database/dao/equity_dao.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_shift_bounds.dart';
// import 'package:pos_offline_desktop/core/database/amount_types_fix.dart';

part 'app_database.g.dart';

@DriftDatabase(
  tables: [
    Products,
    Customers,
    Suppliers,
    LedgerTransactions,
    Sales,
    Invoices,
    InvoiceItems,
    Expenses,
    Days,
    Purchases,
    PurchaseItems,
    CreditPayments,
    Employees,
    EnhancedSuppliers,
    EnhancedPurchases,
    EnhancedPurchaseItems,
    SupplierPayments,
    PurchaseBudgets,
    BudgetCategories,
    BudgetTransactions,
    BudgetAlerts,
    InventoryMovements,
    AuditLog,
    Categories,
    Users,
    StaffTable,
    AttendanceTable,
    Vacations,
    StaffAdvances,
    PayrollTable,
    RewardsPenalties,
    PerformanceReviews,
    StaffDocuments,
    PurchaseOrders,
    PurchaseOrderItems,
    PurchaseOrderStatuses,
    PurchaseReturns,
    PurchaseReturnItems,
    PurchaseRefunds,
    UserActivityLog,
    CashSessions,
    AppNotifications,
    InvoicePayments,
    DamagedItems,
    SalesReturns,
    SalesReturnItems,
    ReturnRefunds,
    CustomerContainers,
    BiometricDevices,
    StaffBiometricMappings,
    AttendanceRawEvents,
    AttendanceSyncLogs,
    AttendanceSettings,
    VegetableShipments,
    EmptyBarnikaTracking,
    SyncQueue,
    CashCustodies,
    CustodyExpenses,
    BillOfMaterials,
    BomItems,
    ManufacturingOrders,
    ManufacturingCostComponents,
    ManufacturingScraps,
    CustomerMaterialReceipts,
    CustomerMaterialReceiptItems,
    CustomerStockBalances,
    CustomerStockMovements,
    ManufacturingDeliveries,
    ManufacturingDeliveryItems,
    ProductVariants,
    ManufacturingStages,
    ManufacturingStageOutputs,
    // ── Phase 1 (FEAT-039): Reconciliation & Routing execution records ──
    ConsumptionRecords,
    StageYieldRecords,
    ExternalOperationRecords,
    // ── Phases 2/3/4 (FEAT-039 v84): Universal Routing, Costing & Inspections ──
    RoutingTemplates,
    RoutingTemplateNodes,
    ManufacturingReworkRecords,
    ManufacturingCostSnapshots,
    ExtraMaterialApprovals,
    ManufacturingInspections,
    Accounts,
    JournalEntries,
    JournalLines,
    Partners,
    EquityTransactions,
    MonthlyAttendanceSummaryTable,
  ],
  daos: [
    ProductDao,
    CustomerDao,
    SupplierDao,
    LedgerDao,
    InvoiceDao,
    ExpenseDao,
    DayDao,
    PurchaseDao,
    SalesDao,
    CreditPaymentsDao,
    EnhancedPurchaseDao,
    PurchaseBudgetDao,
    InventoryMovementDao,
    AuditDao,
    UserDao,
    StaffManagementDao,
    CashSessionDao,
    NotificationsDao,
    InvoicePaymentsDao,
    DamagedItemsDao,
    SalesReturnsDao,
    ReturnRefundsDao,
    AttendanceDeviceDao,
    CustomerContainerDao,
    VegetableShipmentDao,
    EmptyBarnikaTrackingDao,
    SyncQueueDao,
    CustodyDao,
    BomDao,
    ManufacturingOrderDao,
    ManufacturingCostComponentDao,
    ManufacturingScrapDao,
    CustomerMaterialReceiptDao,
    ManufacturingDeliveryDao,
    AccountsDao,
    JournalDao,
    EquityDao,
    ProductVariantDao,
    ManufacturingStageDao,
    // ── Phase 1 (FEAT-039): Material Reconciliation — execution DAOs ──
    ConsumptionRecordDao,
    StageYieldDao,
    ExternalOperationDao,
    ReconciliationDao,
    // ── Phases 2/3/4 (FEAT-039 v84): Universal Routing, Costing & Inspections ──
    RoutingDao,
    ManufacturingCostingDao,
    ManufacturingInspectionDao,
  ],
)
class AppDatabase extends _$AppDatabase {
  AppDatabase(super.e);

  /// Single source of truth for the current Drift schema version.
  static const int currentSchemaVersion = 84;

  String _hashPassword(String password) {
    return SecurityUtils.hashPassword(password);
  }

  @override
  int get schemaVersion => currentSchemaVersion;

  @override
  MigrationStrategy get migration => MigrationStrategy(
    onCreate: (Migrator m) async {
      await m.createAll();
      await _ensureStaffTables(m);
      await _ensureCriticalColumns(m);
      await _ensureAttendanceV59BackupTable();
      await _ensureAttendanceUniqueIndex();
      await _ensureV80IndexesAndSeed();
      await _ensureV81Indexes();
      await _ensureV82Indexes();
      await _ensureV83Indexes();
      await _ensureV84Indexes();
    },
    onUpgrade: (Migrator m, int from, int to) async {
      log('Migration: from $from to $to');

      // 1. Initial migrations (v2 - v20)
      if (from < 20) {
        await _runLegacyMigrations(m, from);
      }

      // 2. Medium-term migrations (v21 - v30)
      if (from < 30) {
        await _runIntermediateMigrations(m, from);
      }

      // 3. Modern migrations (v31 - v39)
      if (from < 39) {
        await _runModernMigrations(m, from);
      }

      // 4b. Schema v40 migrations (new tables + columns)
      if (from < 40) {
        await _runV40Migrations(m);
      }

      // 4c. Schema v41 migrations (new columns)
      if (from < 41) {
        await _runV41Migrations(m);
      }

      // 4d. Schema v42 — days audit trail columns
      if (from < 42) {
        await _runV42Migrations(m);
      }

      // 4e. Schema v43 — payroll columns
      if (from < 43) {
        await _runV43Migrations(m);
      }

      // 4f. Schema v44 — attendance index + open-day trigger
      if (from < 44) {
        await _runV44Migrations(m);
      }

      // 4g. Schema v45 — partial unique index on days
      if (from < 45) {
        await _runV45Migrations(m);
      }

      // 4h. Schema v46 — ensure cash_sessions + damaged_items tables exist
      if (from < 46) {
        await _runV46Migrations(m);
      }

      // 4i. Schema v47 — attendance device integration
      if (from < 47) {
        await _runV47Migrations(m);
      }

      // 4j. Schema v48 — attendance settings + staff schedule columns
      if (from < 48) {
        await _runV48Migrations(m);
      }

      // 4k. Schema v49 — برنيكه (returnable containers) support
      if (from < 49) {
        await _runV49Migrations(m);
      }

      // 4l. Schema v50 — allow walk-in (cash) sales in customer_containers
      if (from < 50) {
        await _runV50Migrations(m);
      }

      // 4m. Schema v51 — vegetable shipments + empty barnika tracking tables
      if (from < 51) {
        await _runV51Migrations(m);
      }

      // 4n. Schema v52 — cash_sessions.settlement_amount (day-close settlement)
      if (from < 52) {
        await _runV52Migrations(m);
      }

      // 4o. Schema v53 — multi-device sync foundation (sync_id/created_at/updated_at
      // columns on products/invoices/invoice_items + sync_queue table)
      if (from < 53) {
        await _runV53Migrations(m);
      }

      // 4p. Schema v54 — sync_queue.device_name (enqueue-time device marker)
      if (from < 54) {
        await _runV54Migrations(m);
      }

      // 4q. Schema v55 — staff biometric index
      if (from < 55) {
        await _runV55Migrations(m);
      }

      // 4r. Schema v56 — payroll late-fine columns (Bug 4b).
      // Purely additive with safe defaults; old rows read as zero.
      // NOTE: another branch once used "v56" for manufacturing tables —
      // that work never merged to main; if it ever does, its step must be
      // renamed before merging to avoid two different v56 meanings.
      if (from < 56) {
        await _runV56Migrations(m);
      }

      // 4s. Schema v57 — partial item returns (invoice_item_id + discount/shipment/reason).
      if (from < 57) {
        await _runV57Migrations(m);
      }

      // 4t. Schema v58 — cash custody (العهد المالية ومصروفاتها).
      if (from < 58) {
        await _runV58Migrations(m);
      }

      // 4. Staff tables (also for DBs that skipped v35 createTable migrations)
      await _ensureStaffTables(m);

      // 5. Always ensure critical columns exist (to fix drifted schemas)
      await _ensureCriticalColumns(m);

      if (from < 59) {
        // FROZEN 2026-09-28. The v59 attendance-integrity migration used to
        // dedupe rows and HARD-DELETE every loser, then create
        // UNIQUE(staff_id, date). That constraint turns pre-existing duplicate
        // attendance into a SqliteException on any racing device sync, and the
        // dedupe is destructive. Both are reverted/frozen by the v72
        // restoration; the code stays for audit but must not run.
        // Re-enable only after keeper-selection has been validated against a
        // copy of the real customer database.
        log('v59: SKIPPED (frozen) — destructive attendance dedupe is disabled');
      }

      // 4z. Schema v72 — restore baseline attendance/payroll columns.
      // Purely additive, idempotent, zero DELETE / DROP / RENAME.
      // Deliberately NOT numbered 60/61: those numbers already mean
      // manufacturing/accounting/equity on other branch lines and
      // excused/excused_hours on the v69/v71 line.
      if (from < 72) {
        await _runV72BaselinePayrollColumns(m);
      }

      // Schema v73 — products.product_type (manufacturing foundation, part 1).
      // Purely additive: one nullable column, no data rewrite. NULL means
      // "standard/retail product", so existing rows keep their meaning.
      if (from < 73) {
        await _runV73Migrations(m);
      }

      // Schema v74 — bill_of_materials / bom_items / manufacturing_orders /
      // manufacturing_cost_components (manufacturing foundation, part 2).
      // Four new tables, additive and idempotent. Material issue/receipt runs
      // through the EXISTING inventory_movements table, so nothing else moves.
      if (from < 74) {
        await _runV74Migrations(m);
      }

      // Schema v75 — manufacturing_scrap (recorded write-offs).
      // Additive: one new table. Scrap keeps waste_percentage as the plan and
      // records what actually happened, so the variance is measurable.
      if (from < 75) {
        await _runV75Migrations(m);
      }

      // Schema v76 — manufacturing_for_others (customer material receipts,
      // custody stock balances & movements, deliveries, and order/scrap extensions).
      // Additive and idempotent. Six new tables, safe nullable/default ALTERs.
      if (from < 76) {
        await _runV76Migrations(m);
      }
      
      // Schema v77 — job_work input tracking and placeholder BOM type
      if (from < 77) {
        await _runV77Migrations(m);
      }

      // Schema v78 — returns/refunds split (return_refunds table + net/settlement
      // columns). Purely additive; no existing behaviour changes.
      if (from < 78) {
        await _runV78Migrations(m);
      }

      // Schema v79 — Product Variants (colors/categories with independent stock)
      // + variant_id on invoice_items and sales_return_items.
      if (from < 79) {
        await _runV79Migrations(m);
      }

      // Schema v80 — Unified Foundation: Accounting, Equity, Product Variants,
      // and Historical Attendance Summary. 100% Idempotent.
      if (from < 80) {
        await _runV80UnifiedFoundation(m);
      }

      // Schema v81 — Manufacturing stages, multi-variant outputs, sellable scrap
      if (from < 81) {
        await _runV81ManufacturingStagesAndVariants(m);
      }

      // Schema v82 — Reconciliation records (FEAT-039 Phase 1)
      if (from < 82) {
        await _runV82ManufacturingReconciliation(m);
      }

      // Schema v83 — customer_stock_movement_id FK on consumption_records (FEAT-039 Phase 1 Batch 3)
      if (from < 83) {
        await _runV83ConsumptionCustodyLink(m);
      }

      // Schema v84 — Universal Routing, Costing & Inspections (FEAT-039 Phases 2/3/4)
      if (from < 84) {
        await _runV84UniversalManufacturing(m);
      }

      // 6. Special data fixes
      if (from < 36) {
        try {
          await _fixPurchaseAmountTypes();
          log('Migration v36: Fixed amount types in purchases');
        } catch (e) {
          log('Migration v36 error: $e');
        }
      }
    },
    beforeOpen: (details) async {
      await customStatement('PRAGMA foreign_keys = ON');
      await customStatement('PRAGMA busy_timeout = 5000');
      await _ensureAttendanceV59BackupTable();
      await _ensureMigrationLogTable();
      await CustomerStatusFix.fixCustomerStatusColumn(this);
      await CustomerOpeningBalanceFix.fixDuplicateOpeningTransactions(this);
      // One-time repair: supplier purchases saved before the ledger pair
      // became mandatory (runs once, guarded by _migration_log).
      await SupplierLedgerBackfill.run(this);

      // BUG-017: Ensure overpaid invoices have status 'paid'
      try {
        await customStatement('''
          UPDATE invoices
          SET status = 'paid'
          WHERE status = 'partial'
            AND paid_amount >= total_amount - 0.01
            AND total_amount > 0;
        ''');
      } catch (e) {
        log('beforeOpen: fix overpaid invoices error: $e');
      }

      // BUG-020: One-time idempotent repair for corrupted attendance late_minutes
      await _repairCorruptedAttendanceLateMinutes();

      // BUG-035: Ensure default attendance rest break settings exist
      await _ensureDefaultAttendanceRestBreakSettings();

      // Safety check to prevent SQL logic error on missing audit_log
      try {
        await customStatement('''
          CREATE TABLE IF NOT EXISTS audit_log (
            id TEXT PRIMARY KEY,
            user_id INTEGER,
            action TEXT NOT NULL,
            table_name_field TEXT NOT NULL,
            record_id INTEGER,
            details TEXT,
            timestamp INTEGER NOT NULL,
            ip_address TEXT,
            old_value TEXT,
            new_value TEXT
          )
        ''');
      } catch (e) {
        log('Error creating audit_log table: $e');
      }

      // Safety check to prevent SQL logic error on missing cash_sessions
      try {
        await customStatement('''
          CREATE TABLE IF NOT EXISTS cash_sessions (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            opened_by TEXT,
            opened_at INTEGER NOT NULL,
            closed_at INTEGER,
            status TEXT NOT NULL DEFAULT 'closed',
            opening_balance REAL NOT NULL DEFAULT 0.0,
            closing_balance REAL,
            closing_cash REAL,
            difference REAL,
            total_sales REAL NOT NULL DEFAULT 0.0,
            total_expenses REAL NOT NULL DEFAULT 0.0,
            notes TEXT
          )
        ''');
      } catch (e) {
        log('Error creating cash_sessions table: $e');
      }

      // Safety check to prevent SQL logic error on missing damaged_items
      try {
        await customStatement('''
          CREATE TABLE IF NOT EXISTS damaged_items (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            product_id INTEGER NOT NULL REFERENCES products(id),
            quantity INTEGER NOT NULL,
            unit_cost REAL NOT NULL,
            total_loss REAL NOT NULL,
            reason TEXT NOT NULL,
            damage_date INTEGER NOT NULL,
            notes TEXT,
            recorded_by TEXT,
            created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
          )
        ''');
      } catch (e) {
        log('Error creating damaged_items table: $e');
      }

      // Safety check for customer_containers (ensure correct schema and no FK to customers)
      try {
        await customStatement('''
          CREATE TABLE IF NOT EXISTS customer_containers (
            product_id INTEGER NOT NULL REFERENCES products(id),
            customer_id TEXT NOT NULL,
            quantity_out INTEGER NOT NULL DEFAULT 0,
            quantity_returned INTEGER NOT NULL DEFAULT 0,
            date INTEGER,
            note TEXT,
            updated_at INTEGER,
            PRIMARY KEY (product_id, customer_id)
          )
        ''');
      } catch (e) {
        log('Error ensuring customer_containers: $e');
      }

      // Recreate to drop FK constraint if needed, copying data safely without 'id'
      try {
        final tableInfo = await customSelect(
          "PRAGMA foreign_key_list('customer_containers')",
        ).get();
        bool hasCustomerFk = false;
        for (final row in tableInfo) {
          if (row.read<String>('table') == 'customers') {
            hasCustomerFk = true;
            break;
          }
        }
        if (hasCustomerFk) {
          log(
            'customer_containers has legacy foreign key to customers. Recreating table...',
          );
          await customStatement('PRAGMA foreign_keys = OFF');
          await customStatement('''
            CREATE TABLE customer_containers_new (
              product_id INTEGER NOT NULL REFERENCES products(id),
              customer_id TEXT NOT NULL,
              quantity_out INTEGER NOT NULL DEFAULT 0,
              quantity_returned INTEGER NOT NULL DEFAULT 0,
              date INTEGER,
              note TEXT,
              updated_at INTEGER,
              PRIMARY KEY (product_id, customer_id)
            )
          ''');

          try {
            await customStatement('''
              INSERT INTO customer_containers_new
                (product_id, customer_id, quantity_out, quantity_returned, date, note, updated_at)
              SELECT
                product_id, customer_id, quantity_out, quantity_returned, date, note, updated_at
              FROM customer_containers
            ''');
          } catch (e) {
            log('Error copying customer_containers data: $e');
          }

          await customStatement('DROP TABLE customer_containers');
          await customStatement(
            'ALTER TABLE customer_containers_new RENAME TO customer_containers',
          );
          await customStatement('PRAGMA foreign_keys = ON');
          log('Recreated customer_containers successfully.');
        }
      } catch (e) {
        log('Error checking/recreating customer_containers FK: $e');
      }

      // Safety check to prevent SQL logic error on missing sales_returns tables
      try {
        await customStatement('''
          CREATE TABLE IF NOT EXISTS sales_returns (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            return_number TEXT NOT NULL,
            original_invoice_id INTEGER REFERENCES invoices(id),
            customer_id TEXT,
            customer_name TEXT NOT NULL,
            return_date INTEGER NOT NULL,
            total_amount REAL NOT NULL,
            return_reason TEXT NOT NULL,
            notes TEXT,
            status TEXT NOT NULL DEFAULT 'completed',
            processed_by TEXT,
            created_at INTEGER NOT NULL DEFAULT (strftime('%s','now'))
          )
        ''');
      } catch (e) {
        log('Error creating sales_returns table: $e');
      }

      try {
        await customStatement('''
          CREATE TABLE IF NOT EXISTS sales_return_items (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            return_id INTEGER NOT NULL REFERENCES sales_returns(id) ON DELETE CASCADE,
            product_id INTEGER NOT NULL REFERENCES products(id),
            product_name TEXT NOT NULL,
            quantity INTEGER NOT NULL,
            unit_price REAL NOT NULL,
            total_price REAL NOT NULL,
            invoice_item_id INTEGER REFERENCES invoice_items(id),
            discount REAL NOT NULL DEFAULT 0.0,
            commission REAL NOT NULL DEFAULT 0.0,
            shipment_id INTEGER REFERENCES vegetable_shipments(id),
            return_reason TEXT NOT NULL DEFAULT 'customer_request'
          )
        ''');
      } catch (e) {
        log('Error creating sales_return_items table: $e');
      }
      // Ensure partial-return columns exist on upgraded DBs that used the old create above
      for (final s in [
        'ALTER TABLE sales_return_items ADD COLUMN invoice_item_id INTEGER REFERENCES invoice_items(id)',
        'ALTER TABLE sales_return_items ADD COLUMN discount REAL DEFAULT 0.0',
        'ALTER TABLE sales_return_items ADD COLUMN commission REAL DEFAULT 0.0',
        'ALTER TABLE sales_return_items ADD COLUMN shipment_id INTEGER REFERENCES vegetable_shipments(id)',
        'ALTER TABLE sales_return_items ADD COLUMN return_reason TEXT DEFAULT \'customer_request\'',
      ]) {
        try {
          await customStatement(s);
        } catch (_) {}
      }
      try {
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_sales_return_items_invoice_item ON sales_return_items(invoice_item_id)',
        );
      } catch (_) {}

      // --- v78 safety net: return_refunds + settlement/net columns ---
      try {
        await customStatement('''
          CREATE TABLE IF NOT EXISTS return_refunds (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            return_id INTEGER NOT NULL REFERENCES sales_returns(id) ON DELETE CASCADE,
            refund_date INTEGER NOT NULL,
            amount REAL NOT NULL,
            method TEXT NOT NULL,
            reference_number TEXT,
            apply_to_invoice_id INTEGER REFERENCES invoices(id),
            notes TEXT,
            processed_by TEXT,
            voided_at INTEGER,
            voided_by TEXT,
            void_reason TEXT,
            is_voided INTEGER NOT NULL DEFAULT 0,
            sync_id TEXT,
            created_at INTEGER NOT NULL DEFAULT (strftime('%s','now')),
            updated_at INTEGER
          )
        ''');
      } catch (e) {
        log('Error creating return_refunds table: $e');
      }
      for (final s in [
        'CREATE INDEX IF NOT EXISTS idx_return_refunds_return_id ON return_refunds(return_id)',
        'CREATE INDEX IF NOT EXISTS idx_return_refunds_date ON return_refunds(refund_date)',
        'ALTER TABLE sales_returns ADD COLUMN refunded_amount REAL DEFAULT 0.0',
        "ALTER TABLE sales_returns ADD COLUMN settlement_status TEXT DEFAULT 'pending'",
        'ALTER TABLE sales_returns ADD COLUMN restocked_amount REAL DEFAULT 0.0',
        'ALTER TABLE sales_returns ADD COLUMN sync_id TEXT',
        "ALTER TABLE sales_return_items ADD COLUMN restock_condition TEXT DEFAULT 'sellable'",
        'ALTER TABLE sales_return_items ADD COLUMN restocked_qty INTEGER DEFAULT 0',
        'ALTER TABLE sales_return_items ADD COLUMN sync_id TEXT',
        'ALTER TABLE sales_return_items ADD COLUMN created_at INTEGER',
        'ALTER TABLE sales_return_items ADD COLUMN updated_at INTEGER',
        'ALTER TABLE invoices ADD COLUMN returned_amount REAL DEFAULT 0.0',
        'ALTER TABLE invoices ADD COLUMN net_amount REAL DEFAULT 0.0',
        'ALTER TABLE invoices ADD COLUMN refunded_amount REAL DEFAULT 0.0',
      ]) {
        try {
          await customStatement(s);
        } catch (_) {}
      }

      // Safety check for app_notifications table
      try {
        await customStatement('''
          CREATE TABLE IF NOT EXISTS app_notifications (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            entity_id TEXT,
            title TEXT NOT NULL,
            body TEXT NOT NULL,
            send_at INTEGER NOT NULL,
            sent INTEGER NOT NULL DEFAULT 0
          )
        ''');
      } catch (e) {
        log('Error creating app_notifications table: $e');
      }

      // Safety check for attendance_settings table
      try {
        await customStatement('''
          CREATE TABLE IF NOT EXISTS attendance_settings (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            setting_key TEXT NOT NULL UNIQUE,
            setting_value TEXT NOT NULL,
            description TEXT,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
      } catch (e) {
        log('Error creating attendance_settings table: $e');
      }

      // Safety check for staff_table schedule columns
      try {
        await customStatement(
          'ALTER TABLE staff_table ADD COLUMN work_schedule_start TEXT',
        );
      } catch (_) {}
      try {
        await customStatement(
          'ALTER TABLE staff_table ADD COLUMN work_schedule_end TEXT',
        );
      } catch (_) {}
      try {
        await customStatement(
          'ALTER TABLE staff_table ADD COLUMN work_days TEXT',
        );
      } catch (_) {}
      try {
        await customStatement(
          'ALTER TABLE staff_table ADD COLUMN weekend_day TEXT',
        );
      } catch (_) {}
      try {
        await customStatement(
          'ALTER TABLE staff_table ADD COLUMN use_default_schedule INTEGER NOT NULL DEFAULT 1',
        );
      } catch (_) {}

      // Safety check for biometric attendance tables
      try {
        await customStatement('''
          CREATE TABLE IF NOT EXISTS biometric_devices (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            device_code TEXT NOT NULL UNIQUE,
            name TEXT NOT NULL,
            vendor TEXT,
            model TEXT,
            connection_type TEXT NOT NULL,
            ip_address TEXT,
            port INTEGER,
            serial_number TEXT,
            location TEXT,
            auth_token TEXT,
            is_active INTEGER NOT NULL DEFAULT 1,
            last_sync_at INTEGER,
            last_sync_status TEXT,
            last_sync_error TEXT,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
      } catch (e) {
        log('Error creating biometric_devices table: $e');
      }

      try {
        await customStatement('''
          CREATE TABLE IF NOT EXISTS staff_biometric_mappings (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            staff_id TEXT NOT NULL,
            device_id INTEGER NOT NULL REFERENCES biometric_devices(id),
            external_user_id TEXT NOT NULL,
            card_number TEXT,
            finger_index INTEGER,
            template_ref TEXT,
            enrollment_status TEXT NOT NULL,
            is_primary INTEGER NOT NULL DEFAULT 0,
            enrolled_at INTEGER,
            created_at INTEGER NOT NULL,
            updated_at INTEGER NOT NULL
          )
        ''');
      } catch (e) {
        log('Error creating staff_biometric_mappings table: $e');
      }

      try {
        await customStatement('''
          CREATE TABLE IF NOT EXISTS attendance_raw_events (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            device_id INTEGER NOT NULL REFERENCES biometric_devices(id),
            external_user_id TEXT NOT NULL,
            event_time INTEGER NOT NULL,
            event_type TEXT,
            raw_payload TEXT,
            sync_batch_id TEXT,
            dedup_hash TEXT NOT NULL UNIQUE,
            status TEXT NOT NULL,
            matched_staff_id TEXT,
            resulting_attendance_id INTEGER,
            error_message TEXT,
            created_at INTEGER NOT NULL,
            processed_at INTEGER
          )
        ''');
      } catch (e) {
        log('Error creating attendance_raw_events table: $e');
      }

      try {
        await customStatement('''
          CREATE TABLE IF NOT EXISTS attendance_sync_logs (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            device_id INTEGER NOT NULL,
            sync_batch_id TEXT NOT NULL,
            started_at INTEGER NOT NULL,
            finished_at INTEGER,
            status TEXT NOT NULL,
            events_fetched INTEGER NOT NULL DEFAULT 0,
            events_matched INTEGER NOT NULL DEFAULT 0,
            events_unmatched INTEGER NOT NULL DEFAULT 0,
            events_duplicate INTEGER NOT NULL DEFAULT 0,
            error_message TEXT,
            triggered_by TEXT
          )
        ''');
      } catch (e) {
        log('Error creating attendance_sync_logs table: $e');
      }

      // Performance indexes for attendance_raw_events
      try {
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_raw_events_status ON attendance_raw_events(status)',
        );
      } catch (e) {
        log('Error creating idx_raw_events_status: $e');
      }

      try {
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_raw_events_device_status ON attendance_raw_events(device_id, status)',
        );
      } catch (e) {
        log('Error creating idx_raw_events_device_status: $e');
      }

      try {
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_sync_logs_device ON attendance_sync_logs(device_id)',
        );
      } catch (e) {
        log('Error creating idx_sync_logs_device: $e');
      }

      // Safety check for critical columns on existing tables
      await _ensureCriticalColumnsInBeforeOpen();

      // Safety check for staff-related tables (missing in some DBs)
      await _ensureStaffTablesSafetyCheck();

      // Safety check for cash custody tables
      try {
        await customStatement('''
          CREATE TABLE IF NOT EXISTS cash_custodies (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            custody_number TEXT NOT NULL UNIQUE,
            staff_id TEXT NOT NULL,
            staff_name TEXT NOT NULL,
            date INTEGER NOT NULL,
            amount REAL NOT NULL,
            description TEXT,
            total_expenses REAL NOT NULL DEFAULT 0.0,
            remaining_amount REAL NOT NULL,
            status TEXT NOT NULL DEFAULT 'open',
            settled_at INTEGER,
            settled_by TEXT,
            notes TEXT,
            created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now') * 1000),
            updated_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now') * 1000)
          )
        ''');
      } catch (e) {
        log('Error ensuring cash_custodies table: $e');
      }

      try {
        await customStatement('''
          CREATE TABLE IF NOT EXISTS custody_expenses (
            id INTEGER PRIMARY KEY AUTOINCREMENT,
            custody_id INTEGER NOT NULL REFERENCES cash_custodies(id),
            date INTEGER NOT NULL DEFAULT (strftime('%s', 'now') * 1000),
            description TEXT NOT NULL,
            amount REAL NOT NULL,
            notes TEXT,
            created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now') * 1000)
          )
        ''');
      } catch (e) {
        log('Error ensuring custody_expenses table: $e');
      }
    },
  );

  Future<void> _runLegacyMigrations(Migrator m, int from) async {
    // Grouped legacy column additions
    if (from < 10) {
      try {
        await customStatement('ALTER TABLE products ADD COLUMN unit TEXT');
        await customStatement('ALTER TABLE products ADD COLUMN category TEXT');
        await customStatement('ALTER TABLE products ADD COLUMN barcode TEXT');
        await customStatement(
          'ALTER TABLE products ADD COLUMN status TEXT DEFAULT "Active"',
        );

        await customStatement('ALTER TABLE customers ADD COLUMN phone TEXT');
        await customStatement('ALTER TABLE customers ADD COLUMN address TEXT');
        await customStatement(
          'ALTER TABLE customers ADD COLUMN status TEXT DEFAULT "Active"',
        );

        await customStatement(
          'ALTER TABLE invoices ADD COLUMN payment_method TEXT DEFAULT "cash"',
        );
        await customStatement(
          'ALTER TABLE invoices ADD COLUMN paid_amount REAL DEFAULT 0.0',
        );
        await customStatement(
          'ALTER TABLE invoices ADD COLUMN status TEXT DEFAULT "pending"',
        );
        await customStatement(
          'ALTER TABLE invoices ADD COLUMN invoice_number TEXT',
        );
      } catch (e) {
        log('Legacy migration warning: $e');
      }
    }

    if (from < 15) {
      try {
        await m.createTable(days);
        await m.createTable(expenses);
      } catch (e) {
        log('Legacy table creation warning: $e');
      }
    }

    if (from < 20) {
      try {
        await m.createTable(purchases);
        await m.createTable(purchaseItems);
        await m.createTable(creditPayments);
        await m.createTable(employees);
      } catch (e) {
        log('Legacy table creation warning v20: $e');
      }
    }
  }

  Future<void> _runIntermediateMigrations(Migrator m, int from) async {
    if (from < 23) {
      try {
        await m.createTable(suppliers);
        await m.createTable(ledgerTransactions);
      } catch (e) {
        log('Intermediate migration warning: $e');
      }
    }

    if (from < 30) {
      try {
        await m.createTable(enhancedSuppliers);
        await m.createTable(enhancedPurchases);
        await m.createTable(enhancedPurchaseItems);
        await m.createTable(supplierPayments);
      } catch (e) {
        log('Intermediate migration warning v30: $e');
      }
    }
  }

  Future<void> _runModernMigrations(Migrator m, int from) async {
    if (from < 32) {
      for (final migration in [
        () => m.createTable(inventoryMovements),
        () => m.createTable(auditLog),
      ]) {
        try {
          await migration();
        } catch (e) {
          log('Migration warning (v32): $e');
        }
      }
    }

    if (from < 33) {
      try {
        await m.createTable(users);
        final adminPassword = _hashPassword('admin123');
        await customStatement(
          "INSERT INTO users (username, password, full_name, role, is_active, created_at, updated_at) "
          "VALUES ('admin', ?, 'مدير النظام', 'admin', 1, datetime('now'), datetime('now'))",
          [adminPassword],
        );
      } catch (e) {
        log('User table migration warning: $e');
      }
    }

    if (from < 35) {
      for (final migration in [
        () => m.createTable(staffTable),
        () => m.createTable(attendanceTable),
        () => m.createTable(vacations),
        () => m.createTable(staffAdvances),
        () => m.createTable(payrollTable),
        () => m.createTable(rewardsPenalties),
        () => m.createTable(performanceReviews),
        () => m.createTable(staffDocuments),
      ]) {
        try {
          await migration();
        } catch (e) {
          log('Migration warning (v35): $e');
        }
      }
    }

    if (from < 37) {
      try {
        await m.createTable(appNotifications);
      } catch (e) {
        log('Notifications table migration warning: $e');
      }
    }

    if (from < 38) {
      try {
        await customStatement(
          'ALTER TABLE users ADD COLUMN failed_attempts INTEGER DEFAULT 0',
        );
        await customStatement(
          'ALTER TABLE users ADD COLUMN locked_until INTEGER',
        );
        await customStatement(
          'ALTER TABLE users ADD COLUMN custom_permissions TEXT',
        );
        await customStatement('ALTER TABLE users ADD COLUMN email TEXT');
        await customStatement('ALTER TABLE users ADD COLUMN phone TEXT');
      } catch (e) {
        log('User security columns migration warning: $e');
      }
    }
  }

  /// Ensures staff-related tables exist (fresh installs only run [onCreate], not [onUpgrade]).

  /// Migration v40 — adds new tables and columns
  Future<void> _runV40Migrations(Migrator m) async {
    // 1. New columns on existing tables
    final columnMigrations = [
      // Products
      'ALTER TABLE products ADD COLUMN cost_price REAL',
      // InvoiceItems
      'ALTER TABLE invoice_items ADD COLUMN discount REAL DEFAULT 0',
      'ALTER TABLE invoice_items ADD COLUMN commission REAL DEFAULT 0',
      'ALTER TABLE invoice_items ADD COLUMN unit_cost_at_time REAL',
      // Invoices (void support)
      'ALTER TABLE invoices ADD COLUMN voided_at INTEGER',
      'ALTER TABLE invoices ADD COLUMN void_reason TEXT',
      'ALTER TABLE invoices ADD COLUMN voided_by TEXT',
      // Expenses
      'ALTER TABLE expenses ADD COLUMN user_id TEXT',
      'ALTER TABLE expenses ADD COLUMN day_id TEXT',
      // CashSessions
      'ALTER TABLE cash_sessions ADD COLUMN closing_balance REAL',
      'ALTER TABLE cash_sessions ADD COLUMN closing_cash REAL',
      'ALTER TABLE cash_sessions ADD COLUMN difference REAL',
      'ALTER TABLE cash_sessions ADD COLUMN total_sales REAL DEFAULT 0',
      'ALTER TABLE cash_sessions ADD COLUMN total_expenses REAL DEFAULT 0',
      'ALTER TABLE cash_sessions ADD COLUMN notes TEXT',
      // AuditLog
      'ALTER TABLE audit_log ADD COLUMN old_value TEXT',
      'ALTER TABLE audit_log ADD COLUMN new_value TEXT',
    ];

    for (final sql in columnMigrations) {
      try {
        await customStatement(sql);
      } catch (e) {
        log('v40 column migration warning (likely already exists): $e');
      }
    }

    // 2. New tables
    for (final migration in [
      () => m.createTable(invoicePayments),
      () => m.createTable(damagedItems),
      () => m.createTable(salesReturns),
      () => m.createTable(salesReturnItems),
    ]) {
      try {
        await migration();
      } catch (e) {
        log('v40 table creation warning: $e');
      }
    }

    // 3. Migrate existing invoice payments → InvoicePayments table
    // Invoices where paid_amount > 0 get a corresponding payment record
    try {
      await customStatement('''
        INSERT OR IGNORE INTO invoice_payments (invoice_id, payment_method, amount, paid_at)
        SELECT 
          id,
          CASE 
            WHEN payment_method = 'visa' THEN 'visa'
            WHEN payment_method = 'bank' THEN 'bank'
            WHEN payment_method = 'credit' THEN 'credit'
            ELSE 'cash'
          END,
          paid_amount,
          date
        FROM invoices
        WHERE paid_amount > 0
      ''');
      log('v40: Migrated existing invoice payments to InvoicePayments table');
    } catch (e) {
      log('v40 invoice payment migration warning: $e');
    }
  }

  /// Migration v41 — adds split payment columns and min stock level
  Future<void> _runV41Migrations(Migrator m) async {
    final columnMigrations = [
      'ALTER TABLE products ADD COLUMN min_stock_level INTEGER DEFAULT 0',
      'ALTER TABLE invoices ADD COLUMN cash_amount REAL DEFAULT 0',
      'ALTER TABLE invoices ADD COLUMN card_amount REAL DEFAULT 0',
      'ALTER TABLE invoices ADD COLUMN credit_amount REAL DEFAULT 0',
    ];

    for (final sql in columnMigrations) {
      try {
        await customStatement(sql);
      } catch (e) {
        log('V41 migration warning (column may exist): $e');
      }
    }
  }

  Future<void> _ensureMigrationLogTable() async {
    try {
      await customStatement('''
        CREATE TABLE IF NOT EXISTS _migration_log (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          version INTEGER NOT NULL,
          step TEXT NOT NULL,
          status TEXT NOT NULL,
          error TEXT,
          ran_at TEXT NOT NULL DEFAULT (datetime('now'))
        )
      ''');
    } catch (e) {
      log('CRITICAL: migration log table creation failed: $e');
    }
  }

  Future<void> _logMigrationStep(
    int version,
    String step,
    String status, {
    String? error,
  }) async {
    try {
      await customStatement(
        'INSERT INTO _migration_log (version, step, status, error) VALUES (?, ?, ?, ?)',
        [version, step, status, error],
      );
    } catch (e) {
      log(
        'WARNING: migration log insert failed (version=$version step=$step status=$status): $e',
      );
    }
  }

  /// Schema v42 — days audit trail columns
  Future<void> _runV42Migrations(Migrator m) async {
    await _logMigrationStep(42, 'days_audit_columns', 'started');
    try {
      final columns = [
        'ALTER TABLE days ADD COLUMN opened_by TEXT',
        'ALTER TABLE days ADD COLUMN closed_by TEXT',
        'ALTER TABLE days ADD COLUMN reopened_at TEXT',
        'ALTER TABLE days ADD COLUMN reopened_by TEXT',
      ];
      for (final sql in columns) {
        try {
          await customStatement(sql);
        } catch (e) {
          log('v42 migration warning (column may exist): $e');
        }
      }
      await _logMigrationStep(42, 'days_audit_columns', 'completed');
    } catch (e) {
      await _logMigrationStep(
        42,
        'days_audit_columns',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Schema v43 — payroll bonus/commission/incentives columns
  Future<void> _runV43Migrations(Migrator m) async {
    await _logMigrationStep(43, 'payroll_columns', 'started');
    try {
      final columns = [
        'ALTER TABLE payroll_table ADD COLUMN bonus REAL DEFAULT 0.0',
        'ALTER TABLE payroll_table ADD COLUMN commission REAL DEFAULT 0.0',
        'ALTER TABLE payroll_table ADD COLUMN incentives REAL DEFAULT 0.0',
        'ALTER TABLE payroll_table ADD COLUMN rewards_total REAL DEFAULT 0.0',
        'ALTER TABLE payroll_table ADD COLUMN penalties_total REAL DEFAULT 0.0',
        'ALTER TABLE payroll_table ADD COLUMN expense_ref_id TEXT',
      ];
      for (final sql in columns) {
        try {
          await customStatement(sql);
        } catch (e) {
          log('v43 migration warning (column may exist): $e');
        }
      }
      await _logMigrationStep(43, 'payroll_columns', 'completed');
    } catch (e) {
      await _logMigrationStep(
        43,
        'payroll_columns',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Schema v44 — attendance index + open-day trigger + cleanup
  Future<void> _runV44Migrations(Migrator m) async {
    await _logMigrationStep(44, 'attendance_index_trigger', 'started');
    try {
      // Cleanup: close duplicate open days before creating trigger
      try {
        await customStatement('''
          UPDATE days SET is_open = 0 WHERE id NOT IN (
            SELECT MIN(id) FROM days WHERE is_open = 1
          ) AND is_open = 1
        ''');
      } catch (e) {
        log('v44 cleanup warning: $e');
      }

      // Attendance index
      try {
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_attendance_staff ON attendance_table(staff_id)',
        );
      } catch (e) {
        log('v44 index warning: $e');
      }

      // Open-day prevention trigger
      try {
        await customStatement('''
          CREATE TRIGGER IF NOT EXISTS trg_prevent_multi_open
          BEFORE INSERT ON days
          WHEN NEW.is_open = 1
          BEGIN
            SELECT RAISE(ABORT, 'يوجد يوم مفتوح بالفعل')
            WHERE EXISTS (SELECT 1 FROM days WHERE is_open = 1);
          END
        ''');
      } catch (e) {
        log('v44 trigger warning: $e');
      }
      await _logMigrationStep(44, 'attendance_index_trigger', 'completed');
    } catch (e) {
      await _logMigrationStep(
        44,
        'attendance_index_trigger',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Schema v45 — partial unique index on open days
  Future<void> _runV45Migrations(Migrator m) async {
    await _logMigrationStep(45, 'days_partial_unique_index', 'started');
    try {
      await customStatement(
        'CREATE UNIQUE INDEX IF NOT EXISTS idx_days_one_open ON days(is_open) WHERE is_open = 1',
      );
      await _logMigrationStep(45, 'days_partial_unique_index', 'completed');
    } catch (e) {
      await _logMigrationStep(
        45,
        'days_partial_unique_index',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Schema v46 — ensure cash_sessions and damaged_items tables exist
  /// These tables were missing in some upgrades because they had no createTable migration
  Future<void> _runV46Migrations(Migrator m) async {
    await _logMigrationStep(46, 'ensure_missing_tables', 'started');

    // Create cash_sessions table if missing
    try {
      await m.createTable(cashSessions);
      log('v46: Created cash_sessions table');
    } catch (e) {
      log('v46: cash_sessions table likely already exists: $e');
    }

    // Create damaged_items table if missing
    try {
      await m.createTable(damagedItems);
      log('v46: Created damaged_items table');
    } catch (e) {
      log('v46: damaged_items table likely already exists: $e');
    }

    // Ensure critical columns that may have been missed in v40
    final missingColumns = [
      'ALTER TABLE products ADD COLUMN cost_price REAL',
      'ALTER TABLE products ADD COLUMN min_stock_level INTEGER DEFAULT 0',
      'ALTER TABLE suppliers ADD COLUMN opening_balance REAL DEFAULT 0',
      'ALTER TABLE customers ADD COLUMN opening_balance REAL DEFAULT 0',
      'ALTER TABLE customers ADD COLUMN total_debt REAL DEFAULT 0',
      'ALTER TABLE customers ADD COLUMN total_paid REAL DEFAULT 0',
    ];
    for (final sql in missingColumns) {
      try {
        await customStatement(sql);
        log('v46: Added missing column: $sql');
      } catch (_) {}
    }

    await _logMigrationStep(46, 'ensure_missing_tables', 'completed');
  }

  Future<void> _runV47Migrations(Migrator m) async {
    await _logMigrationStep(47, 'attendance_devices_integration', 'started');

    try {
      try {
        await m.createTable(biometricDevices);
        log('v47: Created biometric_devices table');
      } catch (e) {
        log('v47 warning biometric_devices: $e');
      }

      try {
        await m.createTable(staffBiometricMappings);
        log('v47: Created staff_biometric_mappings table');
      } catch (e) {
        log('v47 warning staff_biometric_mappings: $e');
      }

      try {
        await m.createTable(attendanceRawEvents);
        log('v47: Created attendance_raw_events table');
      } catch (e) {
        log('v47 warning attendance_raw_events: $e');
      }

      try {
        await m.createTable(attendanceSyncLogs);
        log('v47: Created attendance_sync_logs table');
      } catch (e) {
        log('v47 warning attendance_sync_logs: $e');
      }

      final attendanceColumns = [
        attendanceTable.source,
        attendanceTable.sourceDeviceId,
        attendanceTable.rawEventId,
        attendanceTable.overrideReason,
      ];

      for (final col in attendanceColumns) {
        try {
          await m.addColumn(attendanceTable, col);
          log('v47: Added column ${col.name} to attendance_table');
        } catch (e) {
          log('v47 warning attendance_table column ${col.name}: $e');
        }
      }

      // Add performance indexes for attendance_raw_events
      try {
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_raw_events_status ON attendance_raw_events(status)',
        );
        log('v47: Created index idx_raw_events_status');
      } catch (e) {
        log('v47 warning idx_raw_events_status: $e');
      }

      try {
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_raw_events_device_status ON attendance_raw_events(device_id, status)',
        );
        log('v47: Created index idx_raw_events_device_status');
      } catch (e) {
        log('v47 warning idx_raw_events_device_status: $e');
      }

      try {
        await m.database.customStatement(
          'CREATE INDEX IF NOT EXISTS idx_sync_logs_device ON attendance_sync_logs(device_id)',
        );
        log('v47: Created index idx_sync_logs_device');
      } catch (e) {
        log('v47 warning idx_sync_logs_device: $e');
      }

      await _logMigrationStep(
        47,
        'attendance_devices_integration',
        'completed',
      );
    } catch (e) {
      await _logMigrationStep(
        47,
        'attendance_devices_integration',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Schema v48 — attendance settings table + staff schedule columns
  Future<void> _runV48Migrations(Migrator m) async {
    await _logMigrationStep(48, 'attendance_settings_schedule', 'started');
    try {
      // 1. Create AttendanceSettings table
      try {
        await m.createTable(attendanceSettings);
        log('v48: Created attendance_settings table');
      } catch (e) {
        log('v48 warning attendance_settings: $e');
      }

      // 2. Add schedule columns to staff_table
      final scheduleColumns = [
        'ALTER TABLE staff_table ADD COLUMN work_schedule_start TEXT',
        'ALTER TABLE staff_table ADD COLUMN work_schedule_end TEXT',
        'ALTER TABLE staff_table ADD COLUMN work_days TEXT',
        'ALTER TABLE staff_table ADD COLUMN weekend_day TEXT',
        'ALTER TABLE staff_table ADD COLUMN use_default_schedule INTEGER NOT NULL DEFAULT 1',
      ];
      for (final sql in scheduleColumns) {
        try {
          await customStatement(sql);
          log('v48: $sql');
        } catch (e) {
          log('v48 warning (column may exist): $e');
        }
      }

      // 3. Insert default settings
      final now = DateTime.now();
      final nowMs = now.millisecondsSinceEpoch;
      try {
        await customStatement('''
          INSERT OR IGNORE INTO attendance_settings (setting_key, setting_value, description, created_at, updated_at)
          VALUES 
            ('default_work_start', '09:00', 'وقت بدء العمل الافتراضي', $nowMs, $nowMs),
            ('default_work_end', '17:00', 'وقت نهاية العمل الافتراضي', $nowMs, $nowMs),
            ('default_work_days', 'sun,mon,tue,wed,thu', 'أيام العمل الافتراضية', $nowMs, $nowMs),
            ('default_weekend', 'fri', 'يوم الإجازة الافتراضي', $nowMs, $nowMs),
            ('grace_period_minutes', '15', 'فترة السماح بالتأخير (دقائق)', $nowMs, $nowMs),
            ('overtime_threshold_hours', '8', 'ساعات العمل قبل حساب إضافي', $nowMs, $nowMs),
            ('late_penalty_amount', '0', 'مبلغ غرامة التأخير (0 = بدون)', $nowMs, $nowMs),
            ('absence_penalty_amount', '0', 'مبلغ غرامة الغياب (0 = بدون)', $nowMs, $nowMs),
            ('overtime_rate_multiplier', '1.5', 'مضاعف العمل الإضافي', $nowMs, $nowMs)
        ''');
        log('v48: Inserted default attendance settings');
      } catch (e) {
        log('v48 warning (default settings): $e');
      }

      await _logMigrationStep(48, 'attendance_settings_schedule', 'completed');
    } catch (e) {
      await _logMigrationStep(
        48,
        'attendance_settings_schedule',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Schema v49 — برنيكه (returnable containers) support
  Future<void> _runV49Migrations(Migrator m) async {
    await _logMigrationStep(49, 'barneka_containers', 'started');
    try {
      // 1. Add barneka flag to products
      try {
        await customStatement(
          'ALTER TABLE products ADD COLUMN barneka INTEGER NOT NULL DEFAULT 0',
        );
        log('v49: Added barneka column to products');
      } catch (e) {
        log('v49 warning (barneka column may exist): $e');
      }

      // 2. Create customer_containers table
      try {
        await m.createTable(customerContainers);
        log('v49: Created customer_containers table');
      } catch (e) {
        log('v49 warning customer_containers: $e');
      }

      await _logMigrationStep(49, 'barneka_containers', 'completed');
    } catch (e) {
      await _logMigrationStep(
        49,
        'barneka_containers',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Schema v50 — allow walk-in (cash) sales in customer_containers
  /// by dropping the strict FK to customers and using a nullable customer_id
  /// with a UNIQUE(product_id, customer_id) constraint. Existing data is kept.
  Future<void> _runV50Migrations(Migrator m) async {
    await _logMigrationStep(50, 'barneka_walkin', 'started');
    try {
      try {
        await customStatement('''
          CREATE TABLE customer_containers_new (
            product_id INTEGER NOT NULL REFERENCES products(id),
            customer_id TEXT NOT NULL,
            quantity_out INTEGER NOT NULL DEFAULT 0,
            quantity_returned INTEGER NOT NULL DEFAULT 0,
            date INTEGER,
            note TEXT,
            updated_at INTEGER,
            PRIMARY KEY (product_id, customer_id)
          )
        ''');
        await customStatement('''
          INSERT INTO customer_containers_new
            (id, product_id, customer_id, quantity_out, quantity_returned, date, note, updated_at)
          SELECT
            id, product_id, customer_id, quantity_out, quantity_returned, date, note, updated_at
          FROM customer_containers
        ''');
        await customStatement('DROP TABLE customer_containers');
        await customStatement(
          'ALTER TABLE customer_containers_new RENAME TO customer_containers',
        );
        log('v50: Recreated customer_containers without customers FK');
      } catch (e) {
        log('v50 warning (customer_containers recreate): $e');
      }

      await _logMigrationStep(50, 'barneka_walkin', 'completed');
    } catch (e) {
      await _logMigrationStep(
        50,
        'barneka_walkin',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  Future<void> _fixPurchaseAmountTypes() async {
    try {
      log(' Fixing amount types in purchases table...');

      // Check current schema
      final result = await customSelect('PRAGMA table_info(purchases)').get();

      bool needsFix = false;
      for (final row in result) {
        final columnName = row.data['name'] as String;
        final columnType = row.data['type'] as String;
        if ((columnName == 'total_amount' || columnName == 'paid_amount') &&
            columnType.toUpperCase().contains('INTEGER')) {
          needsFix = true;
          log('Found $columnName with INTEGER type, needs conversion to REAL');
        }
      }

      if (!needsFix) {
        log(' Amount columns already have correct REAL type');
        return;
      }

      log(' Converting INTEGER amount columns to REAL...');

      // 1. Create new table with correct schema
      await customStatement('''
        CREATE TABLE purchases_v2 (
          id INTEGER PRIMARY KEY,
          supplier_id TEXT,
          invoice_number TEXT,
          description TEXT,
          total_amount REAL,
          paid_amount REAL,
          payment_method TEXT,
          status TEXT,
          purchase_date TEXT,
          created_at TEXT,
          notes TEXT,
          created_by TEXT,
          is_deleted INTEGER DEFAULT 0
        )
      ''');

      // 2. Copy data with type conversion
      await customStatement('''
        INSERT INTO purchases_v2
        SELECT 
          id, supplier_id, invoice_number, description, 
          CAST(total_amount AS REAL), CAST(paid_amount AS REAL),
          payment_method, status, purchase_date, created_at, 
          notes, created_by, is_deleted
        FROM purchases
      ''');

      // 3. Drop old table
      await customStatement('DROP TABLE purchases');

      // 4. Rename new table
      await customStatement('ALTER TABLE purchases_v2 RENAME TO purchases');

      log(' Amount types fixed successfully');
    } catch (e) {
      log(' Error fixing amount types: $e');
    }
  }

  Future<void> _ensureStaffTables(Migrator m) async {
    final staffTablesList = [
      staffTable,
      attendanceTable,
      vacations,
      staffAdvances,
      payrollTable,
      rewardsPenalties,
      performanceReviews,
      staffDocuments,
    ];

    for (final table in staffTablesList) {
      try {
        await m.createTable(table as TableInfo);
        log('Created table');
      } catch (e) {
        // Table probably already exists
      }
    }
  }

  Future<void> _ensureCriticalColumns(Migrator m) async {
    // Critical columns for existing tables
    final columnChecks = [
      {'table': 'invoices', 'column': 'customer_id', 'type': 'TEXT'},
      {
        'table': 'invoices',
        'column': 'total_amount',
        'type': 'REAL DEFAULT 0.0',
      },
      {
        'table': 'invoices',
        'column': 'paid_amount',
        'type': 'REAL DEFAULT 0.0',
      },
      {
        'table': 'invoices',
        'column': 'status',
        'type': 'TEXT DEFAULT "pending"',
      },
      {
        'table': 'customers',
        'column': 'status',
        'type': 'TEXT DEFAULT "Active"',
      },
      {'table': 'customers', 'column': 'created_at', 'type': 'INTEGER'},
      {'table': 'products', 'column': 'cost_price', 'type': 'REAL'},
      {
        'table': 'products',
        'column': 'min_stock_level',
        'type': 'INTEGER DEFAULT 0',
      },
      {
        'table': 'products',
        'column': 'barneka',
        'type': 'INTEGER NOT NULL DEFAULT 0',
      },
      {
        'table': 'invoice_items',
        'column': 'discount',
        'type': 'REAL DEFAULT 0',
      },
      {
        'table': 'invoice_items',
        'column': 'commission',
        'type': 'REAL DEFAULT 0',
      },
      {'table': 'invoice_items', 'column': 'unit_cost_at_time', 'type': 'REAL'},
      {'table': 'attendance_table', 'column': 'source', 'type': 'TEXT'},
      {
        'table': 'attendance_table',
        'column': 'source_device_id',
        'type': 'INTEGER',
      },
      {
        'table': 'attendance_table',
        'column': 'raw_event_id',
        'type': 'INTEGER',
      },
      {
        'table': 'attendance_table',
        'column': 'override_reason',
        'type': 'TEXT',
      },
      // v72 baseline attendance/payroll columns - safety net for databases
      // whose migration log predates v72.
      {
        'table': 'attendance_table',
        'column': 'excused',
        'type': 'INTEGER NOT NULL DEFAULT 0',
      },
      {
        'table': 'attendance_table',
        'column': 'excused_hours',
        'type': 'REAL NOT NULL DEFAULT 0.0',
      },
      {
        'table': 'attendance_table',
        'column': 'permission_hours',
        'type': 'REAL NOT NULL DEFAULT 0.0',
      },
      {
        'table': 'attendance_table',
        'column': 'late_minutes',
        'type': 'INTEGER NOT NULL DEFAULT 0',
      },
      {
        'table': 'payroll_table',
        'column': 'late_hours',
        'type': 'REAL NOT NULL DEFAULT 0.0',
      },
      {
        'table': 'payroll_table',
        'column': 'permission_hours',
        'type': 'REAL NOT NULL DEFAULT 0.0',
      },
      {
        'table': 'payroll_table',
        'column': 'permission_deduction',
        'type': 'REAL NOT NULL DEFAULT 0.0',
      },
      {'table': 'audit_log', 'column': 'old_value', 'type': 'TEXT'},
      {'table': 'audit_log', 'column': 'new_value', 'type': 'TEXT'},
      // Invoice void support columns
      {'table': 'invoices', 'column': 'voided_at', 'type': 'INTEGER'},
      {'table': 'invoices', 'column': 'void_reason', 'type': 'TEXT'},
      {'table': 'invoices', 'column': 'voided_by', 'type': 'TEXT'},
      // Expenses extra columns
      {'table': 'expenses', 'column': 'user_id', 'type': 'TEXT'},
      {'table': 'expenses', 'column': 'day_id', 'type': 'TEXT'},
      // Multi-device sync columns (v53)
      {'table': 'products', 'column': 'sync_id', 'type': 'TEXT'},
      {'table': 'products', 'column': 'created_at', 'type': 'INTEGER'},
      {'table': 'products', 'column': 'updated_at', 'type': 'INTEGER'},
      {'table': 'invoices', 'column': 'sync_id', 'type': 'TEXT'},
      {'table': 'invoices', 'column': 'created_at', 'type': 'INTEGER'},
      {'table': 'invoices', 'column': 'updated_at', 'type': 'INTEGER'},
      {'table': 'invoice_items', 'column': 'sync_id', 'type': 'TEXT'},
      {'table': 'invoice_items', 'column': 'created_at', 'type': 'INTEGER'},
      {'table': 'invoice_items', 'column': 'updated_at', 'type': 'INTEGER'},
      // Schema v80 unified foundation columns
      {'table': 'staff_biometric_mappings', 'column': 'device_user_name', 'type': 'TEXT'},
      {'table': 'invoice_items', 'column': 'variant_id', 'type': 'INTEGER REFERENCES product_variants(id)'},
      {'table': 'sales_return_items', 'column': 'variant_id', 'type': 'INTEGER REFERENCES product_variants(id)'},
      {'table': 'staff_advances', 'column': 'paid_amount', 'type': 'REAL NOT NULL DEFAULT 0.0'},
      {'table': 'staff_advances', 'column': 'deduct_on_period', 'type': 'TEXT'},
    ];

    for (final check in columnChecks) {
      try {
        await customStatement(
          'ALTER TABLE ${check['table']} ADD COLUMN ${check['column']} ${check['type']}',
        );
        log('Ensured column ${check['column']} in ${check['table']}');
      } catch (e) {
        // Ignore — column already exists
      }
    }

    // Multi-device sync outbox table (idempotent safety net, same columns as
    // SyncQueue class in tables/sync_queue_table.dart).
    await _ensureSyncQueueTableIfMissing();
  }

  Future<void> _ensureCriticalColumnsInBeforeOpen() async {
    final columnChecks = [
      {'table': 'products', 'column': 'cost_price', 'type': 'REAL'},
      {
        'table': 'products',
        'column': 'min_stock_level',
        'type': 'INTEGER DEFAULT 0',
      },
      {
        'table': 'products',
        'column': 'barneka',
        'type': 'INTEGER NOT NULL DEFAULT 0',
      },
      {'table': 'invoices', 'column': 'customer_id', 'type': 'TEXT'},
      {
        'table': 'invoices',
        'column': 'total_amount',
        'type': 'REAL DEFAULT 0.0',
      },
      {
        'table': 'invoices',
        'column': 'paid_amount',
        'type': 'REAL DEFAULT 0.0',
      },
      {
        'table': 'invoices',
        'column': 'status',
        'type': 'TEXT DEFAULT "pending"',
      },
      {
        'table': 'customers',
        'column': 'status',
        'type': 'TEXT DEFAULT "Active"',
      },
      {'table': 'customers', 'column': 'created_at', 'type': 'INTEGER'},
      {
        'table': 'invoice_items',
        'column': 'discount',
        'type': 'REAL DEFAULT 0',
      },
      {
        'table': 'invoice_items',
        'column': 'commission',
        'type': 'REAL DEFAULT 0',
      },
      {'table': 'invoice_items', 'column': 'unit_cost_at_time', 'type': 'REAL'},
      {'table': 'attendance_table', 'column': 'source', 'type': 'TEXT'},
      {
        'table': 'attendance_table',
        'column': 'source_device_id',
        'type': 'INTEGER',
      },
      {
        'table': 'attendance_table',
        'column': 'raw_event_id',
        'type': 'INTEGER',
      },
      {
        'table': 'attendance_table',
        'column': 'override_reason',
        'type': 'TEXT',
      },
      {'table': 'audit_log', 'column': 'old_value', 'type': 'TEXT'},
      {'table': 'audit_log', 'column': 'new_value', 'type': 'TEXT'},
      // Invoice void support columns
      {'table': 'invoices', 'column': 'voided_at', 'type': 'INTEGER'},
      {'table': 'invoices', 'column': 'void_reason', 'type': 'TEXT'},
      {'table': 'invoices', 'column': 'voided_by', 'type': 'TEXT'},
      // Expenses extra columns
      {'table': 'expenses', 'column': 'user_id', 'type': 'TEXT'},
      {'table': 'expenses', 'column': 'day_id', 'type': 'TEXT'},
      // Cash session day-close settlement (v52)
      {'table': 'cash_sessions', 'column': 'settlement_amount', 'type': 'REAL'},
      // Multi-device sync columns (v53)
      {'table': 'products', 'column': 'sync_id', 'type': 'TEXT'},
      {'table': 'products', 'column': 'created_at', 'type': 'INTEGER'},
      {'table': 'products', 'column': 'updated_at', 'type': 'INTEGER'},
      {'table': 'invoices', 'column': 'sync_id', 'type': 'TEXT'},
      {'table': 'invoices', 'column': 'created_at', 'type': 'INTEGER'},
      {'table': 'invoices', 'column': 'updated_at', 'type': 'INTEGER'},
      {'table': 'invoice_items', 'column': 'sync_id', 'type': 'TEXT'},
      {'table': 'invoice_items', 'column': 'created_at', 'type': 'INTEGER'},
      {'table': 'invoice_items', 'column': 'updated_at', 'type': 'INTEGER'},
      // Payroll table columns (v43, v56, and runtime safety for existing client DBs)
      {'table': 'payroll_table', 'column': 'bonus', 'type': 'REAL DEFAULT 0.0'},
      {
        'table': 'payroll_table',
        'column': 'commission',
        'type': 'REAL DEFAULT 0.0',
      },
      {
        'table': 'payroll_table',
        'column': 'incentives',
        'type': 'REAL DEFAULT 0.0',
      },
      {
        'table': 'payroll_table',
        'column': 'rewards_total',
        'type': 'REAL DEFAULT 0.0',
      },
      {
        'table': 'payroll_table',
        'column': 'penalties_total',
        'type': 'REAL DEFAULT 0.0',
      },
      {'table': 'payroll_table', 'column': 'expense_ref_id', 'type': 'TEXT'},
      {
        'table': 'payroll_table',
        'column': 'late_days',
        'type': 'INTEGER DEFAULT 0',
      },
      {
        'table': 'payroll_table',
        'column': 'late_deduction',
        'type': 'REAL DEFAULT 0.0',
      },
      {'table': 'payroll_table', 'column': 'notes', 'type': 'TEXT'},
      {'table': 'payroll_table', 'column': 'payment_date', 'type': 'INTEGER'},
      {'table': 'payroll_table', 'column': 'payment_method', 'type': 'TEXT'},
      {
        'table': 'payroll_table',
        'column': 'transaction_reference',
        'type': 'TEXT',
      },
      {'table': 'payroll_table', 'column': 'approved_by', 'type': 'TEXT'},
      {'table': 'payroll_table', 'column': 'approved_at', 'type': 'INTEGER'},
      // Attendance table extra columns
      {
        'table': 'attendance_table',
        'column': 'overtime_hours',
        'type': 'REAL DEFAULT 0',
      },
      {'table': 'attendance_table', 'column': 'approved_by', 'type': 'TEXT'},
      {'table': 'attendance_table', 'column': 'approved_at', 'type': 'INTEGER'},
      {'table': 'attendance_table', 'column': 'leave_type', 'type': 'TEXT'},
      {'table': 'attendance_table', 'column': 'notes', 'type': 'TEXT'},
      {
        'table': 'attendance_table',
        'column': 'check_in_location',
        'type': 'TEXT',
      },
      {
        'table': 'attendance_table',
        'column': 'check_out_location',
        'type': 'TEXT',
      },
      {'table': 'attendance_table', 'column': 'working_hours', 'type': 'REAL'},
      // Staff table schedule & profile columns
      {
        'table': 'staff_table',
        'column': 'is_active',
        'type': 'INTEGER DEFAULT 1',
      },
      {'table': 'staff_table', 'column': 'work_schedule_start', 'type': 'TEXT'},
      {'table': 'staff_table', 'column': 'work_schedule_end', 'type': 'TEXT'},
      {'table': 'staff_table', 'column': 'work_days', 'type': 'TEXT'},
      {'table': 'staff_table', 'column': 'weekend_day', 'type': 'TEXT'},
      {
        'table': 'staff_table',
        'column': 'use_default_schedule',
        'type': 'INTEGER DEFAULT 1',
      },
      {'table': 'staff_table', 'column': 'bank_name', 'type': 'TEXT'},
      {'table': 'staff_table', 'column': 'bank_account', 'type': 'TEXT'},
      {'table': 'staff_table', 'column': 'emergency_contact', 'type': 'TEXT'},
      {'table': 'staff_table', 'column': 'emergency_phone', 'type': 'TEXT'},
      {'table': 'staff_table', 'column': 'notes', 'type': 'TEXT'},
      {'table': 'staff_table', 'column': 'hourly_rate', 'type': 'REAL'},
      {
        'table': 'staff_table',
        'column': 'contract_end_date',
        'type': 'INTEGER',
      },
      {'table': 'staff_table', 'column': 'department', 'type': 'TEXT'},
      {'table': 'staff_table', 'column': 'national_id', 'type': 'TEXT'},
      {'table': 'staff_table', 'column': 'phone', 'type': 'TEXT'},
      {'table': 'staff_table', 'column': 'email', 'type': 'TEXT'},
      {'table': 'staff_table', 'column': 'address', 'type': 'TEXT'},
      // Staff advances extra columns
      {'table': 'staff_advances', 'column': 'rejection_reason', 'type': 'TEXT'},
      {'table': 'staff_advances', 'column': 'payment_method', 'type': 'TEXT'},
      {
        'table': 'staff_advances',
        'column': 'transaction_reference',
        'type': 'TEXT',
      },
      {
        'table': 'staff_advances',
        'column': 'installment_months',
        'type': 'INTEGER',
      },
      {
        'table': 'staff_advances',
        'column': 'monthly_deduction',
        'type': 'REAL',
      },
      {'table': 'staff_advances', 'column': 'approved_by', 'type': 'TEXT'},
      {'table': 'staff_advances', 'column': 'approved_at', 'type': 'INTEGER'},
      {'table': 'staff_advances', 'column': 'payment_date', 'type': 'INTEGER'},
      {'table': 'staff_advances', 'column': 'reason', 'type': 'TEXT'},
      // Vacations extra columns
      {'table': 'vacations', 'column': 'rejection_reason', 'type': 'TEXT'},
      {
        'table': 'vacations',
        'column': 'contact_during_vacation',
        'type': 'TEXT',
      },
      {'table': 'vacations', 'column': 'handover_to', 'type': 'TEXT'},
      {'table': 'vacations', 'column': 'approved_by', 'type': 'TEXT'},
      {'table': 'vacations', 'column': 'approved_at', 'type': 'INTEGER'},
      {'table': 'vacations', 'column': 'reason', 'type': 'TEXT'},
      // Rewards & penalties extra columns
      {'table': 'rewards_penalties', 'column': 'description', 'type': 'TEXT'},
      {'table': 'rewards_penalties', 'column': 'amount', 'type': 'REAL'},
      {
        'table': 'rewards_penalties',
        'column': 'expiry_date',
        'type': 'INTEGER',
      },
      {'table': 'rewards_penalties', 'column': 'evidence', 'type': 'TEXT'},
      {'table': 'rewards_penalties', 'column': 'notes', 'type': 'TEXT'},
    ];
    for (final check in columnChecks) {
      try {
        await customStatement(
          'ALTER TABLE ${check['table']} ADD COLUMN ${check['column']} ${check['type']}',
        );
      } catch (_) {}
    }

    await _ensureSyncQueueTableIfMissing();
  }

  /// Idempotent safety net that creates the sync outbox table when it is
  /// missing (mirrors the SyncQueue class in tables/sync_queue_table.dart,
  /// including the v54 `device_name` column). Also backfills sync ids for any
  /// rows that were left without them by an interrupted v53 migration.
  Future<void> _ensureSyncQueueTableIfMissing() async {
    try {
      await customStatement('''
        CREATE TABLE IF NOT EXISTS sync_queue (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          table_ref TEXT NOT NULL,
          record_sync_id TEXT NOT NULL,
          operation TEXT NOT NULL,
          payload_json TEXT NOT NULL,
          created_at INTEGER NOT NULL DEFAULT (strftime('%s','now') * 1000),
          synced_at INTEGER,
          retry_count INTEGER NOT NULL DEFAULT 0,
          last_error TEXT,
          device_name TEXT
        )
      ''');
    } catch (e) {
      log('Ensure sync_queue table warning: $e');
    }

    for (final table in const ['products', 'invoices', 'invoice_items']) {
      try {
        final ids = await customSelect(
          'SELECT id FROM $table WHERE sync_id IS NULL',
        ).get();
        for (final row in ids) {
          final id = row.data['id'];
          if (id is! int) continue;
          await customUpdate(
            'UPDATE $table SET sync_id = ? WHERE id = ?',
            variables: [
              Variable.withString(const Uuid().v4()),
              Variable.withInt(id),
            ],
          );
        }
      } catch (e) {
        log('Ensure sync_id backfill warning for $table: $e');
      }
    }
  }

  Future<void> _ensureStaffTablesSafetyCheck() async {
    final tables = {
      'staff_table': '''
        CREATE TABLE IF NOT EXISTS staff_table (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          staff_id TEXT NOT NULL UNIQUE,
          name TEXT NOT NULL,
          national_id TEXT,
          phone TEXT,
          email TEXT,
          address TEXT,
          position TEXT NOT NULL,
          department TEXT,
          employment_type TEXT NOT NULL,
          basic_salary REAL NOT NULL,
          hourly_rate REAL,
          hire_date INTEGER NOT NULL,
          contract_end_date INTEGER,
          status TEXT NOT NULL,
          bank_name TEXT,
          bank_account TEXT,
          emergency_contact TEXT,
          emergency_phone TEXT,
          notes TEXT,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL,
          is_active INTEGER NOT NULL DEFAULT 1 CHECK (is_active IN (0, 1)),
          work_schedule_start TEXT,
          work_schedule_end TEXT,
          work_days TEXT,
          weekend_day TEXT,
          use_default_schedule INTEGER NOT NULL DEFAULT 1
        )
      ''',
      'attendance_table': '''
        CREATE TABLE IF NOT EXISTS attendance_table (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          staff_id TEXT NOT NULL,
          date INTEGER NOT NULL,
          check_in_time INTEGER,
          check_out_time INTEGER,
          check_in_location TEXT,
          check_out_location TEXT,
          working_hours REAL,
          status TEXT NOT NULL,
          leave_type TEXT,
          notes TEXT,
          overtime_hours REAL NOT NULL DEFAULT 0,
          approved_by TEXT,
          approved_at INTEGER,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''',
      'vacations': '''
        CREATE TABLE IF NOT EXISTS vacations (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          staff_id TEXT NOT NULL,
          vacation_type TEXT NOT NULL,
          start_date INTEGER NOT NULL,
          end_date INTEGER NOT NULL,
          total_days INTEGER NOT NULL,
          reason TEXT,
          status TEXT NOT NULL,
          approved_by TEXT,
          approved_at INTEGER,
          rejection_reason TEXT,
          contact_during_vacation TEXT,
          handover_to TEXT,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''',
      'staff_advances': '''
        CREATE TABLE IF NOT EXISTS staff_advances (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          staff_id TEXT NOT NULL,
          amount REAL NOT NULL,
          reason TEXT,
          request_date INTEGER NOT NULL,
          payment_date INTEGER,
          status TEXT NOT NULL,
          approved_by TEXT,
          approved_at INTEGER,
          rejection_reason TEXT,
          payment_method TEXT,
          transaction_reference TEXT,
          installment_months INTEGER,
          monthly_deduction REAL,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''',
      'payroll_table': '''
        CREATE TABLE IF NOT EXISTS payroll_table (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          staff_id TEXT NOT NULL,
          payroll_period TEXT NOT NULL,
          period_start INTEGER NOT NULL,
          period_end INTEGER NOT NULL,
          basic_salary REAL NOT NULL,
          overtime_hours REAL NOT NULL DEFAULT 0,
          overtime_rate REAL,
          overtime_pay REAL NOT NULL DEFAULT 0,
          allowances REAL NOT NULL DEFAULT 0,
          deductions REAL NOT NULL DEFAULT 0,
          advances REAL NOT NULL DEFAULT 0,
          taxes REAL NOT NULL DEFAULT 0,
          insurance REAL NOT NULL DEFAULT 0,
          other_deductions REAL NOT NULL DEFAULT 0,
          net_salary REAL NOT NULL,
          working_days INTEGER NOT NULL DEFAULT 0,
          present_days INTEGER NOT NULL DEFAULT 0,
          absent_days INTEGER NOT NULL DEFAULT 0,
          leave_days INTEGER NOT NULL DEFAULT 0,
          status TEXT NOT NULL,
          payment_date INTEGER,
          payment_method TEXT,
          transaction_reference TEXT,
          approved_by TEXT,
          approved_at INTEGER,
          notes TEXT,
          bonus REAL NOT NULL DEFAULT 0.0,
          commission REAL NOT NULL DEFAULT 0.0,
          incentives REAL NOT NULL DEFAULT 0.0,
          rewards_total REAL NOT NULL DEFAULT 0.0,
          penalties_total REAL NOT NULL DEFAULT 0.0,
          expense_ref_id TEXT,
          late_days INTEGER NOT NULL DEFAULT 0,
          late_deduction REAL NOT NULL DEFAULT 0.0,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''',
      'rewards_penalties': '''
        CREATE TABLE IF NOT EXISTS rewards_penalties (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          staff_id TEXT NOT NULL,
          type TEXT NOT NULL,
          category TEXT NOT NULL,
          title TEXT NOT NULL,
          description TEXT,
          amount REAL,
          incident_date INTEGER NOT NULL,
          issued_by TEXT NOT NULL,
          status TEXT NOT NULL,
          effective_date INTEGER NOT NULL,
          expiry_date INTEGER,
          evidence TEXT,
          notes TEXT,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''',
      'performance_reviews': '''
        CREATE TABLE IF NOT EXISTS performance_reviews (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          staff_id TEXT NOT NULL,
          review_period TEXT NOT NULL,
          review_date INTEGER NOT NULL,
          reviewer_id TEXT NOT NULL,
          overall_rating REAL NOT NULL,
          work_quality_rating REAL NOT NULL,
          productivity_rating REAL NOT NULL,
          teamwork_rating REAL NOT NULL,
          punctuality_rating REAL NOT NULL,
          initiative_rating REAL NOT NULL,
          strengths TEXT,
          weaknesses TEXT,
          goals TEXT,
          recommendations TEXT,
          employee_comments TEXT,
          status TEXT NOT NULL,
          acknowledged_at INTEGER,
          next_review_date INTEGER,
          action_plan TEXT,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''',
      'staff_documents': '''
        CREATE TABLE IF NOT EXISTS staff_documents (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          staff_id TEXT NOT NULL,
          document_type TEXT NOT NULL,
          document_name TEXT NOT NULL,
          file_path TEXT NOT NULL,
          file_name TEXT NOT NULL,
          file_type TEXT NOT NULL,
          file_size INTEGER NOT NULL,
          issue_date INTEGER,
          expiry_date INTEGER,
          issuing_authority TEXT,
          document_number TEXT,
          status TEXT NOT NULL,
          notes TEXT,
          created_at INTEGER NOT NULL,
          updated_at INTEGER NOT NULL
        )
      ''',
    };

    for (final entry in tables.entries) {
      try {
        await customStatement(entry.value);
      } catch (e) {
        log('Staff table safety check (${entry.key}): $e');
      }
    }
  }

  /// Schema v51 — vegetable shipments + empty barnika tracking tables.
  /// These tables are registered in @DriftDatabase so `m.createAll()` handles
  /// fresh installs. For upgrades we create them defensively (IF NOT EXISTS).
  Future<void> _runV51Migrations(Migrator m) async {
    await _logMigrationStep(
      51,
      'vegetable_shipments_barnika_tracking',
      'started',
    );
    try {
      // VegetableShipments table
      try {
        await m.createTable(vegetableShipments);
        log('v51: Created vegetable_shipments table');
      } catch (e) {
        log('v51: vegetable_shipments table likely already exists: $e');
      }

      // EmptyBarnikaTracking table
      try {
        await m.createTable(emptyBarnikaTracking);
        log('v51: Created empty_barnika_tracking table');
      } catch (e) {
        log('v51: empty_barnika_tracking table likely already exists: $e');
      }

      // shipmentId on Invoices (nullable FK, safe to add)
      try {
        await customStatement(
          'ALTER TABLE invoices ADD COLUMN shipment_id INTEGER REFERENCES vegetable_shipments(id)',
        );
        log('v51: Added shipment_id to invoices');
      } catch (e) {
        log('v51: invoices.shipment_id likely already exists: $e');
      }

      // shipmentId on InvoiceItems (nullable FK, safe to add)
      try {
        await customStatement(
          'ALTER TABLE invoice_items ADD COLUMN shipment_id INTEGER REFERENCES vegetable_shipments(id)',
        );
        log('v51: Added shipment_id to invoice_items');
      } catch (e) {
        log('v51: invoice_items.shipment_id likely already exists: $e');
      }

      await _logMigrationStep(
        51,
        'vegetable_shipments_barnika_tracking',
        'completed',
      );
    } catch (e) {
      await _logMigrationStep(
        51,
        'vegetable_shipments_barnika_tracking',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Schema v52 — nullable settlement_amount on cash_sessions for the
  /// vegetable flavor day-close settlement entry. Safe to re-run; column is
  /// nullable so existing rows are never affected.
  Future<void> _runV52Migrations(Migrator m) async {
    await _logMigrationStep(52, 'cash_sessions_settlement_amount', 'started');
    try {
      try {
        await customStatement(
          'ALTER TABLE cash_sessions ADD COLUMN settlement_amount REAL',
        );
        log('v52: Added settlement_amount to cash_sessions');
      } catch (e) {
        log('v52: cash_sessions.settlement_amount likely already exists: $e');
      }
      await _logMigrationStep(
        52,
        'cash_sessions_settlement_amount',
        'completed',
      );
    } catch (e) {
      await _logMigrationStep(
        52,
        'cash_sessions_settlement_amount',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  Future<void> _runV53Migrations(Migrator m) async {
    await _logMigrationStep(53, 'sync_columns_queue', 'started');
    try {
      // 1. Sync columns on the three int-PK tables (idempotent per column).
      for (final entry in const [
        ('products', 'sync_id', 'TEXT'),
        ('products', 'created_at', 'INTEGER'),
        ('products', 'updated_at', 'INTEGER'),
        ('invoices', 'sync_id', 'TEXT'),
        ('invoices', 'created_at', 'INTEGER'),
        ('invoices', 'updated_at', 'INTEGER'),
        ('invoice_items', 'sync_id', 'TEXT'),
        ('invoice_items', 'created_at', 'INTEGER'),
        ('invoice_items', 'updated_at', 'INTEGER'),
      ]) {
        try {
          await customStatement(
            'ALTER TABLE ${entry.$1} ADD COLUMN ${entry.$2} ${entry.$3}',
          );
          log('v53: Added ${entry.$2} to ${entry.$1}');
        } catch (e) {
          log('v53: ${entry.$1}.${entry.$2} likely already exists: $e');
        }
      }

      // 2. Outbox queue table (current schema, incl. device_name from v54 —
      //    the v54 step is a no-op when the column already exists here).
      try {
        await m.createTable(syncQueue);
        log('v53: Created sync_queue table');
      } catch (e) {
        log('v53: sync_queue table likely already exists: $e');
      }

      // 3. Backfill sync ids + timestamps for existing rows (fresh UUID per row).
      await _backfillSyncColumns('products');
      await _backfillSyncColumns('invoices');
      await _backfillSyncColumns('invoice_items');

      await _logMigrationStep(53, 'sync_columns_queue', 'completed');
    } catch (e) {
      await _logMigrationStep(
        53,
        'sync_columns_queue',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  Future<void> _runV54Migrations(Migrator m) async {
    await _logMigrationStep(54, 'sync_queue_device_name', 'started');
    try {
      try {
        await m.addColumn(syncQueue, syncQueue.deviceName);
        log('v54: Added sync_queue.device_name column');
      } catch (e) {
        log('v54: device_name column likely already exists: $e');
      }
      await _logMigrationStep(54, 'sync_queue_device_name', 'completed');
    } catch (e) {
      await _logMigrationStep(
        54,
        'sync_queue_device_name',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  Future<void> _runV55Migrations(Migrator m) async {
    await _logMigrationStep(55, 'biometric_mapping_index', 'started');
    try {
      try {
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_staff_biometric_mapping_device_user '
          'ON staff_biometric_mappings(device_id, external_user_id)',
        );
        log('v55: Created index idx_staff_biometric_mapping_device_user');
      } catch (e) {
        log('v55: Index creation warning: $e');
      }
      await _logMigrationStep(55, 'biometric_mapping_index', 'completed');
    } catch (e) {
      await _logMigrationStep(
        55,
        'biometric_mapping_index',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Schema v56 — payroll late-fine columns (Bug 4b). Additive only:
  /// existing rows keep working with lateDays/lateDeduction read as zero.
  Future<void> _runV56Migrations(Migrator m) async {
    await _logMigrationStep(56, 'payroll_late_columns', 'started');
    try {
      try {
        await customStatement(
          'ALTER TABLE payroll_table ADD COLUMN late_days INTEGER DEFAULT 0',
        );
        log('v56: Added late_days to payroll_table');
      } catch (e) {
        log('v56: late_days likely already exists: $e');
      }
      try {
        await customStatement(
          'ALTER TABLE payroll_table ADD COLUMN late_deduction REAL DEFAULT 0.0',
        );
        log('v56: Added late_deduction to payroll_table');
      } catch (e) {
        log('v56: late_deduction likely already exists: $e');
      }
      await _logMigrationStep(56, 'payroll_late_columns', 'completed');
    } catch (e) {
      await _logMigrationStep(
        56,
        'payroll_late_columns',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Schema v57 — جزئي: إضافة أعمدة للمرتجع على مستوى الصنف.
  /// كل الأعمدة nullable أو بـ default => آمن على بيانات قديمة.
  Future<void> _runV57Migrations(Migrator m) async {
    await _logMigrationStep(57, 'partial_return_columns', 'started');
    try {
      final stmts = [
        'ALTER TABLE sales_return_items ADD COLUMN invoice_item_id INTEGER REFERENCES invoice_items(id)',
        'ALTER TABLE sales_return_items ADD COLUMN discount REAL DEFAULT 0.0',
        'ALTER TABLE sales_return_items ADD COLUMN commission REAL DEFAULT 0.0',
        'ALTER TABLE sales_return_items ADD COLUMN shipment_id INTEGER REFERENCES vegetable_shipments(id)',
        'ALTER TABLE sales_return_items ADD COLUMN return_reason TEXT DEFAULT \'customer_request\'',
      ];
      for (final s in stmts) {
        try {
          await customStatement(s);
          log('v57: $s');
        } catch (e) {
          log('v57: column likely exists: $e');
        }
      }
      try {
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_sales_return_items_invoice_item ON sales_return_items(invoice_item_id)',
        );
      } catch (e) {
        log('v57: index warning: $e');
      }
      try {
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_sales_return_items_return ON sales_return_items(return_id)',
        );
      } catch (e) {
        log('v57: index warning: $e');
      }
      await _logMigrationStep(57, 'partial_return_columns', 'completed');
    } catch (e) {
      await _logMigrationStep(
        57,
        'partial_return_columns',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Schema v58 — Cash custody tables (العهد المالية ومصروفاتها)
  Future<void> _runV58Migrations(Migrator m) async {
    await _logMigrationStep(58, 'cash_custody_tables', 'started');
    try {
      await customStatement('''
        CREATE TABLE IF NOT EXISTS cash_custodies (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          custody_number TEXT NOT NULL UNIQUE,
          staff_id TEXT NOT NULL,
          staff_name TEXT NOT NULL,
          date INTEGER NOT NULL,
          amount REAL NOT NULL,
          description TEXT,
          total_expenses REAL NOT NULL DEFAULT 0.0,
          remaining_amount REAL NOT NULL,
          status TEXT NOT NULL DEFAULT 'open',
          settled_at INTEGER,
          settled_by TEXT,
          notes TEXT,
          created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now') * 1000),
          updated_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now') * 1000)
        )
      ''');

      await customStatement('''
        CREATE TABLE IF NOT EXISTS custody_expenses (
          id INTEGER PRIMARY KEY AUTOINCREMENT,
          custody_id INTEGER NOT NULL REFERENCES cash_custodies(id),
          date INTEGER NOT NULL DEFAULT (strftime('%s', 'now') * 1000),
          description TEXT NOT NULL,
          amount REAL NOT NULL,
          notes TEXT,
          created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now') * 1000)
        )
      ''');

      try {
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_custody_expenses_custody ON custody_expenses(custody_id)',
        );
      } catch (e) {
        log('v58: index warning idx_custody_expenses_custody: $e');
      }

      try {
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_cash_custodies_staff ON cash_custodies(staff_id)',
        );
      } catch (e) {
        log('v58: index warning idx_cash_custodies_staff: $e');
      }

      try {
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_cash_custodies_status ON cash_custodies(status)',
        );
      } catch (e) {
        log('v58: index warning idx_cash_custodies_status: $e');
      }

      await _logMigrationStep(58, 'cash_custody_tables', 'completed');
    } catch (e) {
      await _logMigrationStep(
        58,
        'cash_custody_tables',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Schema v72 — restore the baseline (5eb58db) attendance/payroll columns.
  ///
  /// Contract, deliberately narrow:
  ///   * additive only — no DELETE, no DROP, no RENAME
  ///   * idempotent — every ALTER is individually guarded, so re-running is a
  ///     no-op even if the log row is missing
  ///   * no unique index, no attendance-row deletion
  ///   * back-fill only derives the `excused` flag from data that already
  ///     means "permission"; it never invents hours or money
  ///
  /// Number 60/61 are intentionally skipped: they already mean other things
  /// on other branch lines (manufacturing / accounting / equity, and
  /// excused / excused_hours respectively).
  Future<void> _runV72BaselinePayrollColumns(Migrator m) async {
    await _logMigrationStep(72, 'baseline_payroll_columns', 'started');
    try {
      const columns = <String>[
        'ALTER TABLE attendance_table ADD COLUMN excused INTEGER NOT NULL DEFAULT 0',
        'ALTER TABLE attendance_table ADD COLUMN excused_hours REAL NOT NULL DEFAULT 0.0',
        'ALTER TABLE attendance_table ADD COLUMN permission_hours REAL NOT NULL DEFAULT 0.0',
        'ALTER TABLE attendance_table ADD COLUMN late_minutes INTEGER NOT NULL DEFAULT 0',
        'ALTER TABLE payroll_table ADD COLUMN late_hours REAL NOT NULL DEFAULT 0.0',
        'ALTER TABLE payroll_table ADD COLUMN permission_hours REAL NOT NULL DEFAULT 0.0',
        'ALTER TABLE payroll_table ADD COLUMN permission_deduction REAL NOT NULL DEFAULT 0.0',
      ];
      for (final sql in columns) {
        try {
          await customStatement(sql);
          log('v72: $sql');
        } catch (e) {
          // Column already present on this database - expected and harmless.
          log('v72: skipped (already exists) ${sql.split('ADD COLUMN ').last}');
        }
      }

      // Back-fill `excused` from rows that ALREADY carried a permission under
      // the v57 model, so historical permissions become countable instead of
      // reading as zero. Derived only; no hours, no money, no deletion.
      try {
        final changed = await customUpdate(
          "UPDATE attendance_table SET excused = 1 WHERE excused = 0 AND ("
          "status IN ('excused','excused_late')"
          " OR (status = 'leave' AND leave_type IS NOT NULL AND TRIM(leave_type) <> '')"
          " OR notes LIKE '%إذن%'"
          " OR notes LIKE '%اذن%'"
          " OR notes LIKE '%تصريح%'"
          ')',
        );
        log('v72: back-filled excused flag on $changed attendance row(s)');
      } catch (e) {
        log('v72: excused back-fill warning: $e');
      }

      // Back-fill `late_minutes` from the recorded check-in. Grace only decides
      // WHETHER the row is late; the stored minutes are measured from the shift
      // start, matching baseline 5eb58db:871/900.
      //
      // check_in_time is epoch milliseconds, so seconds-of-day is
      // (check_in_time / 1000) % 86400 for a UTC-normalised value. Guarded by a
      // try/catch: if the stored epoch is not day-aligned the back-fill is
      // simply skipped and the column stays 0, which reads as "no late minutes"
      // rather than inventing a wrong number.
      try {
        final workStart = await _v72ScheduleStartMinutes();
        final grace = await _v72IntSetting('grace_period_minutes', 15);
        final graceEndSeconds = (workStart + grace) * 60;
        await customUpdate(
          'UPDATE attendance_table '
          'SET late_minutes = '
          "(CAST((check_in_time / 1000) AS INTEGER) % 86400) / 60 - ? "
          "WHERE late_minutes = 0 "
          "AND status IN ('present','late') "
          'AND check_in_time IS NOT NULL '
          'AND CAST((check_in_time / 1000) AS INTEGER) % 86400 > ?',
          variables: [
            Variable.withInt(workStart),
            Variable.withInt(graceEndSeconds),
          ],
        );
        log(
          'v72: back-filled late_minutes (shift start ${workStart}m, grace ${grace}m)',
        );
      } catch (e) {
        log('v72: late_minutes back-fill warning: $e');
      }

      await _logMigrationStep(72, 'baseline_payroll_columns', 'completed');
    } catch (e) {
      await _logMigrationStep(
        72,
        'baseline_payroll_columns',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Schema v73 — products.product_type.
  ///
  /// Manufacturing foundation, part 1 of 2. One nullable column, no data
  /// rewrite: NULL means "standard/retail product", so every existing row
  /// keeps its meaning and no backfill is required.
  ///
  /// Deliberately NOT numbered 56: on `test-restore-16-sep` (4f7e2a0) v56 was
  /// used for this same column, but on this line v56 means
  /// `payroll_late_columns`. AGENTS.md 4.3 forbids editing a migration step
  /// that has already run, so the work is recreated additively at v73.
  Future<void> _runV73Migrations(Migrator m) async {
    await _logMigrationStep(73, 'manufacturing_product_type', 'started');
    try {
      try {
        await customStatement('ALTER TABLE products ADD COLUMN product_type TEXT');
        log('v73: Added products.product_type column');
      } catch (e) {
        log('v73: products.product_type likely already exists: $e');
      }
      await _logMigrationStep(73, 'manufacturing_product_type', 'completed');
    } catch (e) {
      await _logMigrationStep(
        73,
        'manufacturing_product_type',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Schema v74 — the four manufacturing tables.
  ///
  /// Manufacturing foundation, part 2 of 2:
  ///   * bill_of_materials            - the recipe header (a product to make)
  ///   * bom_items                    - raw material lines, cascade on the BOM
  ///   * manufacturing_orders         - the production document
  ///   * manufacturing_cost_components- overhead lines, frozen on completion
  ///
  /// Additive and idempotent: four CREATE TABLEs, each guarded so a re-run is
  /// a no-op rather than an error. Nothing pre-existing is altered.
  ///
  /// Stock does NOT get its own table here. Issue and receipt post through the
  /// EXISTING inventory_movements table (movementType 'manufacturing_consumption'
  /// and 'manufacturing_output'), so inventory valuation keeps one source of
  /// truth.
  Future<void> _runV74Migrations(Migrator m) async {
    await _logMigrationStep(74, 'manufacturing_foundation', 'started');
    try {
      try {
        await m.createTable(billOfMaterials);
        log('v74: Created bill_of_materials table');
      } catch (e) {
        log('v74: bill_of_materials likely already exists: $e');
      }
      try {
        await m.createTable(bomItems);
        log('v74: Created bom_items table');
      } catch (e) {
        log('v74: bom_items likely already exists: $e');
      }
      try {
        await m.createTable(manufacturingOrders);
        log('v74: Created manufacturing_orders table');
      } catch (e) {
        log('v74: manufacturing_orders likely already exists: $e');
      }
      try {
        await m.createTable(manufacturingCostComponents);
        log('v74: Created manufacturing_cost_components table');
      } catch (e) {
        log('v74: manufacturing_cost_components likely already exists: $e');
      }
      await _logMigrationStep(74, 'manufacturing_foundation', 'completed');
    } catch (e) {
      await _logMigrationStep(
        74,
        'manufacturing_foundation',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Schema v75 — manufacturing_scrap.
  ///
  /// One new table recording quantities written off against a completed order.
  /// Deliberately separate from the BOM's waste_percentage: that column says
  /// what to plan for, this says what actually happened. Without both, a recipe
  /// that silently absorbs waste cannot distinguish a good unit from a scrapped
  /// one and unit cost becomes fiction.
  ///
  /// Stock is NOT touched here. Scrap reduces stock through the EXISTING
  /// inventory_movements table (movementType 'manufacturing_scrap') so
  /// valuation keeps one source of truth.
  Future<void> _runV75Migrations(Migrator m) async {
    await _logMigrationStep(75, 'manufacturing_scrap', 'started');
    try {
      try {
        await m.createTable(manufacturingScraps);
        log('v75: Created manufacturing_scrap table');
      } catch (e) {
        log('v75: manufacturing_scrap likely already exists: $e');
      }
      await _logMigrationStep(75, 'manufacturing_scrap', 'completed');
    } catch (e) {
      await _logMigrationStep(
        75,
        'manufacturing_scrap',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Schema v76 — manufacturing_for_others.
  ///
  /// Additive and idempotent:
  /// 1. Six new tables: customer_material_receipts, customer_material_receipt_items,
  ///    customer_stock_balances, customer_stock_movements, manufacturing_deliveries,
  ///    manufacturing_delivery_items.
  /// 2. Safe ALTER TABLE ADD COLUMN statements on manufacturing_orders and
  ///    manufacturing_scrap with DEFAULTs so pre-existing rows are preserved.
  Future<void> _runV76Migrations(Migrator m) async {
    await _logMigrationStep(76, 'manufacturing_for_others', 'started');
    try {
      // 1. Create tables safely
      try {
        await m.createTable(customerMaterialReceipts);
        log('v76: Created customer_material_receipts table');
      } catch (e) {
        log('v76: customer_material_receipts likely already exists: $e');
      }
      try {
        await m.createTable(customerMaterialReceiptItems);
        log('v76: Created customer_material_receipt_items table');
      } catch (e) {
        log('v76: customer_material_receipt_items likely already exists: $e');
      }
      try {
        await m.createTable(customerStockBalances);
        log('v76: Created customer_stock_balances table');
      } catch (e) {
        log('v76: customer_stock_balances likely already exists: $e');
      }
      try {
        await m.createTable(customerStockMovements);
        log('v76: Created customer_stock_movements table');
      } catch (e) {
        log('v76: customer_stock_movements likely already exists: $e');
      }
      try {
        await m.createTable(manufacturingDeliveries);
        log('v76: Created manufacturing_deliveries table');
      } catch (e) {
        log('v76: manufacturing_deliveries likely already exists: $e');
      }
      try {
        await m.createTable(manufacturingDeliveryItems);
        log('v76: Created manufacturing_delivery_items table');
      } catch (e) {
        log('v76: manufacturing_delivery_items likely already exists: $e');
      }

      // 2. Safe additive columns on manufacturing_orders
      final moAlterations = [
        "ALTER TABLE manufacturing_orders ADD COLUMN order_type TEXT DEFAULT 'internal'",
        "ALTER TABLE manufacturing_orders ADD COLUMN customer_id TEXT REFERENCES customers(id)",
        "ALTER TABLE manufacturing_orders ADD COLUMN pricing_mode TEXT DEFAULT 'inclusive'",
        "ALTER TABLE manufacturing_orders ADD COLUMN scrap_policy TEXT DEFAULT 'customer_bears'",
        "ALTER TABLE manufacturing_orders ADD COLUMN piece_unit_value REAL DEFAULT 0.0",
        "ALTER TABLE manufacturing_orders ADD COLUMN service_unit_price REAL DEFAULT 0.0",
        "ALTER TABLE manufacturing_orders ADD COLUMN invoice_id INTEGER REFERENCES invoices(id)",
        "ALTER TABLE manufacturing_orders ADD COLUMN delivery_status TEXT DEFAULT 'undelivered'",
      ];

      for (final sql in moAlterations) {
        try {
          await customStatement(sql);
          log('v76: Executed $sql');
        } catch (e) {
          log('v76: Column alteration skipped (likely exists): $e');
        }
      }

      // 3. Safe additive columns on manufacturing_scrap
      final scrapAlterations = [
        "ALTER TABLE manufacturing_scrap ADD COLUMN fault_party TEXT DEFAULT 'factory'",
        "ALTER TABLE manufacturing_scrap ADD COLUMN compensation_action TEXT",
        "ALTER TABLE manufacturing_scrap ADD COLUMN compensation_amount REAL DEFAULT 0.0",
      ];

      for (final sql in scrapAlterations) {
        try {
          await customStatement(sql);
          log('v76: Executed $sql');
        } catch (e) {
          log('v76: Scrap column alteration skipped (likely exists): $e');
        }
      }

      await _logMigrationStep(76, 'manufacturing_for_others', 'completed');
    } catch (e) {
      await _logMigrationStep(
        76,
        'manufacturing_for_others',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Minutes-since-midnight of the default work start, as an int like 540.
  Future<int> _v72ScheduleStartMinutes() async {
    try {
      final row = await (select(attendanceSettings)
            ..where((s) => s.settingKey.equals('default_work_start')))
          .getSingleOrNull();
      final raw = row?.settingValue ?? '09:00';
      final parts = raw.split(':');
      final h = int.tryParse(parts.first) ?? 9;
      final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
      return h * 60 + m;
    } catch (_) {
      return 9 * 60;
    }
  }

  Future<int> _v72IntSetting(String key, int fallback) async {
    try {
      final row = await (select(attendanceSettings)
            ..where((s) => s.settingKey.equals(key)))
          .getSingleOrNull();
      return int.tryParse(row?.settingValue ?? '') ?? fallback;
    } catch (_) {
      return fallback;
    }
  }

  /// FROZEN 2026-09-28 — do not call. Retained for audit only.
  ///
  /// This deduped attendance rows, HARD-DELETED every loser, and created
  /// UNIQUE(staff_id, date). The v72 restoration disables all three. The code
  /// is kept so the decision is reviewable, not so it can be reused.
  // ignore: unused_element
  Future<void> _runV59AttendanceIntegrity(Migrator m) async {
    await _logMigrationStep(59, 'attendance_uniqueness', 'started');
    try {
      await customStatement('PRAGMA foreign_keys = OFF');
      try {
        await transaction(() async {
          final attendanceTableRows = await customSelect(
            "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
            variables: [Variable.withString('attendance_table')],
          ).get();
          if (attendanceTableRows.isEmpty) {
            await m.createTable(attendanceTable);
            await _ensureAttendanceUniqueIndex();
            return;
          }

          await _ensureAttendanceV59BackupTable();

          final rows = await select(attendanceTable).get();
          final groups = <(String, DateTime), List<Attendance>>{};
          for (final row in rows) {
            final dateOnly = _v59DateOnly(row.date);
            groups
                .putIfAbsent((row.staffId, dateOnly), () => <Attendance>[])
                .add(row);
          }

          final groupKeys = groups.keys.toList()
            ..sort((left, right) {
              final staffOrder = left.$1.compareTo(right.$1);
              if (staffOrder != 0) return staffOrder;
              return left.$2.compareTo(right.$2);
            });
          final rawEventsHaveResultingId = await _v59RawEventsHaveResultingId();

          for (final groupKey in groupKeys) {
            final dateOnly = groupKey.$2;
            final orderedRows = [...groups[groupKey]!]
              ..sort(_v59CompareAttendanceRows);
            final keeper = orderedRows.first;

            if (orderedRows.length == 1) {
              final changed =
                  await (update(attendanceTable)
                        ..where((row) => row.id.equals(keeper.id)))
                      .write(AttendanceTableCompanion(date: Value(dateOnly)));
              if (changed != 1) {
                throw StateError(
                  'v59 attendance keeper could not be normalized: ${keeper.id}',
                );
              }
              continue;
            }

            final protectedKeeper = _v59IsProtected(keeper);
            final checkInTime =
                keeper.checkInTime ??
                _v59Earliest(orderedRows, (row) => row.checkInTime);
            final checkOutTime =
                keeper.checkOutTime ??
                _v59Latest(orderedRows, (row) => row.checkOutTime);
            final workingHours = _v59MaxNonNegativeDouble(
              orderedRows,
              (row) => row.workingHours,
            );
            final overtimeHours = _v59MaxNonNegativeDouble(
              orderedRows,
              (row) => row.overtimeHours,
            );
            final checkInLocation = _v59MergeCheckInLocation(
              orderedRows,
              keeper,
            );
            final checkOutLocation = _v59MergeCheckOutLocation(
              orderedRows,
              keeper,
            );
            final leaveType = protectedKeeper
                ? keeper.leaveType
                : (keeper.leaveType ??
                      _v59First<String>(orderedRows, (row) => row.leaveType));
            final notes = _v59MergeNotes(orderedRows, keeper);
            final approvedBy = protectedKeeper
                ? keeper.approvedBy
                : (keeper.approvedBy ??
                      _v59First<String>(orderedRows, (row) => row.approvedBy));
            final approvedAt = protectedKeeper
                ? keeper.approvedAt
                : (keeper.approvedAt ??
                      _v59First<DateTime>(
                        orderedRows,
                        (row) => row.approvedAt,
                      ));
            final source = protectedKeeper
                ? keeper.source
                : _v59First<String>(orderedRows, (row) => row.source);
            final sourceDeviceId = protectedKeeper
                ? keeper.sourceDeviceId
                : (keeper.sourceDeviceId ??
                      _v59First<int>(orderedRows, (row) => row.sourceDeviceId));
            final rawEventId = protectedKeeper
                ? keeper.rawEventId
                : (keeper.rawEventId ??
                      _v59First<int>(orderedRows, (row) => row.rawEventId));
            final overrideReason = protectedKeeper
                ? keeper.overrideReason
                : (keeper.overrideReason ??
                      _v59First<String>(
                        orderedRows,
                        (row) => row.overrideReason,
                      ));

            final losers = orderedRows
                .where((row) => row.id != keeper.id)
                .toList();
            final backedUpAt = DateTime.now().millisecondsSinceEpoch;
            Future<void> backupRow(Attendance row) async {
              await customStatement(
                '''
                  INSERT OR IGNORE INTO attendance_v59_duplicate_backup
                    (original_id, keeper_id, staff_id, attendance_date, payload_json, backed_up_at)
                  VALUES (?, ?, ?, ?, ?, ?)
                ''',
                [
                  row.id,
                  keeper.id,
                  row.staffId,
                  dateOnly.toIso8601String(),
                  jsonEncode(row.toJson()),
                  backedUpAt,
                ],
              );
            }

            await backupRow(keeper);
            for (final loser in losers) {
              await backupRow(loser);
            }

            final changed =
                await (update(
                  attendanceTable,
                )..where((row) => row.id.equals(keeper.id))).write(
                  AttendanceTableCompanion(
                    date: Value(dateOnly),
                    checkInTime: Value(checkInTime),
                    checkOutTime: Value(checkOutTime),
                    checkInLocation: Value(checkInLocation),
                    checkOutLocation: Value(checkOutLocation),
                    workingHours: Value(workingHours),
                    status: Value(keeper.status),
                    leaveType: Value(leaveType),
                    notes: Value(notes),
                    source: Value(source),
                    sourceDeviceId: Value(sourceDeviceId),
                    rawEventId: Value(rawEventId),
                    overrideReason: Value(overrideReason),
                    overtimeHours: Value(overtimeHours),
                    approvedBy: Value(approvedBy),
                    approvedAt: Value(approvedAt),
                  ),
                );
            if (changed != 1) {
              throw StateError(
                'v59 attendance keeper could not be updated: ${keeper.id}',
              );
            }

            for (final loser in losers) {
              if (rawEventsHaveResultingId) {
                await customUpdate(
                  'UPDATE attendance_raw_events SET resulting_attendance_id = ? '
                  'WHERE resulting_attendance_id = ?',
                  variables: [
                    Variable.withInt(keeper.id),
                    Variable.withInt(loser.id),
                  ],
                );
              }
            }

            for (final loser in losers) {
              final deleted = await (delete(
                attendanceTable,
              )..where((row) => row.id.equals(loser.id))).go();
              if (deleted != 1) {
                throw StateError(
                  'v59 attendance loser could not be deleted: ${loser.id}',
                );
              }
            }
          }

          await _ensureAttendanceUniqueIndex();
        });
      } finally {
        await customStatement('PRAGMA foreign_keys = ON');
      }
      await _logMigrationStep(59, 'attendance_uniqueness', 'completed');
    } catch (e) {
      await _logMigrationStep(
        59,
        'attendance_uniqueness',
        'failed',
        error: e.toString(),
      );
      log('Migration v59 failed: $e');
      rethrow;
    }
  }

  Future<void> _ensureAttendanceV59BackupTable() async {
    await customStatement('''
      CREATE TABLE IF NOT EXISTS attendance_v59_duplicate_backup (
        original_id INTEGER NOT NULL PRIMARY KEY,
        keeper_id INTEGER NOT NULL,
        staff_id TEXT NOT NULL,
        attendance_date TEXT NOT NULL,
        payload_json TEXT NOT NULL,
        backed_up_at INTEGER NOT NULL
      )
    ''');
  }

  Future<void> _ensureAttendanceUniqueIndex() async {
    // FROZEN 2026-09-28 as part of the v72 attendance/payroll restoration.
    // This helper used to create UNIQUE(staff_id, date) on attendance_table.
    // The constraint is NOT reinstated: a device sync and a file import can
    // legitimately produce two rows for the same staff/date, and under the
    // constraint the second INSERT throws and the punch is lost.
    //
    // No database opened by any released build ever ran v59, so no shipped
    // customer file can already contain this index. If a DB is ever found that
    // does contain it, removing the index needs its own reviewed migration -
    // it is deliberately NOT done here.
    log('v72: attendance UNIQUE(staff_id,date) is disabled - not created');
  }

  Future<bool> _v59RawEventsHaveResultingId() async {
    final table = await customSelect(
      "SELECT name FROM sqlite_master WHERE type = 'table' AND name = ?",
      variables: [Variable.withString('attendance_raw_events')],
    ).get();
    if (table.isEmpty) return false;
    final columns = await customSelect(
      "PRAGMA table_info('attendance_raw_events')",
    ).get();
    return columns.any(
      (row) => row.read<String>('name') == 'resulting_attendance_id',
    );
  }

  DateTime _v59DateOnly(DateTime value) {
    final local = value.toLocal();
    return DateTime(local.year, local.month, local.day);
  }

  String? _v59Source(Attendance row) => row.source?.trim().toLowerCase();

  bool _v59IsProtected(Attendance row) {
    final source = _v59Source(row);
    return source == 'admin' ||
        source == 'admin_override' ||
        source == 'manual' ||
        source == 'import' ||
        source == 'excel_import' ||
        ((source == null || source.isEmpty) && row.checkOutTime != null);
  }

  int _v59AttendancePriority(Attendance row) {
    final source = _v59Source(row);
    if (source == 'admin' || source == 'admin_override') return 0;
    if (source == 'manual') return 1;
    if (source == 'import' || source == 'excel_import') return 2;
    if ((source == null || source.isEmpty) && row.checkOutTime != null) {
      return 3;
    }
    if (source == 'auto_generated') return 4;
    if (source == null || source.isEmpty) return 5;
    if (source == 'device') return 6;
    return 7;
  }

  int _v59CompareAttendanceRows(Attendance left, Attendance right) {
    final protectedOrder = (_v59IsProtected(left) ? 0 : 1).compareTo(
      _v59IsProtected(right) ? 0 : 1,
    );
    if (protectedOrder != 0) return protectedOrder;
    final priority = _v59AttendancePriority(
      left,
    ).compareTo(_v59AttendancePriority(right));
    if (priority != 0) return priority;
    final updated = right.updatedAt.compareTo(left.updatedAt);
    if (updated != 0) return updated;
    return right.id.compareTo(left.id);
  }

  DateTime? _v59Earliest(
    Iterable<Attendance> rows,
    DateTime? Function(Attendance row) read,
  ) {
    DateTime? selected;
    for (final row in rows) {
      final value = read(row);
      if (value != null && (selected == null || value.isBefore(selected))) {
        selected = value;
      }
    }
    return selected;
  }

  DateTime? _v59Latest(
    Iterable<Attendance> rows,
    DateTime? Function(Attendance row) read,
  ) {
    DateTime? selected;
    for (final row in rows) {
      final value = read(row);
      if (value != null && (selected == null || value.isAfter(selected))) {
        selected = value;
      }
    }
    return selected;
  }

  T? _v59First<T extends Object>(
    Iterable<Attendance> rows,
    T? Function(Attendance row) read,
  ) {
    for (final row in rows) {
      final value = read(row);
      if (value != null) return value;
    }
    return null;
  }

  double _v59MaxNonNegativeDouble(
    Iterable<Attendance> rows,
    double? Function(Attendance row) read,
  ) {
    double? selected;
    for (final row in rows) {
      final value = read(row);
      if (value != null &&
          value >= 0 &&
          (selected == null || value > selected)) {
        selected = value;
      }
    }
    return selected ?? 0.0;
  }

  String? _v59MergeCheckInLocation(List<Attendance> rows, Attendance keeper) {
    if (keeper.checkInLocation != null) return keeper.checkInLocation;
    Attendance? selected;
    for (final row in rows) {
      if (row.checkInTime == null || row.checkInLocation == null) continue;
      if (selected == null ||
          row.checkInTime!.isBefore(selected.checkInTime!) ||
          (row.checkInTime == selected.checkInTime &&
              row.id.compareTo(selected.id) < 0)) {
        selected = row;
      }
    }
    return selected?.checkInLocation;
  }

  String? _v59MergeCheckOutLocation(List<Attendance> rows, Attendance keeper) {
    if (keeper.checkOutLocation != null) return keeper.checkOutLocation;
    Attendance? selected;
    for (final row in rows) {
      if (row.checkOutTime == null || row.checkOutLocation == null) continue;
      if (selected == null ||
          row.checkOutTime!.isAfter(selected.checkOutTime!) ||
          (row.checkOutTime == selected.checkOutTime &&
              row.id.compareTo(selected.id) < 0)) {
        selected = row;
      }
    }
    return selected?.checkOutLocation;
  }

  String? _v59MergeNotes(List<Attendance> rows, Attendance keeper) {
    final notes = <String>[];
    void addNote(String? value) {
      if (value == null || value.trim().isEmpty || notes.contains(value)) {
        return;
      }
      notes.add(value);
    }

    addNote(keeper.notes);
    for (final row in rows) {
      addNote(row.notes);
    }
    return notes.isEmpty ? null : notes.join('; ');
  }

  /// Backfills `sync_id` (a fresh UUID per row) plus `created_at`/`updated_at`
  /// for every existing row of a sync-enabled table that is still missing them.
  Future<void> _backfillSyncColumns(String table) async {
    try {
      final now = DateTime.now().millisecondsSinceEpoch;
      await customStatement(
        'UPDATE $table SET created_at = $now, updated_at = $now '
        'WHERE created_at IS NULL OR updated_at IS NULL',
      );
      final ids = await customSelect('SELECT id FROM $table').get();
      for (final row in ids) {
        final id = row.data['id'];
        if (id is! int) continue;
        await customUpdate(
          'UPDATE $table SET sync_id = ? WHERE id = ?',
          variables: [
            Variable.withString(const Uuid().v4()),
            Variable.withInt(id),
          ],
        );
      }
      log('v53: Backfilled sync_id for $table (${ids.length} rows)');
    } catch (e) {
      log('v53: Backfill $table warning: $e');
    }
  }
  Future<void> _runV77Migrations(Migrator m) async {
    await _logMigrationStep(77, 'job_work_input_tracking', 'started');
    try {
      // Add 'type' to bill_of_materials
      try {
        await customStatement(
          'ALTER TABLE bill_of_materials ADD COLUMN type TEXT',
        );
      } catch (_) {}

      // Add input columns to manufacturing_orders
      try {
        await customStatement(
          'ALTER TABLE manufacturing_orders ADD COLUMN input_product_id INTEGER REFERENCES products (id)',
        );
      } catch (_) {}
      try {
        await customStatement(
          'ALTER TABLE manufacturing_orders ADD COLUMN input_color TEXT',
        );
      } catch (_) {}
      try {
        await customStatement(
          'ALTER TABLE manufacturing_orders ADD COLUMN input_size TEXT',
        );
      } catch (_) {}
      try {
        await customStatement(
          'ALTER TABLE manufacturing_orders ADD COLUMN input_quantity REAL',
        );
      } catch (_) {}

      await _logMigrationStep(77, 'job_work_input_tracking', 'completed');
    } catch (e) {
      await _logMigrationStep(
        77,
        'job_work_input_tracking',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Schema v78 — returns / refunds split.
  ///
  /// Adds `return_refunds` (money leaving the business for a return) and the
  /// net/settlement columns that keep reports from needing a join. Entirely
  /// additive: every new column is nullable or carries a default, so no
  /// existing row can be invalidated (AGENTS.md §4.1).
  ///
  /// Every statement is individually try/caught so one failure cannot abort
  /// the whole upgrade on a client database; `_ensureCriticalColumns` runs in
  /// `beforeOpen` and repairs anything that slipped through.
  Future<void> _runV78Migrations(Migrator m) async {
    await _logMigrationStep(78, 'returns_refunds_split', 'started');
    try {
      // --- New table ---
      try {
        await m.createTable(returnRefunds);
      } catch (e) {
        log('v78: return_refunds already exists or failed: $e');
      }

      try {
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_return_refunds_return_id '
          'ON return_refunds(return_id)',
        );
      } catch (_) {}
      try {
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_return_refunds_date '
          'ON return_refunds(refund_date)',
        );
      } catch (_) {}

      // --- sales_returns: settlement + net columns ---
      try {
        await customStatement(
          'ALTER TABLE sales_returns ADD COLUMN refunded_amount REAL DEFAULT 0.0',
        );
      } catch (_) {}
      try {
        await customStatement(
          "ALTER TABLE sales_returns ADD COLUMN settlement_status TEXT DEFAULT 'pending'",
        );
      } catch (_) {}
      try {
        await customStatement(
          'ALTER TABLE sales_returns ADD COLUMN restocked_amount REAL DEFAULT 0.0',
        );
      } catch (_) {}
      try {
        await customStatement('ALTER TABLE sales_returns ADD COLUMN sync_id TEXT');
      } catch (_) {}

      // --- sales_return_items: restock disposition ---
      try {
        await customStatement(
          "ALTER TABLE sales_return_items ADD COLUMN restock_condition TEXT DEFAULT 'sellable'",
        );
      } catch (_) {}
      try {
        await customStatement(
          'ALTER TABLE sales_return_items ADD COLUMN restocked_qty INTEGER DEFAULT 0',
        );
      } catch (_) {}
      try {
        await customStatement(
          'ALTER TABLE sales_return_items ADD COLUMN sync_id TEXT',
        );
      } catch (_) {}
      try {
        await customStatement(
          'ALTER TABLE sales_return_items ADD COLUMN created_at DATETIME',
        );
      } catch (_) {}
      try {
        await customStatement(
          'ALTER TABLE sales_return_items ADD COLUMN updated_at DATETIME',
        );
      } catch (_) {}

      // --- invoices: net of returns (denormalised for reporting) ---
      try {
        await customStatement(
          'ALTER TABLE invoices ADD COLUMN returned_amount REAL DEFAULT 0.0',
        );
      } catch (_) {}
      try {
        await customStatement(
          'ALTER TABLE invoices ADD COLUMN net_amount REAL DEFAULT 0.0',
        );
      } catch (_) {}
      try {
        await customStatement(
          'ALTER TABLE invoices ADD COLUMN refunded_amount REAL DEFAULT 0.0',
        );
      } catch (_) {}

      // Backfill net_amount for pre-v78 rows: no returns existed before the
      // migration on a given device only if the device never used the feature.
      // Recomputing from sales_returns is cheap and idempotent.
      try {
        await customStatement(
          'UPDATE invoices SET net_amount = total_amount WHERE net_amount = 0',
        );
      } catch (_) {}

      await _logMigrationStep(78, 'returns_refunds_split', 'completed');
    } catch (e) {
      await _logMigrationStep(
        78,
        'returns_refunds_split',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Schema v79 — Product Variants (ألوان/فئات المنتج بمخزون مستقل وربط الفواتير والمرتجعات)
  Future<void> _runV79Migrations(Migrator m) async {
    await _logMigrationStep(79, 'product_variants_foundation', 'started');
    try {
      // 1. إنشاء جدول product_variants
      try {
        await m.createTable(productVariants);
        log('v79: Created product_variants table');
      } catch (e) {
        log('v79: product_variants table already exists: $e');
      }

      try {
        await customStatement(
          'CREATE INDEX IF NOT EXISTS idx_variants_product '
          'ON product_variants(product_id)',
        );
      } catch (_) {}

      // 2. إضافة عمود variant_id لجدول invoice_items بأمان
      try {
        final pragmaItems = await customSelect('PRAGMA table_info(invoice_items)').get();
        final existsInItems = pragmaItems.any((c) => c.data['name'] == 'variant_id');
        if (!existsInItems) {
          await customStatement(
            'ALTER TABLE invoice_items ADD COLUMN variant_id INTEGER REFERENCES product_variants(id)',
          );
          log('v79: Added variant_id to invoice_items');
        }
      } catch (e) {
        log('v79: invoice_items variant_id check/add: $e');
      }

      // 3. إضافة عمود variant_id لجدول sales_return_items بأمان
      try {
        final pragmaReturns = await customSelect('PRAGMA table_info(sales_return_items)').get();
        final existsInReturns = pragmaReturns.any((c) => c.data['name'] == 'variant_id');
        if (!existsInReturns) {
          await customStatement(
            'ALTER TABLE sales_return_items ADD COLUMN variant_id INTEGER REFERENCES product_variants(id)',
          );
          log('v79: Added variant_id to sales_return_items');
        }
      } catch (e) {
        log('v79: sales_return_items variant_id check/add: $e');
      }

      await _logMigrationStep(79, 'product_variants_foundation', 'completed');
    } catch (e) {
      await _logMigrationStep(
        79,
        'product_variants_foundation',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Schema v80 — Unified Foundation: Accounting, Equity, Product Variants,
  /// and Historical Attendance Summary.
  /// 100% Idempotent and defensive.
  Future<void> _runV80UnifiedFoundation(Migrator m) async {
    await _logMigrationStep(80, 'v80_unified_foundation', 'started');
    try {
      // 1. Create tables if not exists
      await customStatement('''
        CREATE TABLE IF NOT EXISTS accounts (
          id TEXT NOT NULL PRIMARY KEY,
          code TEXT NOT NULL,
          name TEXT NOT NULL,
          type TEXT NOT NULL,
          normal_balance TEXT NOT NULL,
          parent_id TEXT,
          is_system INTEGER NOT NULL DEFAULT 0,
          is_active INTEGER NOT NULL DEFAULT 1,
          created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
        );
      ''');

      await customStatement('''
        CREATE TABLE IF NOT EXISTS journal_entries (
          id TEXT NOT NULL PRIMARY KEY,
          date INTEGER NOT NULL,
          posting_date INTEGER NOT NULL DEFAULT (strftime('%s', 'now')),
          description TEXT NOT NULL,
          source_type TEXT NOT NULL,
          source_id TEXT NOT NULL,
          posting_key TEXT NOT NULL,
          status TEXT NOT NULL DEFAULT 'posted',
          reversal_of_id TEXT,
          created_by TEXT,
          created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
        );
      ''');

      await customStatement('''
        CREATE TABLE IF NOT EXISTS journal_lines (
          id TEXT NOT NULL PRIMARY KEY,
          journal_entry_id TEXT NOT NULL REFERENCES journal_entries(id) ON DELETE CASCADE,
          account_id TEXT NOT NULL REFERENCES accounts(id),
          debit REAL NOT NULL DEFAULT 0.0,
          credit REAL NOT NULL DEFAULT 0.0,
          description TEXT,
          created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
        );
      ''');

      await customStatement('''
        CREATE TABLE IF NOT EXISTS partners (
          id TEXT NOT NULL PRIMARY KEY,
          name TEXT NOT NULL,
          phone TEXT,
          ownership_percentage REAL,
          is_active INTEGER NOT NULL DEFAULT 1,
          created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
        );
      ''');

      await customStatement('''
        CREATE TABLE IF NOT EXISTS equity_transactions (
          id TEXT NOT NULL PRIMARY KEY,
          partner_id TEXT NOT NULL REFERENCES partners(id),
          type TEXT NOT NULL,
          amount REAL NOT NULL,
          date INTEGER NOT NULL,
          notes TEXT,
          created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
        );
      ''');

      await customStatement('''
        CREATE TABLE IF NOT EXISTS monthly_attendance_summary_table (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          staff_id TEXT NOT NULL,
          period TEXT NOT NULL,
          late_hours REAL NOT NULL DEFAULT 0.0,
          overtime_hours REAL NOT NULL DEFAULT 0.0,
          excused_hours REAL NOT NULL DEFAULT 0.0,
          absent_days INTEGER NOT NULL DEFAULT 0,
          notes TEXT,
          created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now')),
          updated_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
        );
      ''');

      await customStatement('''
        CREATE TABLE IF NOT EXISTS product_variants (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          product_id INTEGER NOT NULL REFERENCES products(id),
          name TEXT NOT NULL,
          quantity INTEGER NOT NULL DEFAULT 0,
          price REAL,
          barcode TEXT,
          status TEXT NOT NULL DEFAULT 'Active',
          sync_id TEXT,
          created_at INTEGER,
          updated_at INTEGER
        );
      ''');

      // 2. Safe add columns using PRAGMA check
      Future<void> safeAddColumn(String table, String column, String typeDef) async {
        try {
          final pragma = await customSelect('PRAGMA table_info($table)').get();
          final exists = pragma.any((col) => col.data['name'] == column);
          if (!exists) {
            await customStatement('ALTER TABLE $table ADD COLUMN $column $typeDef;');
          }
        } catch (e) {
          log('v80: safeAddColumn ($table.$column) error: $e');
        }
      }

      await safeAddColumn('staff_biometric_mappings', 'device_user_name', 'TEXT');
      await safeAddColumn('invoice_items', 'variant_id', 'INTEGER REFERENCES product_variants(id)');
      await safeAddColumn('sales_return_items', 'variant_id', 'INTEGER REFERENCES product_variants(id)');
      await safeAddColumn('staff_advances', 'paid_amount', 'REAL NOT NULL DEFAULT 0.0');
      await safeAddColumn('staff_advances', 'deduct_on_period', 'TEXT');

      // 3. Ensure indexes and seeds
      await _ensureV80IndexesAndSeed();

      await _logMigrationStep(80, 'v80_unified_foundation', 'completed');
    } catch (e) {
      await _logMigrationStep(
        80,
        'v80_unified_foundation',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  /// Ensures v80 indexes and seeds exist (called by onCreate and _runV80UnifiedFoundation).
  Future<void> _ensureV80IndexesAndSeed() async {
    try {
      await customStatement('''
        CREATE UNIQUE INDEX IF NOT EXISTS idx_accounts_code
        ON accounts(code);
      ''');
      await customStatement('''
        CREATE UNIQUE INDEX IF NOT EXISTS idx_journal_entries_posting_key 
        ON journal_entries(posting_key);
      ''');
      await customStatement('''
        CREATE INDEX IF NOT EXISTS idx_journal_lines_entry 
        ON journal_lines(journal_entry_id);
      ''');
      await customStatement('''
        CREATE INDEX IF NOT EXISTS idx_monthly_summary_staff_period 
        ON monthly_attendance_summary_table(staff_id, period);
      ''');
      await customStatement('''
        CREATE INDEX IF NOT EXISTS idx_variants_product 
        ON product_variants(product_id);
      ''');

      final nowSec = DateTime.now().millisecondsSinceEpoch ~/ 1000;
      final systemAccounts = [
        ['acc-1000', '1000', 'الصندوق', 'asset', 'debit'],
        ['acc-1010', '1010', 'البنك', 'asset', 'debit'],
        ['acc-1100', '1100', 'ذمم العملاء', 'asset', 'debit'],
        ['acc-1200', '1200', 'المخزون', 'asset', 'debit'],
        ['acc-2000', '2000', 'ذمم الموردين', 'liability', 'credit'],
        ['acc-3000', '3000', 'رأس المال', 'equity', 'credit'],
        ['acc-3100', '3100', 'مسحوبات الشركاء', 'equity', 'debit'],
        ['acc-3200', '3200', 'الأرباح المرحلة', 'equity', 'credit'],
        ['acc-4000', '4000', 'إيرادات المبيعات', 'revenue', 'credit'],
        ['acc-4100', '4100', 'مردودات المبيعات', 'revenue', 'debit'],
        ['acc-5000', '5000', 'تكلفة البضاعة المباعة', 'expense', 'debit'],
      ];
      for (final acc in systemAccounts) {
        await customStatement(
          'INSERT OR IGNORE INTO accounts (id, code, name, type, normal_balance, is_system, is_active, created_at) VALUES (?, ?, ?, ?, ?, 1, 1, ?)',
          [acc[0], acc[1], acc[2], acc[3], acc[4], nowSec],
        );
      }

      final nowMs = DateTime.now().millisecondsSinceEpoch;
      await customStatement(
        'INSERT OR IGNORE INTO attendance_settings (setting_key, setting_value, description, created_at, updated_at) VALUES (?, ?, ?, ?, ?)',
        ['overtime_grace_minutes', '30', 'فترة السماح للإضافي بالدقائق', nowMs, nowMs],
      );

      // BUG-017: Repair historical overpaid invoices where paid_amount >= total_amount but status was 'partial'
      await customStatement('''
        UPDATE invoices
        SET status = 'paid'
        WHERE status = 'partial'
          AND paid_amount >= total_amount - 0.01
          AND total_amount > 0;
      ''');

      // BUG-020: Repair corrupted attendance late_minutes
      await _repairCorruptedAttendanceLateMinutes();
    } catch (e) {
      log('v80: _ensureV80IndexesAndSeed warning: $e');
    }
  }

  /// BUG-020: One-time idempotent repair for corrupted attendance late_minutes (Bug B4).
  ///
  /// Backfill in v72 subtracted the start hour instead of start minutes and
  /// calculated UTC seconds instead of local wall-clock time, causing late_minutes
  /// to explode to 1.3M+ minutes in customer databases.
  /// This repair recalculates late_minutes using local time and shift schedules,
  /// guarded by `_migration_log` with step_name 'v80_repair_attendance_late_minutes'.
  Future<void> repairCorruptedAttendanceLateMinutes() =>
      _repairCorruptedAttendanceLateMinutes();

  Future<void> _repairCorruptedAttendanceLateMinutes() async {
    try {
      await _ensureMigrationLogTable();
      final done = await customSelect(
        "SELECT 1 FROM _migration_log WHERE step = 'v80_repair_attendance_late_minutes' AND status = 'completed' LIMIT 1",
      ).get();
      if (done.isNotEmpty) {
        return;
      }

      int defaultStartMinutes = 9 * 60;
      int defaultEndMinutes = 17 * 60;
      int defaultGraceMinutes = 15;

      try {
        final settingsRows = await customSelect(
          "SELECT setting_key, setting_value FROM attendance_settings WHERE setting_key IN ('default_work_start', 'default_work_end', 'grace_period_minutes')",
        ).get();
        for (final row in settingsRows) {
          final key = row.read<String>('setting_key');
          final val = row.read<String>('setting_value');
          if (key == 'default_work_start') {
            final parts = val.split(':');
            final h = int.tryParse(parts[0]) ?? 9;
            final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
            defaultStartMinutes = h * 60 + m;
          } else if (key == 'default_work_end') {
            final parts = val.split(':');
            final h = int.tryParse(parts[0]) ?? 17;
            final m = parts.length > 1 ? (int.tryParse(parts[1]) ?? 0) : 0;
            defaultEndMinutes = h * 60 + m;
          } else if (key == 'grace_period_minutes') {
            defaultGraceMinutes = int.tryParse(val) ?? 15;
          }
        }
      } catch (_) {}

      final Map<String, (int, int)> staffCustomSchedules = {};
      try {
        final staffRows = await customSelect(
          "SELECT staff_id, work_schedule_start, work_schedule_end, use_default_schedule FROM staff_table",
        ).get();
        for (final row in staffRows) {
          final staffId = row.data['staff_id']?.toString() ?? '';
          final useDef = row.data['use_default_schedule'];
          final isCustom = useDef == false || useDef == 0 || useDef == '0';
          if (isCustom && staffId.isNotEmpty) {
            final startStr = row.data['work_schedule_start']?.toString();
            final endStr = row.data['work_schedule_end']?.toString();
            if (startStr != null && startStr.isNotEmpty) {
              final pStart = startStr.split(':');
              final sh = int.tryParse(pStart[0]) ?? (defaultStartMinutes ~/ 60);
              final sm = pStart.length > 1 ? (int.tryParse(pStart[1]) ?? 0) : 0;
              int eh = defaultEndMinutes ~/ 60;
              int em = defaultEndMinutes % 60;
              if (endStr != null && endStr.isNotEmpty) {
                final pEnd = endStr.split(':');
                eh = int.tryParse(pEnd[0]) ?? eh;
                em = pEnd.length > 1 ? (int.tryParse(pEnd[1]) ?? 0) : em;
              }
              staffCustomSchedules[staffId] = (sh * 60 + sm, eh * 60 + em);
            }
          }
        }
      } catch (_) {}

      final attendanceRows = await customSelect(
        "SELECT id, staff_id, check_in_time, check_out_time, status, excused, late_minutes FROM attendance_table WHERE check_in_time IS NOT NULL",
      ).get();

      DateTime? parseDbDateTime(dynamic raw) {
        if (raw == null) return null;
        if (raw is DateTime) return raw.toLocal();
        if (raw is num) {
          final n = raw.toInt();
          return DateTime.fromMillisecondsSinceEpoch(
            n < 10000000000 ? n * 1000 : n,
          ).toLocal();
        }
        if (raw is String) {
          final parsed = DateTime.tryParse(raw);
          if (parsed != null) return parsed.toLocal();
          final n = int.tryParse(raw);
          if (n != null) {
            return DateTime.fromMillisecondsSinceEpoch(
              n < 10000000000 ? n * 1000 : n,
            ).toLocal();
          }
        }
        return null;
      }

      final List<(int, int, String)> updates = [];

      for (final row in attendanceRows) {
        final id = (row.data['id'] as num).toInt();
        final staffId = row.data['staff_id']?.toString() ?? '';
        final localCheckIn = parseDbDateTime(row.data['check_in_time']);
        if (localCheckIn == null) continue;

        final localCheckOut = parseDbDateTime(row.data['check_out_time']);
        final currentStatus = row.data['status']?.toString() ?? 'present';
        final excusedVal = row.data['excused'];
        final isExcused = excusedVal == true ||
            excusedVal == 1 ||
            excusedVal == '1' ||
            currentStatus == 'excused' ||
            currentStatus == 'excused_late';
        final currentLate = (row.data['late_minutes'] as num?)?.toInt() ?? 0;


        final checkInMinutes = localCheckIn.hour * 60 + localCheckIn.minute;
        final schedule = staffCustomSchedules[staffId];
        final workStart = schedule?.$1 ?? defaultStartMinutes;
        final workEnd = schedule?.$2 ?? defaultEndMinutes;
        final graceEnd = workStart + defaultGraceMinutes;

        int newLateMinutes = 0;
        String newStatus = currentStatus;

        if (isExcused) {
          newLateMinutes = 0;
        } else if (checkInMinutes <= graceEnd) {
          newLateMinutes = 0;
          if (currentStatus == 'late') {
            newStatus = 'present';
          }
        } else if (checkInMinutes >= workEnd &&
            AttendanceShiftBounds.isOffScheduleMidnightCrossing(
              co: localCheckOut,
              ci: localCheckIn,
            )) {
          newLateMinutes = 0;
          if (currentStatus == 'late') {
            newStatus = 'present';
          }
        } else {
          newLateMinutes = checkInMinutes - workStart;
          final maxShiftDuration =
              (workEnd > workStart) ? (workEnd - workStart) : 480;
          if (newLateMinutes > maxShiftDuration) {
            newLateMinutes = maxShiftDuration;
          }
          if (newLateMinutes < 0) {
            newLateMinutes = 0;
          }
          if (newLateMinutes > 0 && currentStatus == 'present') {
            newStatus = 'late';
          }
        }

        if (newLateMinutes != currentLate || newStatus != currentStatus) {
          updates.add((id, newLateMinutes, newStatus));
        }
      }

      if (updates.isNotEmpty) {
        await transaction(() async {
          for (final u in updates) {
            await customUpdate(
              'UPDATE attendance_table SET late_minutes = ?, status = ? WHERE id = ?',
              variables: [
                Variable.withInt(u.$2),
                Variable.withString(u.$3),
                Variable.withInt(u.$1),
              ],
            );
          }
        });
        log('v80: Repaired ${updates.length} attendance records for late_minutes');
      }

      await _logMigrationStep(80, 'v80_repair_attendance_late_minutes', 'completed');
    } catch (e) {
      log('v80: _repairCorruptedAttendanceLateMinutes warning: $e');
    }
  }

  /// BUG-035: Ensure default attendance rest break settings exist in attendance_settings
  Future<void> _ensureDefaultAttendanceRestBreakSettings() async {
    try {
      final now = DateTime.now().millisecondsSinceEpoch;
      await customStatement('''
        INSERT OR IGNORE INTO attendance_settings (setting_key, setting_value, description, created_at, updated_at)
        VALUES 
          ('rest_break_enabled', 'false', 'تفعيل استقطاع فترة الراحة اليومية', $now, $now),
          ('rest_break_start', '13:00', 'بداية فترة الراحة اليومية', $now, $now),
          ('rest_break_end', '14:00', 'نهاية فترة الراحة اليومية', $now, $now)
      ''');
    } catch (e) {
      log('beforeOpen: _ensureDefaultAttendanceRestBreakSettings warning: $e');
    }
  }


  Future<void> _runV81ManufacturingStagesAndVariants(Migrator m) async {
    await _logMigrationStep(81, 'v81_manufacturing_stages_variants', 'started');
    try {
      await customStatement('''
        CREATE TABLE IF NOT EXISTS manufacturing_stages (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          manufacturing_order_id INTEGER NOT NULL REFERENCES manufacturing_orders(id) ON DELETE CASCADE,
          stage_name TEXT NOT NULL,
          stage_order INTEGER NOT NULL DEFAULT 1,
          status TEXT NOT NULL DEFAULT 'pending',
          input_quantity REAL NOT NULL DEFAULT 0.0,
          output_quantity REAL NOT NULL DEFAULT 0.0,
          scrap_quantity REAL NOT NULL DEFAULT 0.0,
          stage_cost REAL NOT NULL DEFAULT 0.0,
          assigned_to TEXT,
          notes TEXT,
          started_at INTEGER,
          completed_at INTEGER,
          created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now')),
          updated_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
        );
      ''');

      await customStatement('''
        CREATE TABLE IF NOT EXISTS manufacturing_stage_outputs (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          stage_id INTEGER NOT NULL REFERENCES manufacturing_stages(id) ON DELETE CASCADE,
          manufacturing_order_id INTEGER NOT NULL REFERENCES manufacturing_orders(id) ON DELETE CASCADE,
          product_id INTEGER NOT NULL REFERENCES products(id),
          variant_id INTEGER REFERENCES product_variants(id) ON DELETE SET NULL,
          variant_name TEXT,
          planned_quantity REAL NOT NULL DEFAULT 0.0,
          produced_quantity REAL NOT NULL DEFAULT 0.0,
          scrap_quantity REAL NOT NULL DEFAULT 0.0,
          unit_cost_override REAL,
          selling_price_override REAL,
          notes TEXT,
          created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
        );
      ''');

      Future<void> safeAddColumn(String table, String column, String typeDef) async {
        try {
          final pragma = await customSelect('PRAGMA table_info($table)').get();
          final exists = pragma.any((col) => col.data['name'] == column);
          if (!exists) {
            await customStatement('ALTER TABLE $table ADD COLUMN $column $typeDef;');
          }
        } catch (e) {
          log('v81: safeAddColumn ($table.$column) error: $e');
        }
      }

      await safeAddColumn('manufacturing_orders', 'current_stage_name', 'TEXT');
      await safeAddColumn('manufacturing_orders', 'target_margin_percent', 'REAL DEFAULT 0.0');

      await safeAddColumn('manufacturing_scrap', 'stage_id', 'INTEGER');
      await safeAddColumn('manufacturing_scrap', 'variant_id', 'INTEGER');
      await safeAddColumn('manufacturing_scrap', 'variant_name', 'TEXT');
      await safeAddColumn('manufacturing_scrap', 'is_sellable', 'INTEGER DEFAULT 0');
      await safeAddColumn('manufacturing_scrap', 'estimated_sell_price', 'REAL DEFAULT 0.0');
      await safeAddColumn('manufacturing_scrap', 'scrap_product_id', 'INTEGER REFERENCES products(id) ON DELETE SET NULL');

      await _ensureV81Indexes();

      await _logMigrationStep(81, 'v81_manufacturing_stages_variants', 'completed');
    } catch (e) {
      await _logMigrationStep(
        81,
        'v81_manufacturing_stages_variants',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  Future<void> _ensureV81Indexes() async {
    try {
      await customStatement('''
        CREATE INDEX IF NOT EXISTS idx_stages_order 
        ON manufacturing_stages(manufacturing_order_id);
      ''');
      await customStatement('''
        CREATE INDEX IF NOT EXISTS idx_stage_outputs_stage 
        ON manufacturing_stage_outputs(stage_id);
      ''');
      await customStatement('''
        CREATE INDEX IF NOT EXISTS idx_stage_outputs_order 
        ON manufacturing_stage_outputs(manufacturing_order_id);
      ''');
    } catch (e) {
      log('v81: _ensureV81Indexes warning: $e');
    }
  }

  /// Schema v82 — reconciliation records (FEAT-039 Phase 1).
  /// Additive and idempotent: 3 new tables, 2 new nullable columns, indexes.
  Future<void> _runV82ManufacturingReconciliation(Migrator m) async {
    await _logMigrationStep(82, 'v82_reconciliation_records', 'started');
    try {
      // 1. consumption_records — actual consumption per order/BOM line/stage.
      await customStatement('''
        CREATE TABLE IF NOT EXISTS consumption_records (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          manufacturing_order_id INTEGER NOT NULL REFERENCES manufacturing_orders(id) ON DELETE CASCADE,
          bom_item_id INTEGER REFERENCES bom_items(id) ON DELETE SET NULL,
          operation_id INTEGER REFERENCES manufacturing_stages(id) ON DELETE SET NULL,
          material_product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE CASCADE,
          ownership_type TEXT NOT NULL,
          unit TEXT,
          planned_qty REAL,
          actual_qty REAL,
          unit_cost_snapshot REAL,
          stock_movement_id INTEGER REFERENCES inventory_movements(id) ON DELETE SET NULL,
          performed_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
        );
      ''');

      // 2. stage_yields — encoded Stage Yield metric per completed stage.
      await customStatement('''
        CREATE TABLE IF NOT EXISTS stage_yields (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          manufacturing_order_id INTEGER NOT NULL REFERENCES manufacturing_orders(id) ON DELETE CASCADE,
          stage_id INTEGER NOT NULL REFERENCES manufacturing_stages(id) ON DELETE CASCADE,
          input_quantity REAL NOT NULL DEFAULT 0.0,
          accepted_output REAL NOT NULL DEFAULT 0.0,
          yield_percent REAL NOT NULL DEFAULT 0.0,
          recorded_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
        );
      ''');

      // 3. external_operation_records — routed work done outside the factory.
      await customStatement('''
        CREATE TABLE IF NOT EXISTS external_operation_records (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          manufacturing_order_id INTEGER NOT NULL REFERENCES manufacturing_orders(id) ON DELETE CASCADE,
          operation_id INTEGER REFERENCES manufacturing_stages(id) ON DELETE SET NULL,
          vendor TEXT NOT NULL,
          sent_qty REAL NOT NULL DEFAULT 0.0,
          received_qty REAL NOT NULL DEFAULT 0.0,
          scrap_qty REAL NOT NULL DEFAULT 0.0,
          cost REAL NOT NULL DEFAULT 0.0,
          sent_at INTEGER,
          received_at INTEGER
        );
      ''');

      // 4. Safe additive columns (Feature 6: order.productionCompletedAt + stage_outputs.disposition)
      Future<void> safeAddColumn(String table, String column, String typeDef) async {
        try {
          final pragma = await customSelect('PRAGMA table_info($table)').get();
          final exists = pragma.any((col) => col.data['name'] == column);
          if (!exists) {
            await customStatement('ALTER TABLE $table ADD COLUMN $column $typeDef;');
          }
        } catch (e) {
          log('v82: safeAddColumn ($table.$column) error: $e');
        }
      }

      await safeAddColumn('manufacturing_orders', 'production_completed_at', 'INTEGER');
      await safeAddColumn('manufacturing_stage_outputs', 'disposition', "TEXT DEFAULT 'produced'");

      await _ensureV82Indexes();

      await _logMigrationStep(82, 'v82_reconciliation_records', 'completed');
    } catch (e) {
      await _logMigrationStep(
        82,
        'v82_reconciliation_records',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  Future<void> _ensureV82Indexes() async {
    try {
      await customStatement('''
        CREATE INDEX IF NOT EXISTS idx_consumption_records_order
        ON consumption_records(manufacturing_order_id);
      ''');
      await customStatement('''
        CREATE INDEX IF NOT EXISTS idx_consumption_records_product
        ON consumption_records(material_product_id);
      ''');
      await customStatement('''
        CREATE INDEX IF NOT EXISTS idx_stage_yields_order
        ON stage_yields(manufacturing_order_id);
      ''');
      await customStatement('''
        CREATE INDEX IF NOT EXISTS idx_stage_yields_stage
        ON stage_yields(stage_id);
      ''');
      await customStatement('''
        CREATE INDEX IF NOT EXISTS idx_external_ops_order
        ON external_operation_records(manufacturing_order_id);
      ''');
    } catch (e) {
      log('v82: _ensureV82Indexes warning: $e');
    }
  }

  /// Schema v83 — add customer_stock_movement_id FK column on consumption_records
  /// so customer-owned consumption links cleanly to customer_stock_movements
  /// instead of inventory_movements (FEAT-039 Phase 1 Batch 3).
  Future<void> _runV83ConsumptionCustodyLink(Migrator m) async {
    await _logMigrationStep(83, 'v83_consumption_custody_link', 'started');
    try {
      final pragma =
          await customSelect('PRAGMA table_info(consumption_records)').get();
      final exists = pragma.any(
        (col) => col.data['name'] == 'customer_stock_movement_id',
      );
      if (!exists) {
        await customStatement(
          'ALTER TABLE consumption_records '
          'ADD COLUMN customer_stock_movement_id INTEGER '
          'REFERENCES customer_stock_movements(id) ON DELETE SET NULL;',
        );
      }

      await _ensureV83Indexes();
      await _logMigrationStep(83, 'v83_consumption_custody_link', 'completed');
    } catch (e) {
      await _logMigrationStep(
        83,
        'v83_consumption_custody_link',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  Future<void> _ensureV83Indexes() async {
    try {
      await customStatement('''
        CREATE INDEX IF NOT EXISTS idx_consumption_records_custody_move
        ON consumption_records(customer_stock_movement_id);
      ''');
    } catch (e) {
      log('v83: _ensureV83Indexes warning: $e');
    }
  }

  /// Schema v84 — Universal Routing (Templates/Nodes/Rework), Costing
  /// (CostSnapshots/ExtraMaterialApprovals), and Inspections (FEAT-039 Phases 2/3/4).
  Future<void> _runV84UniversalManufacturing(Migrator m) async {
    await _logMigrationStep(84, 'v84_universal_manufacturing', 'started');
    try {
      await customStatement('''
        CREATE TABLE IF NOT EXISTS routing_templates (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          code TEXT NOT NULL UNIQUE,
          name TEXT NOT NULL,
          product_id INTEGER REFERENCES products(id) ON DELETE SET NULL,
          status TEXT NOT NULL DEFAULT 'active',
          notes TEXT,
          created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now')),
          updated_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
        );
      ''');

      await customStatement('''
        CREATE TABLE IF NOT EXISTS routing_template_nodes (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          template_id INTEGER NOT NULL REFERENCES routing_templates(id) ON DELETE CASCADE,
          parent_node_id INTEGER,
          stage_order INTEGER NOT NULL DEFAULT 1,
          name TEXT NOT NULL,
          operation_type TEXT NOT NULL DEFAULT 'generic',
          technique TEXT,
          parameters_json TEXT,
          default_labor_rate REAL NOT NULL DEFAULT 0.0,
          default_machine_rate REAL NOT NULL DEFAULT 0.0,
          is_terminal INTEGER NOT NULL DEFAULT 0,
          status TEXT NOT NULL DEFAULT 'active'
        );
      ''');

      await customStatement('''
        CREATE TABLE IF NOT EXISTS manufacturing_rework_records (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          manufacturing_order_id INTEGER NOT NULL REFERENCES manufacturing_orders(id) ON DELETE CASCADE,
          original_stage_id INTEGER NOT NULL REFERENCES manufacturing_stages(id) ON DELETE CASCADE,
          rework_stage_id INTEGER,
          quantity REAL NOT NULL,
          reason TEXT NOT NULL,
          disposition_note TEXT,
          reworked_by TEXT,
          reworked_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
        );
      ''');

      await customStatement('''
        CREATE TABLE IF NOT EXISTS manufacturing_cost_snapshots (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          manufacturing_order_id INTEGER NOT NULL REFERENCES manufacturing_orders(id) ON DELETE CASCADE,
          material_cost REAL NOT NULL DEFAULT 0.0,
          labor_cost REAL NOT NULL DEFAULT 0.0,
          machine_cost REAL NOT NULL DEFAULT 0.0,
          external_cost REAL NOT NULL DEFAULT 0.0,
          other_cost REAL NOT NULL DEFAULT 0.0,
          total_actual_cost REAL NOT NULL DEFAULT 0.0,
          planned_cost REAL NOT NULL DEFAULT 0.0,
          variance REAL NOT NULL DEFAULT 0.0,
          delivered_revenue REAL NOT NULL DEFAULT 0.0,
          extra_materials_revenue REAL NOT NULL DEFAULT 0.0,
          scrap_compensation REAL NOT NULL DEFAULT 0.0,
          actual_margin REAL NOT NULL DEFAULT 0.0,
          is_frozen INTEGER NOT NULL DEFAULT 1,
          snapshot_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now')),
          notes TEXT
        );
      ''');

      await customStatement('''
        CREATE TABLE IF NOT EXISTS extra_material_approvals (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          manufacturing_order_id INTEGER NOT NULL REFERENCES manufacturing_orders(id) ON DELETE CASCADE,
          product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE CASCADE,
          quantity REAL NOT NULL,
          unit_cost_snapshot REAL NOT NULL DEFAULT 0.0,
          margin_percent REAL NOT NULL DEFAULT 0.0,
          approved_amount REAL NOT NULL DEFAULT 0.0,
          status TEXT NOT NULL DEFAULT 'pending',
          requested_by TEXT NOT NULL,
          approved_by TEXT,
          approved_at INTEGER,
          authorization_ref TEXT,
          notes TEXT,
          created_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now'))
        );
      ''');

      await customStatement('''
        CREATE TABLE IF NOT EXISTS manufacturing_inspections (
          id INTEGER NOT NULL PRIMARY KEY AUTOINCREMENT,
          manufacturing_order_id INTEGER NOT NULL REFERENCES manufacturing_orders(id) ON DELETE CASCADE,
          stage_id INTEGER REFERENCES manufacturing_stages(id) ON DELETE SET NULL,
          product_id INTEGER NOT NULL REFERENCES products(id) ON DELETE CASCADE,
          inspected_at INTEGER NOT NULL DEFAULT (strftime('%s', 'now')),
          inspected_by TEXT NOT NULL,
          result TEXT NOT NULL,
          quantity REAL NOT NULL,
          disposition_note TEXT,
          photo_refs TEXT
        );
      ''');

      Future<void> safeAddColumn(String table, String column, String typeDef) async {
        final pragma = await customSelect('PRAGMA table_info($table)').get();
        final exists = pragma.any((col) => col.data['name'] == column);
        if (!exists) {
          await customStatement('ALTER TABLE $table ADD COLUMN $column $typeDef;');
        }
      }

      await safeAddColumn('manufacturing_orders', 'routing_template_id', 'INTEGER');
      await safeAddColumn('manufacturing_orders', 'routing_code', 'TEXT');

      await safeAddColumn('manufacturing_stages', 'routing_node_id', 'INTEGER');
      await safeAddColumn('manufacturing_stages', 'parent_stage_id', 'INTEGER');
      await safeAddColumn('manufacturing_stages', 'operation_type', "TEXT NOT NULL DEFAULT 'generic'");
      await safeAddColumn('manufacturing_stages', 'technique', 'TEXT');
      await safeAddColumn('manufacturing_stages', 'parameters_json', 'TEXT');
      await safeAddColumn('manufacturing_stages', 'labor_hours', 'REAL NOT NULL DEFAULT 0.0');
      await safeAddColumn('manufacturing_stages', 'labor_rate', 'REAL NOT NULL DEFAULT 0.0');
      await safeAddColumn('manufacturing_stages', 'machine_hours', 'REAL NOT NULL DEFAULT 0.0');
      await safeAddColumn('manufacturing_stages', 'machine_rate', 'REAL NOT NULL DEFAULT 0.0');
      await safeAddColumn('manufacturing_stages', 'is_terminal', 'INTEGER NOT NULL DEFAULT 0');

      await safeAddColumn('manufacturing_stage_outputs', 'output_type', "TEXT NOT NULL DEFAULT 'primary'");

      await _ensureV84Indexes();
      await _logMigrationStep(84, 'v84_universal_manufacturing', 'completed');
    } catch (e) {
      await _logMigrationStep(
        84,
        'v84_universal_manufacturing',
        'failed',
        error: e.toString(),
      );
      rethrow;
    }
  }

  Future<void> _ensureV84Indexes() async {
    try {
      await customStatement('''
        CREATE INDEX IF NOT EXISTS idx_routing_nodes_template
        ON routing_template_nodes(template_id);
      ''');
      await customStatement('''
        CREATE INDEX IF NOT EXISTS idx_rework_records_order
        ON manufacturing_rework_records(manufacturing_order_id);
      ''');
      await customStatement('''
        CREATE INDEX IF NOT EXISTS idx_cost_snapshots_order
        ON manufacturing_cost_snapshots(manufacturing_order_id);
      ''');
      await customStatement('''
        CREATE INDEX IF NOT EXISTS idx_extra_approvals_order
        ON extra_material_approvals(manufacturing_order_id);
      ''');
      await customStatement('''
        CREATE INDEX IF NOT EXISTS idx_inspections_order
        ON manufacturing_inspections(manufacturing_order_id);
      ''');
    } catch (e) {
      log('v84: _ensureV84Indexes warning: $e');
    }
  }

}
