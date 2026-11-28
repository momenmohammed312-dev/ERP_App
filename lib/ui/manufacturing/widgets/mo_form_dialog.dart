import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:go_router/go_router.dart';
import 'package:intl/intl.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/database/dao/manufacturing_order_dao.dart'
    show isCustomerOwnedBomLine;
import 'package:pos_offline_desktop/core/database/tables/manufacturing_orders_table.dart';
import 'package:pos_offline_desktop/core/theme/madar_colors.dart';
import 'package:pos_offline_desktop/ui/customer/add_edit_customer_page.dart';
import 'package:pos_offline_desktop/ui/manufacturing/customer_material_receipt_list_screen.dart';
import 'package:pos_offline_desktop/ui/manufacturing/widgets/receipt_picker_field.dart';
import 'package:pos_offline_desktop/ui/manufacturing/widgets/searchable_customer_picker.dart';
import 'package:pos_offline_desktop/ui/manufacturing/widgets/searchable_product_picker.dart';

import 'bom_form_dialog.dart';

class MoFormDialog extends StatefulWidget {
  final AppDatabase db;
  final ManufacturingOrder? order;

  /// Secondary entry: prefill the form from a customer material receipt.
  final int? initialReceiptId;
  const MoFormDialog({
    super.key,
    required this.db,
    this.order,
    this.initialReceiptId,
  });

  @override
  State<MoFormDialog> createState() => _MoFormDialogState();
}

class _MoFormDialogState extends State<MoFormDialog> {
  final _formKey = GlobalKey<FormState>();
  final _orderNumberCtrl = TextEditingController();
  final _plannedQtyCtrl = TextEditingController();
  final _notesCtrl = TextEditingController();
  final _pieceUnitValueCtrl = TextEditingController(text: '0');
  final _serviceUnitPriceCtrl = TextEditingController(text: '0');
  final _stageNameCtrl = TextEditingController(text: 'القص والتفصيل');
  final _targetMarginCtrl = TextEditingController(text: '20');

  String _orderType = 'internal';
  String? _customerId;
  String _pricingMode = 'inclusive';
  String _scrapPolicy = 'customer_bears';

  int? _selectedBomId;
  BillOfMaterial? _selectedBom;
  Product? _finishedProduct;
  List<BillOfMaterial> _activeBoms = [];
  Map<int, Product> _productMap = {};
  // Receipt → recipe flow (for_others primary entry)
  CustomerMaterialReceipt? _selectedReceipt;
  List<CustomerMaterialReceiptItem> _selectedReceiptItems = [];
  List<BillOfMaterial> _compatibleBoms = [];
  final Map<int, Set<int>> _bomRawProductIds = {};
  bool _showAllBoms = false;
  // Raw BOM lines of the picked recipe (for-others split preview)
  List<BomItem> _selectedBomLines = [];
  List<CustomerStockBalance> _customerBalances = [];
  List<Customer> _customers = [];
  bool _loadingBoms = true;
  bool _isSubmitting = false;
  List<String> _distinctStageNames = [];
  String? _errorMessage;
  DateTime? _plannedDate;

  @override
  void initState() {
    super.initState();
    if (widget.order != null) {
      final o = widget.order!;
      _orderNumberCtrl.text = o.orderNumber;
      _plannedQtyCtrl.text = o.plannedQuantity.toString();
      _notesCtrl.text = o.notes ?? '';
      _selectedBomId = o.bomId;
      _plannedDate = o.plannedDate;
      _orderType = o.orderType ?? 'internal';
      _customerId = o.customerId;
      _pricingMode = o.pricingMode ?? 'inclusive';
      if (_orderType != 'internal') _loadCustomerBalances(_customerId);
      _scrapPolicy = o.scrapPolicy ?? 'customer_bears';
      _pieceUnitValueCtrl.text = (o.pieceUnitValue ?? 0.0).toString();
      _serviceUnitPriceCtrl.text = (o.serviceUnitPrice ?? 0.0).toString();
      _stageNameCtrl.text = o.currentStageName ?? 'القص والتفصيل';
      _targetMarginCtrl.text = (o.targetMarginPercent ?? 20.0).toString();
    } else {
      _orderNumberCtrl.text =
          'MO-${DateTime.now().millisecondsSinceEpoch.toString().substring(5)}';
      _plannedQtyCtrl.text = '1';
      _plannedDate = DateTime.now();
      _orderType = 'internal';
      _pricingMode = 'actual_cost_plus_margin';
      _scrapPolicy = 'customer_bears';
      _pieceUnitValueCtrl.text = '0';
      _serviceUnitPriceCtrl.text = '0';
    }
    _loadBoms();
    widget.db.manufacturingStageDao.getDistinctStageNames().then((names) {
      if (mounted) setState(() => _distinctStageNames = names);
    }).catchError((_) {});
    // Secondary entry: a receipt was chosen first (receipt → recipe flow).
    if (widget.initialReceiptId != null && widget.order == null) {
      _orderType = 'for_others';
      _pricingMode = 'inclusive';
      _selectReceiptById(widget.initialReceiptId!);
    }
  }

  String _formatQty(double v) =>
      v.toStringAsFixed(3).replaceFirst(RegExp(r'\.?0+$'), '');

  Future<void> _loadBoms() async {
    try {
      final boms = await widget.db.bomDao.getActiveBoms();
      final products =
          await widget.db.productDao.getAllProductsIncludingCustody();
      final customers =
          await widget.db.customerDao.getCustomersForManufacturing();
      final map = {for (var p in products) p.id: p};
      if (!mounted) return;
      setState(() {
        _activeBoms = boms;
        _productMap = map;
        _customers = customers;
        _loadingBoms = false;
        if (_selectedBomId != null) {
          final match = boms.where((b) => b.id == _selectedBomId);
          if (match.isNotEmpty) {
            _selectedBom = match.first;
            _finishedProduct = map[_selectedBom!.finishedProductId];
          } else {
            // Try to load the BOM even if inactive (for edit)
            widget.db.bomDao.getBomById(_selectedBomId!).then((b) {
              if (b != null && mounted) {
                setState(() {
                  _selectedBom = b;
                  _finishedProduct = map[b.finishedProductId];
                });
              }
            });
          }
        }
      });
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _loadingBoms = false;
        _errorMessage = 'فشل تحميل الوصفات: $e';
      });
    }
  }

  Future<void> _loadCustomerBalances(String? customerId) async {
    if (customerId == null) {
      setState(() {
        _customerBalances = [];
      });
      return;
    }
    try {
      final bals = await widget.db.customerMaterialReceiptDao
          .getAllBalancesForCustomer(customerId);
      if (!mounted) return;
      setState(() {
        _customerBalances = bals;
      });
    } catch (_) {
      // ignore
    }
  }

  /// Secondary entry helper: load a receipt by id, then run the same
  /// receipt → recipe flow as the picker.
  Future<void> _selectReceiptById(int receiptId) async {
    try {
      final receipt =
          await widget.db.customerMaterialReceiptDao.getReceiptById(receiptId);
      if (receipt != null && mounted) {
        await _onReceiptPicked(receipt);
      }
    } catch (_) {
      // leave the form empty on error; user can pick manually
    }
  }

  /// Raw-material product ids per BOM, computed lazily for the
  /// compatible-recipe filter.
  Future<void> _ensureBomProductMap() async {
    if (_bomRawProductIds.length == _activeBoms.length && _activeBoms.isNotEmpty) {
      return;
    }
    for (final b in _activeBoms) {
      try {
        final items = await widget.db.bomDao.getItemsForBom(b.id);
        _bomRawProductIds[b.id] =
            items.map((i) => i.rawMaterialProductId).toSet();
      } catch (_) {
        // ignore unloadable BOMs for the filter
      }
    }
  }

  /// Receipt picked (primary entry) or prefilled (secondary entry):
  /// fix the customer, reload custody balances + receipt items, and recompute
  /// compatible recipes. Never overwrites user-entered planned quantity.
  Future<void> _onReceiptPicked(CustomerMaterialReceipt? receipt) async {
    setState(() {
      _selectedReceipt = receipt;
      _selectedReceiptItems = [];
      _compatibleBoms = [];
      _showAllBoms = false;
      _selectedBomId = null;
      _selectedBom = null;
      _selectedBomLines = [];
      _finishedProduct = null;
    });
    if (receipt == null) return;
    setState(() => _customerId = receipt.customerId);
    await _loadCustomerBalances(receipt.customerId);
    try {
      final items = await widget.db.customerMaterialReceiptDao
          .getItemsForReceipt(receipt.id);
      await _ensureBomProductMap();
      final productIds = items.map((i) => i.productId).toSet();
      final compat = _activeBoms
          .where(
            (b) =>
                (_bomRawProductIds[b.id] ?? const <int>{})
                    .any(productIds.contains) ||
                productIds.contains(b.finishedProductId),
          )
          .toList();
      if (!mounted) return;
      setState(() {
        _selectedReceiptItems = items;
        _compatibleBoms = compat;
        // Pre-fill planned quantity only once if still untouched and single-item receipt.
        final curQty = _plannedQtyCtrl.text.trim();
        if (widget.order == null &&
            items.length == 1 &&
            (curQty.isEmpty || curQty == '1')) {
          final accepted = items.first.quantityAccepted;
          if (accepted > 0) {
            _plannedQtyCtrl.text = _formatQty(accepted);
          }
        }
      });
    } catch (_) {
      // balances already loaded; recipe filter stays empty
    }
  }

  /// Open [CustomerMaterialReceiptDialog] inline so users can receive materials
  /// directly without leaving the manufacturing order dialog.
  Future<void> _createReceiptInline() async {
    final res = await showDialog<dynamic>(
      context: context,
      barrierDismissible: false,
      builder: (_) => CustomerMaterialReceiptDialog(db: widget.db),
    );
    if (res is! CustomerMaterialReceipt || !mounted) return;

    final products =
        await widget.db.productDao.getAllProductsIncludingCustody();
    final customers =
        await widget.db.customerDao.getCustomersForManufacturing();
    if (!mounted) return;
    setState(() {
      _productMap = {for (var p in products) p.id: p};
      _customers = customers;
    });
    await _onReceiptPicked(res);
  }

  /// Receipt-flow recipe pick: keeps the supply-source split preview synced
  /// with the picked BOM.
  Future<void> _onForOthersBomPicked(int? bomId) async {
    setState(() {
      _selectedBomId = bomId;
      final m = _activeBoms.where((bb) => bb.id == bomId);
      _selectedBom = m.isNotEmpty ? m.first : null;
      _finishedProduct = _selectedBom != null
          ? _productMap[_selectedBom!.finishedProductId]
          : null;
      _selectedBomLines = [];
    });
    if (bomId == null) return;
    try {
      final items = await widget.db.bomDao.getItemsForBom(bomId);
      if (!mounted) return;
      setState(() => _selectedBomLines = items);
    } catch (_) {
      if (mounted) setState(() => _selectedBomLines = []);
    }
  }

  /// FEAT-005: create a recipe inline without leaving this dialog, then
  /// refresh the recipe list and select the new recipe (falling back to
  /// show-all when it is outside the receipt-compatibility filter).
  Future<void> _createRecipeInline() async {
    // Only prefill from the picked receipt's first item, never from unrelated
    // historical customer custody balances.
    int? defaultFinishedId;
    String? defaultYield;
    if (_selectedReceipt != null && _selectedReceiptItems.isNotEmpty) {
      final firstItem = _selectedReceiptItems.first;
      defaultFinishedId = firstItem.productId;
      if (firstItem.quantityAccepted > 0) {
        defaultYield = _formatQty(firstItem.quantityAccepted);
      }
    }
    final createdId = await showDialog<int>(
      context: context,
      barrierDismissible: false,
      builder: (_) => BomFormDialog(
        db: widget.db,
        defaultFinishedProductId: defaultFinishedId,
        defaultYield: defaultYield,
      ),
    );
    if (createdId == null || !mounted) return;
    await _loadBoms();
    if (!mounted) return;
    if (_selectedReceipt != null) {
      await _onReceiptPicked(_selectedReceipt);
      if (!mounted) return;
    }
    final match = _activeBoms.where((b) => b.id == createdId);
    setState(() {
      _selectedBomId = createdId;
      _selectedBom = match.isNotEmpty ? match.first : null;
      _finishedProduct = _selectedBom != null
          ? _productMap[_selectedBom!.finishedProductId]
          : null;
      if (_selectedBom != null && widget.order == null) {
        _plannedQtyCtrl.text = _formatQty(_selectedBom!.yieldQuantity);
      }
      if (_selectedBom != null &&
          !_compatibleBoms.any((b) => b.id == createdId)) {
        _showAllBoms = true;
      }
    });
    try {
      final items = await widget.db.bomDao.getItemsForBom(createdId);
      if (!mounted) return;
      setState(() => _selectedBomLines = items);
    } catch (_) {
      if (mounted) setState(() => _selectedBomLines = []);
    }
  }

  /// Form-side ownership preview: a line is customer-owned only when this
  /// customer holds positive available custody of that product; otherwise it is
  /// a factory-supplied line and the order auto-escalates to 'mixed' on save.
  bool _isCustomerOwnedLine(BomItem line) {
    return isCustomerOwnedBomLine(
      orderType: 'mixed',
      rawMaterialProductId: line.rawMaterialProductId,
      hasCustodyBalance: _customerBalances.any(
        (b) =>
            b.productId == line.rawMaterialProductId &&
            (b.quantityOnHand - b.quantityAllocated) > 0,
      ),
    );
  }

  /// True when at least one BOM line OR the finished product itself (same-product
  /// job-work service flow) exists in the selected customer's custody balances.
  bool get _hasCustodyOverlap {
    if (_orderType == 'internal' ||
        _selectedBom == null ||
        _customerId == null) {
      return true;
    }
    final availableProductIds = _customerBalances
        .where((b) => (b.quantityOnHand - b.quantityAllocated) > 0)
        .map((b) => b.productId)
        .toSet();
    if (availableProductIds.isEmpty) return false;
    if (availableProductIds.contains(_selectedBom!.finishedProductId)) {
      return true;
    }
    return _selectedBomLines.any(
      (l) => availableProductIds.contains(l.rawMaterialProductId),
    );
  }

  bool get _autoMixed =>
      _orderType == 'for_others' &&
      _selectedBomLines.isNotEmpty &&
      _selectedBomLines.any((l) => !_isCustomerOwnedLine(l));

  Widget _buildZeroCustodyWarningBanner() {
    final theme = Theme.of(context);
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: theme.colorScheme.errorContainer.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(8),
        border: Border.all(color: theme.colorScheme.error),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(
            Icons.warning_amber_rounded,
            color: theme.colorScheme.error,
            size: 20,
          ),
          const Gap(8),
          Expanded(
            child: Text(
              'تنبيه: لا توجد أي خامة من هذه الوصفة ضمن عهدة هذا العميل. اختر وصفة تحتوي على خامة العهدة أو أنشئ إذن استلام للخامة أولاً حتى لا يُخصم الطلب بالكامل من مخزون المصنع.',
              style: TextStyle(
                fontSize: 12,
                fontWeight: FontWeight.w600,
                color: theme.colorScheme.onErrorContainer,
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildCustodySummaryCard() {
    final activeBalances = _customerBalances
        .where((b) => (b.quantityOnHand - b.quantityAllocated) > 0)
        .toList();
    return Container(
      width: double.infinity,
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.bgSurface.withValues(alpha: 0.45),
        borderRadius: BorderRadius.circular(10),
        border: Border.all(color: context.borderColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              const Icon(Icons.inventory_2_outlined,
                  size: 16, color: Colors.teal),
              const Gap(6),
              Text(
                _selectedReceipt != null
                    ? 'خامات إذن الاستلام (${_selectedReceipt!.receiptNumber})'
                    : 'خامات عهدة العميل المتاحة',
                style: TextStyle(
                  fontSize: 12,
                  fontWeight: FontWeight.bold,
                  color: context.textPrimary,
                ),
              ),
            ],
          ),
          const Gap(8),
          if (_selectedReceipt != null && _selectedReceiptItems.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: _selectedReceiptItems.map((it) {
                final p = _productMap[it.productId];
                final bal = _customerBalances
                    .where((b) => b.productId == it.productId)
                    .fold<double>(
                      0.0,
                      (s, b) => s + (b.quantityOnHand - b.quantityAllocated),
                    );
                return Chip(
                  visualDensity: VisualDensity.compact,
                  avatar: const Icon(Icons.check_circle_outline,
                      size: 14, color: Colors.teal),
                  label: Text(
                    '${p?.name ?? '#${it.productId}'} • مقبول: ${_formatQty(it.quantityAccepted)} • متاح بالعهدة: ${_formatQty(bal)}',
                    style: const TextStyle(fontSize: 11),
                  ),
                );
              }).toList(),
            )
          else if (activeBalances.isNotEmpty)
            Wrap(
              spacing: 8,
              runSpacing: 6,
              children: activeBalances.map((b) {
                final p = _productMap[b.productId];
                final avail = b.quantityOnHand - b.quantityAllocated;
                final suffix = [
                  if (b.color != null) b.color!,
                  if (b.size != null) b.size!,
                ].join(' - ');
                return Chip(
                  visualDensity: VisualDensity.compact,
                  label: Text(
                    '${p?.name ?? '#${b.productId}'}${suffix.isNotEmpty ? ' ($suffix)' : ''} — متاح: ${_formatQty(avail)}',
                    style: const TextStyle(fontSize: 11),
                  ),
                );
              }).toList(),
            )
          else
            Text(
              'لا توجد خامات عهدة مسجلة لهذا العميل بعد — يمكنك إنشاء إذن استلام جديد أعلاه.',
              style: TextStyle(fontSize: 12, color: context.textSecondary),
            ),
        ],
      ),
    );
  }

  Widget _buildBomOwnershipSplit() {
    final theme = Theme.of(context);
    final planned = double.tryParse(_plannedQtyCtrl.text.trim()) ?? 0;
    final yieldQty =
        (_selectedBom!.yieldQuantity > 0) ? _selectedBom!.yieldQuantity : 1.0;
    final factor = planned / yieldQty;
    final customerLines = <BomItem>[];
    final factoryLines = <BomItem>[];
    for (final l in _selectedBomLines) {
      (_isCustomerOwnedLine(l) ? customerLines : factoryLines).add(l);
    }
    Widget section(
      IconData icon,
      String label,
      Color tint,
      List<BomItem> lines,
      bool fromCustody,
    ) {
      final rows = <Widget>[];
      for (final l in lines) {
        final p = _productMap[l.rawMaterialProductId];
        final waste =
            l.wastePercentageOverride ?? _selectedBom!.wastePercentage;
        final required = l.quantityRequired * factor * (1 + waste / 100);
        final double available;
        if (fromCustody) {
          available = _customerBalances
              .where((b) => b.productId == l.rawMaterialProductId)
              .fold(
                0.0,
                (s, b) => s + (b.quantityOnHand - b.quantityAllocated),
              );
        } else {
          available =
              (_productMap[l.rawMaterialProductId]?.quantity ?? 0).toDouble();
        }
        rows.add(const Gap(4));
        rows.add(
          Text(
            '${p?.name ?? '#${l.rawMaterialProductId}'}  المطلوب: ${_formatQty(required)} — المتاح: ${_formatQty(available)}',
            style: const TextStyle(fontSize: 12),
          ),
        );
      }
      return Container(
        width: double.infinity,
        padding: const EdgeInsets.all(8),
        decoration: BoxDecoration(
          color: tint.withValues(alpha: 0.12),
          borderRadius: BorderRadius.circular(8),
        ),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Icon(icon, size: 14, color: tint),
                const Gap(6),
                Expanded(
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
              ],
            ),
            if (rows.isEmpty) ...[
              const Gap(4),
              Text(
                'لا توجد سطور مطابقة هنا',
                style: TextStyle(fontSize: 11, color: context.textSecondary),
              ),
            ] else
              ...rows,
          ],
        ),
      );
    }

    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        if (!_hasCustodyOverlap) ...[
          _buildZeroCustodyWarningBanner(),
          const Gap(8),
        ],
        Text(
          'توزيع سطور الوصفة على مصادر التوريد',
          style: theme.textTheme.bodySmall?.copyWith(
            fontWeight: FontWeight.bold,
          ),
        ),
        const Gap(8),
        section(
          Icons.person,
          'سطور العميل — تخصم من عهدته',
          Colors.teal,
          customerLines,
          true,
        ),
        if (factoryLines.isNotEmpty) ...[
          const Gap(8),
          section(
            Icons.factory_outlined,
            'سطور المصنع — تخصم من مخزن المصنع',
            Colors.blue,
            factoryLines,
            false,
          ),
          const Gap(8),
          Text(
            'سيحفظ الأمر كمختلط: عهدة العميل + مخزن المصنع',
            style: theme.textTheme.bodySmall?.copyWith(
              fontStyle: FontStyle.italic,
            ),
          ),
        ],
      ],
    );
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    if (_orderType == 'internal' && _selectedBomId == null) {
      setState(() => _errorMessage = 'يرجى اختيار الوصفة (BOM)');
      return;
    }
    if (_orderType != 'internal' && _selectedReceipt == null) {
      setState(() => _errorMessage = 'يرجى اختيار إذن الاستلام من العميل');
      return;
    }
    if (_orderType != 'internal' && _selectedBomId == null) {
      setState(() => _errorMessage = 'يرجى اختيار الوصفة (BOM)');
      return;
    }
    if (_orderType != 'internal' &&
        (_customerId == null || _customerId!.isEmpty)) {
      setState(() => _errorMessage = 'يرجى اختيار العميل لأمر تشغيل للغير');
      return;
    }
    if (_orderType != 'internal' && !_hasCustodyOverlap) {
      const msg =
          'لا توجد أي خامة من هذه الوصفة ضمن عهدة هذا العميل — اختر وصفة مطابقة أو أنشئ إذن استلام للخامة أولاً';
      setState(() => _errorMessage = msg);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: const Text(msg), backgroundColor: Colors.red.shade700),
      );
      return;
    }
    final qty = double.tryParse(_plannedQtyCtrl.text.trim());
    if (qty == null || qty <= 0) {
      setState(() => _errorMessage = 'الكمية المخططة غير صحيحة');
      return;
    }
    // Check orderNumber uniqueness on create
    final orderNumber = _orderNumberCtrl.text.trim();
    if (widget.order == null) {
      final existing = await widget.db.manufacturingOrderDao.getByOrderNumber(
        orderNumber,
      );
      if (existing != null) {
        setState(() => _errorMessage = 'رقم الأمر موجود بالفعل');
        return;
      }
    }

    final pieceVal = double.tryParse(_pieceUnitValueCtrl.text.trim()) ?? 0.0;
    final servicePrice =
        double.tryParse(_serviceUnitPriceCtrl.text.trim()) ?? 0.0;
    // Auto-escalate to 'mixed' when the picked recipe includes lines the
    // customer does not own (factory-supplied materials — see _autoMixed).
    final saveType = _autoMixed ? 'mixed' : _orderType;

    setState(() {
      _isSubmitting = true;
      _errorMessage = null;
    });

    try {
      // Resolve finishedProductId from BOM if not already
      BillOfMaterial? bom = _selectedBom;
      bom ??= await widget.db.bomDao.getBomById(_selectedBomId!);
      if (bom == null) throw Exception('الوصفة غير موجودة');
      final finishedId = bom.finishedProductId;

      if (widget.order == null) {
        if (_orderType == 'internal') {
          final companion = ManufacturingOrdersCompanion(
            orderNumber: Value(orderNumber),
            bomId: Value(_selectedBomId!),
            finishedProductId: Value(finishedId),
            plannedQuantity: Value(qty),
            plannedDate: Value(_plannedDate),
            orderType: Value(_orderType),
            customerId: Value(_orderType == 'internal' ? null : _customerId),
            pricingMode: Value(_pricingMode),
            targetMarginPercent:
                Value(double.tryParse(_targetMarginCtrl.text.trim())),
            scrapPolicy: Value(_orderType == 'internal' ? null : _scrapPolicy),
            pieceUnitValue: Value(_orderType == 'internal' ? 0.0 : pieceVal),
            serviceUnitPrice: Value(
              _orderType == 'internal' ? 0.0 : servicePrice,
            ),
            notes: Value(
              _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
            ),
            status: const Value(ManufacturingOrderStatus.planned),
          );
          await widget.db.manufacturingOrderDao.createOrder(
            companion,
            initialStageName: _stageNameCtrl.text.trim().isNotEmpty
                ? _stageNameCtrl.text.trim()
                : null,
          );
        } else {
          // Recipe-based for-others order: real BOM + finished product from
          // the recipe. Direct-input fields stay null so completion goes
          // through the BOM path (customer custody per BOM line, factory
          // finished stock never touched).
          await widget.db.manufacturingOrderDao.createJobWorkOrder(
            orderNumber: orderNumber,
            orderType: saveType,
            customerId: _customerId!,
            bomId: _selectedBomId!,
            finishedProductId: finishedId,
            plannedQuantity: qty,
            plannedDate: _plannedDate,
            pricingMode: _pricingMode,
            scrapPolicy: _scrapPolicy,
            pieceUnitValue: pieceVal,
            serviceUnitPrice: servicePrice,
            notes: _notesCtrl.text.trim().isEmpty
                ? null
                : _notesCtrl.text.trim(),
            initialStageName: _stageNameCtrl.text.trim().isNotEmpty
                ? _stageNameCtrl.text.trim()
                : null,
            targetMarginPercent: double.tryParse(_targetMarginCtrl.text.trim()),
          );
        }
      } else {
        // Update allowed only for planned orders in Phase 3 (no stock effect)
        if (widget.order!.status != ManufacturingOrderStatus.planned) {
          throw StateError(
            'لا يمكن تعديل أمر غير مخطط (الحالة الحالية: ${widget.order!.status})',
          );
        }
        final updated = widget.order!.copyWith(
          orderNumber: orderNumber,
          bomId: _selectedBomId!,
          finishedProductId: finishedId,
          plannedQuantity: qty,
          plannedDate: Value(_plannedDate),
          orderType: Value(saveType),
          customerId: Value(_orderType == 'internal' ? null : _customerId),
          pricingMode: Value(_pricingMode),
          targetMarginPercent:
              Value(double.tryParse(_targetMarginCtrl.text.trim())),
          currentStageName: Value(_stageNameCtrl.text.trim().isNotEmpty
              ? _stageNameCtrl.text.trim()
              : widget.order!.currentStageName),
          scrapPolicy: Value(_orderType == 'internal' ? null : _scrapPolicy),
          pieceUnitValue: Value(_orderType == 'internal' ? 0.0 : pieceVal),
          serviceUnitPrice: Value(
            _orderType == 'internal' ? 0.0 : servicePrice,
          ),
          notes: Value(
            _notesCtrl.text.trim().isEmpty ? null : _notesCtrl.text.trim(),
          ),
          updatedAt: DateTime.now(),
        );
        await widget.db.manufacturingOrderDao.updateOrder(updated);
      }
      if (mounted) Navigator.of(context).pop(true);
    } catch (e) {
      setState(() {
        _isSubmitting = false;
        _errorMessage = 'فشل الحفظ: $e';
      });
    }
  }

  @override
  void dispose() {
    _orderNumberCtrl.dispose();
    _plannedQtyCtrl.dispose();
    _notesCtrl.dispose();
    _pieceUnitValueCtrl.dispose();
    _serviceUnitPriceCtrl.dispose();
    _stageNameCtrl.dispose();
    _targetMarginCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final screen = MediaQuery.sizeOf(context);
    final isMobile = screen.width < 600;
    final isEdit = widget.order != null;
    final canEdit =
        !isEdit || widget.order!.status == ManufacturingOrderStatus.planned;

    return Dialog(
      insetPadding: EdgeInsets.symmetric(
        horizontal: isMobile ? 12 : 24,
        vertical: isMobile ? 16 : 24,
      ),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(16)),
      child: ConstrainedBox(
        constraints: BoxConstraints(
          maxWidth: 600,
          maxHeight: screen.height * 0.9,
        ),
        child: Padding(
          padding: EdgeInsets.all(isMobile ? 16 : 24),
          child: SingleChildScrollView(
            child: Form(
              key: _formKey,
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  Row(
                    children: [
                      Icon(
                        isEdit ? Icons.edit : Icons.add,
                        color: theme.colorScheme.primary,
                        size: 28,
                      ),
                      const Gap(12),
                      Expanded(
                        child: Text(
                          isEdit ? 'تعديل أمر التصنيع' : 'أمر تصنيع جديد',
                          style: theme.textTheme.titleLarge?.copyWith(
                            fontWeight: FontWeight.bold,
                          ),
                        ),
                      ),
                      IconButton(
                        icon: const Icon(Icons.close),
                        onPressed: () => Navigator.pop(context),
                      ),
                    ],
                  ),
                  const Divider(height: 24),
                  if (_errorMessage != null) ...[
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: theme.colorScheme.errorContainer,
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Text(
                        _errorMessage!,
                        style: TextStyle(
                          color: theme.colorScheme.onErrorContainer,
                        ),
                      ),
                    ),
                    const Gap(16),
                  ],
                  if (!canEdit)
                    Container(
                      padding: const EdgeInsets.all(12),
                      decoration: BoxDecoration(
                        color: Colors.amber.withValues(alpha: 0.15),
                        borderRadius: BorderRadius.circular(8),
                        border: Border.all(
                          color: Colors.amber.withValues(alpha: 0.4),
                        ),
                      ),
                      child: Text(
                        'هذا الأمر في حالة "${widget.order!.status}" ولا يمكن تعديل بياناته الأساسية في هذه المرحلة.',
                        style: TextStyle(color: Colors.amber.shade800),
                      ),
                    ),
                  if (!canEdit) const Gap(16),
                  if (_loadingBoms)
                    const Center(child: CircularProgressIndicator())
                  else ...[
                    if (_activeBoms.isEmpty) ...[
                      Container(
                        width: double.infinity,
                        padding: const EdgeInsets.all(12),
                        decoration: BoxDecoration(
                          color: Colors.amber.withValues(alpha: 0.15),
                          borderRadius: BorderRadius.circular(8),
                          border: Border.all(
                            color: Colors.amber.withValues(alpha: 0.4),
                          ),
                        ),
                        child: Wrap(
                          spacing: 8,
                          runSpacing: 8,
                          crossAxisAlignment: WrapCrossAlignment.center,
                          alignment: WrapAlignment.spaceBetween,
                          children: [
                            Text(
                              'لا توجد وصفات. أنشئ وصفة أولاً',
                              style: TextStyle(
                                fontWeight: FontWeight.bold,
                                color: theme.colorScheme.onSurfaceVariant,
                              ),
                            ),
                            FilledButton.icon(
                              onPressed: () {
                                Navigator.of(context).pop(true);
                                context.push('/manufacturing/bom');
                              },
                              icon: const Icon(Icons.add),
                              label: const Text('إنشاء وصفة'),
                            ),
                          ],
                        ),
                      ),
                      const Gap(12),
                    ],
                    DropdownButtonFormField<String>(
                      initialValue: _orderType,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'نوع الأمر *',
                        border: OutlineInputBorder(),
                      ),
                      items: const [
                        DropdownMenuItem(
                          value: 'internal',
                          child: Text(
                            'تصنيع داخلي (مخزون المصنع)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                        DropdownMenuItem(
                          value: 'for_others',
                          child: Text(
                            'تشغيل للغير (خامات العميل)',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                      ],
                      onChanged: canEdit
                          ? (v) => setState(() {
                                _orderType = v ?? 'internal';
                                _pricingMode = _orderType == 'internal'
                                    ? 'actual_cost_plus_margin'
                                    : 'inclusive';
                                _selectedBomId = null;
                                _selectedBom = null;
                                _selectedBomLines = [];
                                _customerId = null;
                                _customerBalances = [];
                                _selectedReceipt = null;
                                _selectedReceiptItems = [];
                                _compatibleBoms = [];
                                _showAllBoms = false;
                                _finishedProduct = null;
                                _errorMessage = null;
                              })
                          : null,
                    ),
                    const Gap(16),
                    if (_orderType == 'internal') ...[
                      Row(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Expanded(
                            child: DropdownButtonFormField<int>(
                              initialValue: _selectedBomId,
                              isExpanded: true,
                              decoration: const InputDecoration(
                                labelText: 'الوصفة (BOM) *',
                                border: OutlineInputBorder(),
                              ),
                              items: _activeBoms
                                  .map(
                                    (b) => DropdownMenuItem(
                                      value: b.id,
                                      child: Text(
                                        '${b.name} (${_productMap[b.finishedProductId]?.name ?? b.finishedProductId})',
                                        overflow: TextOverflow.ellipsis,
                                      ),
                                    ),
                                  )
                                  .toList(),
                              onChanged: canEdit
                                  ? (v) {
                                      setState(() {
                                        _selectedBomId = v;
                                        final m = _activeBoms
                                            .where((bb) => bb.id == v);
                                        _selectedBom =
                                            m.isNotEmpty ? m.first : null;
                                        _finishedProduct = _selectedBom != null
                                            ? _productMap[
                                                _selectedBom!.finishedProductId]
                                            : null;
                                        if (_selectedBom != null &&
                                            widget.order == null) {
                                          _plannedQtyCtrl.text = _formatQty(
                                              _selectedBom!.yieldQuantity);
                                        }
                                      });
                                    }
                                  : null,
                            ),
                          ),
                          if (canEdit) ...[
                            const Gap(8),
                            FilledButton.tonalIcon(
                              onPressed: _createRecipeInline,
                              icon: const Icon(Icons.add, size: 18),
                              label: const Text('وصفة جديدة'),
                            ),
                          ],
                        ],
                      ),
                    ] else ...[
                      // Step 1 — pick or create the customer material receipt first.
                      ReceiptPickerField(
                        db: widget.db,
                        label: 'إذن الاستلام من العميل *',
                        initialReceiptId: _selectedReceipt?.id,
                        enabled: canEdit,
                        validator: (r) =>
                            r == null ? 'يرجى اختيار إذن الاستلام' : null,
                        onChanged: (r) => _onReceiptPicked(r),
                      ),
                      if (canEdit) ...[
                        const Gap(8),
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: FilledButton.tonalIcon(
                            key: const Key('mo-new-receipt-btn'),
                            onPressed: _createReceiptInline,
                            icon: const Icon(Icons.add_box_outlined, size: 18),
                            label: const Text('إذن استلام جديد'),
                          ),
                        ),
                      ],
                      const Gap(16),
                      // Step 2 — pick a recipe; compatible BOMs first.
                      DropdownButtonFormField<int>(
                        initialValue: _selectedBomId,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'الوصفة (BOM) *',
                          border: OutlineInputBorder(),
                        ),
                        items: (_showAllBoms ? _activeBoms : _compatibleBoms)
                            .map(
                              (b) => DropdownMenuItem(
                                value: b.id,
                                child: Text(
                                  '${b.name} (${_productMap[b.finishedProductId]?.name ?? b.finishedProductId})',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: canEdit ? _onForOthersBomPicked : null,
                      ),
                      if (canEdit)
                        Align(
                          alignment: AlignmentDirectional.centerStart,
                          child: TextButton.icon(
                            onPressed: _createRecipeInline,
                            icon: const Icon(Icons.playlist_add),
                            label: const Text('وصفة جديدة'),
                          ),
                        ),
                      if (_selectedReceipt != null &&
                          _compatibleBoms.isEmpty &&
                          !_showAllBoms)
                        const Padding(
                          padding: EdgeInsets.only(top: 4),
                          child: Text(
                            'لا توجد وصفات متوافقة مع أصناف هذا الإذن — فعّل عرض الكل',
                            style: TextStyle(fontSize: 12),
                          ),
                        ),
                      Row(
                        children: [
                          Checkbox(
                            value: _showAllBoms,
                            onChanged: canEdit
                                ? (v) =>
                                    setState(() => _showAllBoms = v ?? false)
                                : null,
                          ),
                          const Text(
                            'عرض كل الوصفات',
                            style: TextStyle(fontSize: 13),
                          ),
                        ],
                      ),
                      const Gap(8),
                      if (_selectedBom != null && _selectedBomLines.isNotEmpty)
                        _buildBomOwnershipSplit()
                      else if (_selectedBom != null && !_hasCustodyOverlap)
                        _buildZeroCustodyWarningBanner(),
                      const Gap(12),
                      SearchableCustomerPicker(
                        db: widget.db,
                        customers: _customers,
                        initialCustomerId: _customerId,
                        label: 'العميل *',
                        enabled: canEdit && _selectedReceipt == null,
                        onSelected: (c) {
                          setState(() => _customerId = c?.id);
                          _loadCustomerBalances(c?.id);
                        },
                        onAddNewCustomer: (canEdit && _selectedReceipt == null)
                            ? () async {
                                final newCustId =
                                    await Navigator.of(context).push<String?>(
                                  MaterialPageRoute(
                                    builder: (context) =>
                                        const AddEditCustomerPage(),
                                  ),
                                );
                                if (newCustId != null && mounted) {
                                  final customers = await widget.db.customerDao
                                      .getCustomersForManufacturing();
                                  if (!mounted) return;
                                  setState(() {
                                    _customers = customers;
                                    _customerId = newCustId;
                                  });
                                  await _loadCustomerBalances(newCustId);
                                }
                              }
                            : null,
                      ),
                      const Gap(16),
                      _buildCustodySummaryCard(),
                      const Gap(16),
                      SearchableProductPicker(
                        db: widget.db,
                        label: 'المنتج النهائي الموجه للعميل *',
                        includeCustody: true,
                        initialProductId: _finishedProduct?.id,
                        // Fixed by the chosen recipe.
                        enabled: canEdit && _selectedBomId == null,
                        onChanged: (p) => setState(() => _finishedProduct = p),
                      ),
                    ],
                    const Gap(16),
                    // المرحلة الأولية
                    TextFormField(
                      controller: _stageNameCtrl,
                      enabled: canEdit,
                      decoration: const InputDecoration(
                        labelText: 'اسم المرحلة الأولى / الحالية *',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.layers_outlined),
                        helperText:
                            'يمكنك اختيار مرحلة سريعة أو كتابة مرحلة مخصصة',
                      ),
                      validator: (v) => v == null || v.trim().isEmpty
                          ? 'اسم المرحلة مطلوب'
                          : null,
                    ),
                    const Gap(6),
                    Wrap(
                      spacing: 8,
                      runSpacing: 4,
                      children: {
                        'مرحلة أولى',
                        'القص والتفصيل',
                        'تجميع ونجارة',
                        'صنفرة ودهان',
                        'الخياطة والتجميع',
                        'تعبئة وتغليف',
                        'فحص الجودة',
                        ..._distinctStageNames,
                      }
                          .take(10)
                          .map((stg) => ActionChip(
                                avatar: const Icon(Icons.subdirectory_arrow_left,
                                    size: 14),
                                label: Text(stg,
                                    style: const TextStyle(fontSize: 12)),
                                onPressed: canEdit
                                    ? () =>
                                        setState(() => _stageNameCtrl.text = stg)
                                    : null,
                              ))
                          .toList(),
                    ),
                    const Gap(16),
                    DropdownButtonFormField<String>(
                      initialValue: _pricingMode,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'نظام التسعير *',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.request_quote_outlined),
                      ),
                      items: _orderType == 'internal'
                          ? const [
                              DropdownMenuItem(
                                value: 'actual_cost_plus_margin',
                                child: Text(
                                  'التكلفة الفعلية + هامش ربح مستهدف',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'per_stage_or_size',
                                child: Text(
                                  'تسعير حسب المرحلة / المقاس',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'standard_cost',
                                child: Text(
                                  'تكلفة معيارية قياسية',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ]
                          : const [
                              DropdownMenuItem(
                                value: 'inclusive',
                                child: Text(
                                  'شامل (سعر مصنعية للوحدة التامة)',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'separate',
                                child: Text(
                                  'منفصل (أجر تشغيل + تكلفة خامات المصنع)',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                              DropdownMenuItem(
                                value: 'per_stage',
                                child: Text(
                                  'حسب أجر كل مرحلة إنتاجية',
                                  overflow: TextOverflow.ellipsis,
                                ),
                              ),
                            ],
                      onChanged: canEdit
                          ? (v) => setState(() => _pricingMode = v ??
                              (_orderType == 'internal'
                                  ? 'actual_cost_plus_margin'
                                  : 'inclusive'))
                          : null,
                    ),
                    if (_orderType == 'internal' &&
                        _pricingMode == 'actual_cost_plus_margin') ...[
                      const Gap(16),
                      TextFormField(
                        controller: _targetMarginCtrl,
                        enabled: canEdit,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'نسبة هامش الربح المستهدف % *',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.trending_up),
                          suffixText: '%',
                          helperText:
                              'تستخدم لاحتساب سعر البيع المقترح بناءً على التكلفة الفعلية',
                        ),
                        validator: (v) {
                          final val = double.tryParse(v ?? '');
                          if (val == null || val < 0) {
                            return 'أدخل نسبة مئوية صحيحة >= 0';
                          }
                          return null;
                        },
                      ),
                    ],
                    if (_orderType != 'internal') ...[
                      const Gap(16),
                      TextFormField(
                        controller: _serviceUnitPriceCtrl,
                        enabled: canEdit,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'سعر أجر التشغيل للوحدة (ج.م) *',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.attach_money),
                          helperText: 'أجر تصنيع الوحدة الواحدة لصالح العميل',
                        ),
                        validator: (v) {
                          if (_orderType != 'internal') {
                            final p = double.tryParse(v ?? '');
                            if (p == null || p < 0) {
                              return 'أدخل سعر تشغيل صحيح >= 0';
                            }
                          }
                          return null;
                        },
                      ),
                      const Gap(16),
                      DropdownButtonFormField<String>(
                        initialValue: _scrapPolicy,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'سياسة الهالك المتفق عليها *',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.policy_outlined),
                        ),
                        items: const [
                          DropdownMenuItem(
                            value: 'customer_bears',
                            child: Text(
                              'العميل يتحمل الهالك (بدون تعويض)',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'factory_pays_piece_value',
                            child: Text(
                              'المصنع يعوض قيمة القطعة (يخصم من الفاتورة)',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'factory_bears_labour_only',
                            child: Text(
                              'المصنع يتنازل عن أجر التشغيل فقط',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                          DropdownMenuItem(
                            value: 'factory_replaces_piece',
                            child: Text(
                              'المصنع يستبدل القطعة التالفة من مخزونه',
                              overflow: TextOverflow.ellipsis,
                            ),
                          ),
                        ],
                        onChanged: canEdit
                            ? (v) => setState(
                                  () => _scrapPolicy = v ?? 'customer_bears',
                                )
                            : null,
                      ),
                      const Gap(16),
                      TextFormField(
                        controller: _pieceUnitValueCtrl,
                        enabled: canEdit,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        decoration: const InputDecoration(
                          labelText: 'القيمة التقديرية للقطعة (للتعويض) ج.م',
                          border: OutlineInputBorder(),
                          prefixIcon: Icon(Icons.price_check),
                          helperText:
                              'تستخدم لحساب قيمة التعويض عند خطأ المصنع',
                        ),
                        validator: (v) {
                          if (_orderType != 'internal' &&
                              _scrapPolicy == 'factory_pays_piece_value') {
                            final val = double.tryParse(v ?? '');
                            if (val == null || val < 0) {
                              return 'أدخل قيمة قطعة صحيحة';
                            }
                          }
                          return null;
                        },
                      ),
                    ],
                    const Gap(16),
                  ],
                  TextFormField(
                    controller: _orderNumberCtrl,
                    enabled: canEdit,
                    decoration: const InputDecoration(
                      labelText: 'رقم الأمر *',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.tag),
                    ),
                    validator: (v) =>
                        v == null || v.trim().isEmpty ? 'رقم الأمر مطلوب' : null,
                  ),
                  const Gap(16),
                  TextFormField(
                    controller: _plannedQtyCtrl,
                    enabled: canEdit,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'الكمية المخططة *',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.numbers),
                      helperText: 'عدد وحدات المنتج النهائي المطلوب إنتاجها',
                    ),
                    validator: (v) {
                      final n = double.tryParse(v ?? '');
                      if (n == null || n <= 0) return 'أدخل كمية صحيحة > 0';
                      return null;
                    },
                  ),
                  const Gap(16),
                  InkWell(
                    onTap: canEdit
                        ? () async {
                            final picked = await showDatePicker(
                              context: context,
                              initialDate: _plannedDate ?? DateTime.now(),
                              firstDate: DateTime(2020),
                              lastDate: DateTime(2100),
                            );
                            if (picked != null) {
                              setState(() => _plannedDate = picked);
                            }
                          }
                        : null,
                    child: InputDecorator(
                      decoration: const InputDecoration(
                        labelText: 'تاريخ التنفيذ المخطط',
                        border: OutlineInputBorder(),
                        prefixIcon: Icon(Icons.calendar_today),
                      ),
                      child: Text(
                        _plannedDate != null
                            ? DateFormat('yyyy/MM/dd').format(_plannedDate!)
                            : 'بدون تاريخ',
                      ),
                    ),
                  ),
                  const Gap(16),
                  TextFormField(
                    controller: _notesCtrl,
                    enabled: canEdit,
                    maxLines: 2,
                    decoration: const InputDecoration(
                      labelText: 'ملاحظات',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.note_alt_outlined),
                    ),
                  ),
                  const Gap(24),
                  Row(
                    mainAxisAlignment: MainAxisAlignment.end,
                    children: [
                      TextButton(
                        onPressed: _isSubmitting
                            ? null
                            : () => Navigator.pop(context),
                        child: const Text('إلغاء'),
                      ),
                      const Gap(12),
                      if (canEdit)
                        ElevatedButton.icon(
                          onPressed: _isSubmitting ? null : _submit,
                          icon: _isSubmitting
                              ? const SizedBox(
                                  width: 18,
                                  height: 18,
                                  child: CircularProgressIndicator(
                                    strokeWidth: 2,
                                  ),
                                )
                              : Icon(isEdit ? Icons.save : Icons.check),
                          label: Text(isEdit ? 'حفظ التعديلات' : 'إنشاء الأمر'),
                        ),
                    ],
                  ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
