import 'package:drift/drift.dart' hide Column;
import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:pos_offline_desktop/core/config/app_features.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/services/audit_log_service.dart';
import 'package:pos_offline_desktop/core/theme/madar_colors.dart';
import 'package:pos_offline_desktop/l10n/l10n.dart';

class ProductForm extends StatefulWidget {
  final Product? product; // لو null → إضافة، لو مش null → تعديل
  final AppDatabase db;
  final String? initialName;
  final String? initialProductType;

  const ProductForm({
    super.key,
    this.product,
    required this.db,
    this.initialName,
    this.initialProductType,
  });

  @override
  State<ProductForm> createState() => _ProductFormState();
}

class _ProductFormState extends State<ProductForm> {
  final _formKey = GlobalKey<FormState>();
  late TextEditingController nameCtrl;
  late TextEditingController priceCtrl;
  late TextEditingController costPriceCtrl;
  late TextEditingController quantityCtrl;
  late TextEditingController minStockCtrl;
  late TextEditingController barcodeCtrl;
  late TextEditingController categoryCtrl;
  late TextEditingController unitCtrl;
  late TextEditingController cartonQtyCtrl;
  late TextEditingController cartonPriceCtrl;
  String selectedStatus = 'Active';
  bool isBarneka = false;
  // null = standard, 'raw_material' | 'semi_finished' | 'finished_product' | 'custody_only'
  String? selectedProductType;

  // أصناف المنتج (ألوان/فئات): موجودة (من الـ DB) + مسودات جديدة + محذوفة + معدلة.
  List<ProductVariant> _variants = [];
  final List<_VariantDraft> _drafts = [];
  final Set<int> _removedVariantIds = {};
  final Set<int> _dirtyVariantIds = {};
  bool _loadingVariants = false;
  bool _saving = false;

  @override
  void initState() {
    super.initState();
    nameCtrl = TextEditingController(
      text: widget.product?.name ?? widget.initialName ?? '',
    );
    priceCtrl = TextEditingController(
      text: widget.product?.price.toString() ?? '',
    );
    costPriceCtrl = TextEditingController(
      text: widget.product?.costPrice?.toString() ?? '',
    );
    quantityCtrl = TextEditingController(
      text: widget.product?.quantity.toString() ?? '',
    );
    minStockCtrl = TextEditingController(
      text: widget.product?.minStockLevel.toString() ?? '0',
    );
    barcodeCtrl = TextEditingController(text: widget.product?.barcode ?? '');
    categoryCtrl = TextEditingController(text: widget.product?.category ?? '');
    unitCtrl = TextEditingController(text: widget.product?.unit ?? 'قطعة');
    cartonQtyCtrl = TextEditingController(
      text: widget.product?.cartonQuantity?.toString() ?? '',
    );
    cartonPriceCtrl = TextEditingController(
      text: widget.product?.cartonPrice?.toString() ?? '',
    );
    selectedStatus = widget.product?.status ?? 'Active';
    isBarneka = widget.product?.barneka ?? false;
    selectedProductType =
        widget.product?.productType ?? widget.initialProductType;
    if (widget.product != null) _loadVariants();
  }

  Future<void> _loadVariants() async {
    setState(() => _loadingVariants = true);
    try {
      final list = await widget.db.productVariantDao.getVariantsByProduct(
        widget.product!.id,
      );
      if (mounted) {
        setState(() {
          _variants = list;
          _loadingVariants = false;
        });
      }
    } catch (_) {
      if (mounted) setState(() => _loadingVariants = false);
    }
  }

  List<ProductVariant> get _activeVariants =>
      _variants.where((v) => !_removedVariantIds.contains(v.id)).toList();

  bool get _hasVariants => _activeVariants.isNotEmpty || _drafts.isNotEmpty;

  /// مجموع كميات الأصناف — يصبح كمية الأب تلقائيًا عند الحفظ.
  int get _variantsTotal =>
      _activeVariants.fold<int>(0, (s, v) => s + v.quantity) +
      _drafts.fold<int>(0, (s, d) => s + d.quantity);

  /// فحص تعارض باركود صنف مع المنتجات والأصناف الأخرى.
  Future<String?> _variantBarcodeConflict(
    String barcode, {
    int? excludeVariantId,
  }) async {
    final p = await widget.db.productDao.getProductByBarcode(barcode);
    if (p != null && (widget.product == null || p.id != widget.product!.id)) {
      return 'الباركود مستخدم بالفعل للمنتج «${p.name}»';
    }
    final v = await widget.db.productVariantDao.getVariantByBarcode(barcode);
    if (v != null &&
        v.id != excludeVariantId &&
        !_removedVariantIds.contains(v.id)) {
      return 'الباركود مستخدم بالفعل للصنف «${v.name}»';
    }
    return null;
  }

  @override
  void dispose() {
    nameCtrl.dispose();
    priceCtrl.dispose();
    costPriceCtrl.dispose();
    quantityCtrl.dispose();
    minStockCtrl.dispose();
    barcodeCtrl.dispose();
    categoryCtrl.dispose();
    unitCtrl.dispose();
    cartonQtyCtrl.dispose();
    cartonPriceCtrl.dispose();
    super.dispose();
  }

  InputDecoration _fieldDecoration({
    required String label,
    String? helperText,
    IconData? prefixIcon,
  }) {
    return InputDecoration(
      labelText: label,
      helperText: helperText,
      prefixIcon: prefixIcon != null ? Icon(prefixIcon, size: 20) : null,
      filled: true,
      fillColor: context.bgSurface.withValues(alpha: 0.32),
      border: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: context.borderColor),
      ),
      enabledBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: context.borderColor),
      ),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(12),
        borderSide: BorderSide(color: context.primaryColor, width: 1.6),
      ),
      contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 14),
    );
  }

  Widget _buildSectionCard({
    required IconData icon,
    required String title,
    String? subtitle,
    Widget? trailing,
    required Widget child,
  }) {
    return Container(
      padding: const EdgeInsets.all(18),
      decoration: BoxDecoration(
        color: context.bgCard,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: context.borderColor),
        boxShadow: context.isDarkMode
            ? null
            : [
                BoxShadow(
                  color: Colors.black.withValues(alpha: 0.03),
                  blurRadius: 10,
                  offset: const Offset(0, 4),
                ),
              ],
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Container(
                padding: const EdgeInsets.all(8),
                decoration: BoxDecoration(
                  color: context.primaryContainer,
                  borderRadius: BorderRadius.circular(10),
                ),
                child: Icon(icon, size: 20, color: context.primaryColor),
              ),
              const Gap(12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      title,
                      style: TextStyle(
                        fontSize: 15,
                        fontWeight: FontWeight.bold,
                        color: context.textPrimary,
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle,
                        style: TextStyle(
                          fontSize: 12,
                          color: context.textSecondary,
                        ),
                      ),
                  ],
                ),
              ),
              ?trailing,
            ],
          ),
          const Gap(16),
          child,
        ],
      ),
    );
  }

  Widget _responsiveTwoCol(bool isMobile, Widget first, Widget second) {
    if (isMobile) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [first, const Gap(14), second],
      );
    }
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(child: first),
        const Gap(14),
        Expanded(child: second),
      ],
    );
  }

  Widget _buildProfitMarginPreview() {
    return AnimatedBuilder(
      animation: Listenable.merge([priceCtrl, costPriceCtrl]),
      builder: (context, _) {
        final sell = double.tryParse(priceCtrl.text.trim());
        final cost = double.tryParse(costPriceCtrl.text.trim());
        if (sell == null || cost == null || (sell == 0 && cost == 0)) {
          return const SizedBox.shrink();
        }
        final profit = sell - cost;
        final marginPct = sell > 0 ? (profit / sell) * 100 : 0.0;
        final isNegative = profit < 0;
        final tint = isNegative ? MadarColors.error : MadarColors.success;

        return Padding(
          padding: const EdgeInsets.only(top: 12),
          child: Container(
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
            decoration: BoxDecoration(
              color: tint.withValues(alpha: 0.12),
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: tint.withValues(alpha: 0.4)),
            ),
            child: Wrap(
              spacing: 12,
              runSpacing: 4,
              crossAxisAlignment: WrapCrossAlignment.center,
              alignment: WrapAlignment.spaceBetween,
              children: [
                Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      isNegative
                          ? Icons.trending_down_rounded
                          : Icons.trending_up_rounded,
                      size: 18,
                      color: tint,
                    ),
                    const Gap(8),
                    Text(
                      isNegative ? 'تنبيه: بيع بخسارة' : 'هامش الربح المتوقع',
                      style: TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.bold,
                        color: tint,
                      ),
                    ),
                  ],
                ),
                Text(
                  '${profit >= 0 ? '+' : ''}${profit.toStringAsFixed(2)} ج.م (${marginPct.toStringAsFixed(1)}%)',
                  style: TextStyle(
                    fontSize: 13,
                    fontWeight: FontWeight.bold,
                    color: tint,
                  ),
                ),
              ],
            ),
          ),
        );
      },
    );
  }

  // ── الأصناف (ألوان/فئات) ──────────────────────────────────────────

  Widget _buildVariantsSection() {
    return _buildSectionCard(
      icon: Icons.palette_outlined,
      title: 'الأصناف (ألوان / مقاسات)',
      subtitle:
          'كل صنف له كمية وباركود مستقل، وسعر اختياري (الفارغ = سعر المنتج).',
      trailing: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          if (_hasVariants)
            Chip(
              label: Text('المجموع: $_variantsTotal'),
              visualDensity: VisualDensity.compact,
            ),
          const Gap(4),
          IconButton.filledTonal(
            icon: const Icon(Icons.add),
            tooltip: 'إضافة صنف',
            onPressed: () => _showVariantDialog(),
          ),
        ],
      ),
      child: _loadingVariants
          ? const Center(
              child: Padding(
                padding: EdgeInsets.all(8),
                child: CircularProgressIndicator(),
              ),
            )
          : !_hasVariants
              ? Text(
                  'لا توجد أصناف — المنتج يُباع كوحدة واحدة.',
                  style: TextStyle(fontSize: 13, color: context.textSecondary),
                )
              : Column(
                  children: [
                    for (final v in _activeVariants)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: Icon(
                          Icons.label_outline,
                          color: context.primaryColor,
                        ),
                        title: Text(
                          v.name,
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: context.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          'كمية: ${v.quantity}'
                          ' • سعر: ${v.price?.toStringAsFixed(2) ?? 'مثل المنتج'}'
                          '${(v.barcode?.trim().isNotEmpty ?? false) ? ' • ${v.barcode}' : ''}',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.textSecondary,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, size: 20),
                              tooltip: 'تعديل',
                              onPressed: () => _showVariantDialog(existing: v),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 20,
                                color: Colors.red,
                              ),
                              tooltip: 'حذف',
                              onPressed: () => _confirmRemoveVariant(v),
                            ),
                          ],
                        ),
                      ),
                    for (var i = 0; i < _drafts.length; i++)
                      ListTile(
                        dense: true,
                        contentPadding: EdgeInsets.zero,
                        leading: const Icon(
                          Icons.fiber_new_outlined,
                          color: MadarColors.success,
                        ),
                        title: Text(
                          '${_drafts[i].name} (جديد)',
                          style: TextStyle(
                            fontWeight: FontWeight.bold,
                            color: context.textPrimary,
                          ),
                        ),
                        subtitle: Text(
                          'كمية: ${_drafts[i].quantity}'
                          ' • سعر: ${_drafts[i].price?.toStringAsFixed(2) ?? 'مثل المنتج'}'
                          '${(_drafts[i].barcode?.trim().isNotEmpty ?? false) ? ' • ${_drafts[i].barcode}' : ''}',
                          style: TextStyle(
                            fontSize: 12,
                            color: context.textSecondary,
                          ),
                        ),
                        trailing: Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            IconButton(
                              icon: const Icon(Icons.edit, size: 20),
                              tooltip: 'تعديل',
                              onPressed: () =>
                                  _showVariantDialog(draftIndex: i),
                            ),
                            IconButton(
                              icon: const Icon(
                                Icons.delete_outline,
                                size: 20,
                                color: Colors.red,
                              ),
                              tooltip: 'حذف',
                              onPressed: () =>
                                  setState(() => _drafts.removeAt(i)),
                            ),
                          ],
                        ),
                      ),
                  ],
                ),
    );
  }

  Future<void> _confirmRemoveVariant(ProductVariant v) async {
    final confirm = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('حذف الصنف'),
        content: Text(
          'حذف الصنف «${v.name}»؟ (حذف آمن: لو عليه حركات بيع سابقة يتحول لمحذوف بدل الحذف النهائي)',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('إلغاء'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('حذف', style: TextStyle(color: Colors.red)),
          ),
        ],
      ),
    );
    if (confirm == true && mounted) {
      setState(() {
        _removedVariantIds.add(v.id);
        _dirtyVariantIds.remove(v.id);
      });
    }
  }

  /// حوار إضافة/تعديل صنف. [existing] للتعديل على صنف محفوظ،
  /// [draftIndex] للتعديل على مسودة جديدة، وبدونهما = مسودة جديدة.
  Future<void> _showVariantDialog({
    ProductVariant? existing,
    int? draftIndex,
  }) async {
    final nameCtrl = TextEditingController(
      text: existing?.name ??
          (draftIndex != null ? _drafts[draftIndex].name : ''),
    );
    final qtyCtrl = TextEditingController(
      text: (existing?.quantity ??
              (draftIndex != null ? _drafts[draftIndex].quantity : 0))
          .toString(),
    );
    final priceCtrl = TextEditingController(
      text: existing?.price?.toString() ??
          (draftIndex != null ? _drafts[draftIndex].price?.toString() : '') ??
          '',
    );
    final barcodeCtrl = TextEditingController(
      text: existing?.barcode ??
          (draftIndex != null ? _drafts[draftIndex].barcode : '') ??
          '',
    );
    final formKey = GlobalKey<FormState>();

    final saved = await showDialog<bool>(
      context: context,
      builder: (context) => Directionality(
        textDirection: TextDirection.rtl,
        child: AlertDialog(
          title: Text(existing != null ? 'تعديل الصنف' : 'إضافة صنف جديد'),
          content: Form(
            key: formKey,
            child: SingleChildScrollView(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                children: [
                  TextFormField(
                    controller: nameCtrl,
                    autofocus: true,
                    decoration: const InputDecoration(
                      labelText: 'اسم الصنف (اللون/الفئة) *',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.label),
                    ),
                    validator: (v) => (v == null || v.trim().isEmpty)
                        ? 'أدخل اسم الصنف'
                        : null,
                  ),
                  const Gap(12),
                  TextFormField(
                    controller: qtyCtrl,
                    keyboardType: TextInputType.number,
                    decoration: const InputDecoration(
                      labelText: 'الكمية *',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.inventory_2),
                    ),
                    validator: (v) {
                      final q = int.tryParse(v ?? '');
                      if (q == null || q < 0) {
                        return 'أدخل كمية صحيحة (0 أو أكثر)';
                      }
                      if (q > 999999) {
                        return 'الكمية كبيرة جداً — تأكد من عدم مسح الباركود في حقل الكمية';
                      }
                      return null;
                    },
                  ),
                  const Gap(12),
                  TextFormField(
                    controller: priceCtrl,
                    keyboardType: const TextInputType.numberWithOptions(
                      decimal: true,
                    ),
                    decoration: const InputDecoration(
                      labelText: 'السعر (فارغ = سعر المنتج)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.attach_money),
                    ),
                    validator: (v) {
                      if (v != null && v.trim().isNotEmpty) {
                        final p = double.tryParse(v);
                        if (p == null || p < 0) return 'أدخل سعرًا صحيحًا';
                      }
                      return null;
                    },
                  ),
                  const Gap(12),
                  TextFormField(
                    controller: barcodeCtrl,
                    decoration: const InputDecoration(
                      labelText: 'الباركود (فارغ = يتولد تلقائيًا)',
                      border: OutlineInputBorder(),
                      prefixIcon: Icon(Icons.qr_code),
                    ),
                  ),
                ],
              ),
            ),
          ),
          actions: [
            TextButton(
              onPressed: () => Navigator.pop(context, false),
              child: const Text('إلغاء'),
            ),
            FilledButton(
              onPressed: () async {
                if (!(formKey.currentState?.validate() ?? false)) return;
                final bc = barcodeCtrl.text.trim();
                if (bc.isNotEmpty) {
                  final conflict = await _variantBarcodeConflict(
                    bc,
                    excludeVariantId: existing?.id,
                  );
                  if (conflict != null) {
                    if (context.mounted) {
                      ScaffoldMessenger.of(context).showSnackBar(
                        SnackBar(
                          content: Text(conflict),
                          backgroundColor: Colors.orange,
                        ),
                      );
                    }
                    return;
                  }
                }
                if (context.mounted) Navigator.pop(context, true);
              },
              child: const Text('حفظ'),
            ),
          ],
        ),
      ),
    );

    final name = nameCtrl.text.trim();
    final qty = int.tryParse(qtyCtrl.text) ?? 0;
    final price = priceCtrl.text.trim().isEmpty
        ? null
        : double.tryParse(priceCtrl.text.trim());
    final barcode =
        barcodeCtrl.text.trim().isEmpty ? null : barcodeCtrl.text.trim();
    nameCtrl.dispose();
    qtyCtrl.dispose();
    priceCtrl.dispose();
    barcodeCtrl.dispose();

    if (saved != true || !mounted) return;
    setState(() {
      if (existing != null) {
        final i = _variants.indexWhere((v) => v.id == existing.id);
        if (i >= 0) {
          _variants[i] = existing.copyWith(
            name: name,
            quantity: qty,
            price: Value(price),
            barcode: Value(barcode),
          );
          _dirtyVariantIds.add(existing.id);
        }
      } else if (draftIndex != null) {
        _drafts[draftIndex] = _VariantDraft(
          name: name,
          quantity: qty,
          price: price,
          barcode: barcode,
        );
      } else {
        _drafts.add(
          _VariantDraft(
            name: name,
            quantity: qty,
            price: price,
            barcode: barcode,
          ),
        );
      }
    });
  }

  Future<void> _saveProduct() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _saving = true);
    try {
      final newPrice = double.tryParse(priceCtrl.text) ?? 0;
      final newQuantity = int.tryParse(quantityCtrl.text) ?? 0;
      final newMinStock = int.tryParse(minStockCtrl.text) ?? 0;
      final newCostPrice = double.tryParse(costPriceCtrl.text);
      final newBarcode =
          barcodeCtrl.text.trim().isEmpty ? null : barcodeCtrl.text.trim();
      final newCategory =
          categoryCtrl.text.trim().isEmpty ? null : categoryCtrl.text.trim();
      final newUnit = unitCtrl.text.trim().isEmpty ? null : unitCtrl.text.trim();
      final newCartonQty = int.tryParse(cartonQtyCtrl.text);
      final newCartonPrice = double.tryParse(cartonPriceCtrl.text);

      // Check barcode uniqueness
      if (newBarcode != null) {
        final existing =
            await widget.db.productDao.getProductByBarcode(newBarcode);
        if (existing != null &&
            (widget.product == null || existing.id != widget.product!.id)) {
          if (mounted) {
            setState(() => _saving = false);
            ScaffoldMessenger.of(context).showSnackBar(
              const SnackBar(
                content: Text('الباركود مستخدم بالفعل لمنتج آخر'),
                backgroundColor: Colors.orange,
              ),
            );
          }
          return;
        }
      }

      // Warning for cost price
      if (newCostPrice != null && newCostPrice > newPrice) {
        if (!mounted) return;
        final confirm = await showDialog<bool>(
          context: context,
          builder: (context) => AlertDialog(
            title: const Text('تحذير'),
            content:
                const Text('سعر التكلفة أكبر من سعر البيع. هل تريد الاستمرار؟'),
            actions: [
              TextButton(
                onPressed: () => Navigator.pop(context, false),
                child: const Text('إلغاء'),
              ),
              TextButton(
                onPressed: () => Navigator.pop(context, true),
                child: const Text('استمرار'),
              ),
            ],
          ),
        );
        if (confirm != true) {
          if (mounted) setState(() => _saving = false);
          return;
        }
      }

      // تحقق من باركودات الأصناف (تعارض مع منتج/صنف آخر + تكرار داخلي)
      final seenBarcodes = <String>{};
      for (final d in _drafts) {
        final bc = d.barcode?.trim() ?? '';
        if (bc.isEmpty) continue;
        if (!seenBarcodes.add(bc)) {
          if (mounted) {
            setState(() => _saving = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('الباركود $bc مكرر بين الأصناف'),
                backgroundColor: Colors.orange,
              ),
            );
          }
          return;
        }
        final conflict = await _variantBarcodeConflict(bc);
        if (conflict != null) {
          if (mounted) {
            setState(() => _saving = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(conflict),
                backgroundColor: Colors.orange,
              ),
            );
          }
          return;
        }
      }
      for (final v in _activeVariants) {
        final bc = v.barcode?.trim() ?? '';
        if (bc.isEmpty) continue;
        if (!seenBarcodes.add(bc)) {
          if (mounted) {
            setState(() => _saving = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text('الباركود $bc مكرر بين الأصناف'),
                backgroundColor: Colors.orange,
              ),
            );
          }
          return;
        }
        final conflict = await _variantBarcodeConflict(
          bc,
          excludeVariantId: v.id,
        );
        if (conflict != null) {
          if (mounted) {
            setState(() => _saving = false);
            ScaffoldMessenger.of(context).showSnackBar(
              SnackBar(
                content: Text(conflict),
                backgroundColor: Colors.orange,
              ),
            );
          }
          return;
        }
      }

      // كمية الأب = مجموع الأصناف لو فيه أصناف، وإلا الكمية المدخلة.
      final effectiveQuantity =
          (AppFeatures.hasProductVariants && _hasVariants)
              ? _variantsTotal
              : newQuantity;

      Product? savedProduct;
      if (widget.product == null) {
        int? createdId;
        await widget.db.transaction(() async {
          final newId = await widget.db.productDao.insertProduct(
            ProductsCompanion.insert(
              name: nameCtrl.text,
              price: newPrice,
              quantity: effectiveQuantity,
              minStockLevel: Value(newMinStock),
              costPrice: Value(newCostPrice),
              barcode: Value(newBarcode),
              category: Value(newCategory),
              unit: Value(newUnit),
              cartonQuantity: Value(newCartonQty),
              cartonPrice: Value(newCartonPrice),
              status: Value(selectedStatus),
              barneka: Value(isBarneka),
              productType: Value(selectedProductType),
            ),
          );
          createdId = newId;
          for (final d in _drafts) {
            await widget.db.productVariantDao.insertVariant(
              ProductVariantsCompanion.insert(
                productId: newId,
                name: d.name,
                quantity: Value(d.quantity),
                price: Value(d.price),
                barcode: Value(d.barcode),
              ),
            );
          }
        });
        if (createdId != null) {
          savedProduct = await widget.db.productDao.getProductById(createdId!);
        }
      } else {
        final oldProduct = widget.product!;
        final updatedProduct = widget.product!.copyWith(
          name: nameCtrl.text,
          price: newPrice,
          quantity: effectiveQuantity,
          minStockLevel: newMinStock,
          costPrice: Value(newCostPrice),
          barcode: Value(newBarcode),
          category: Value(newCategory),
          unit: Value(newUnit),
          cartonQuantity: Value(newCartonQty),
          cartonPrice: Value(newCartonPrice),
          status: Value(selectedStatus),
          barneka: isBarneka,
          productType: Value(selectedProductType),
        );

        savedProduct = updatedProduct;
        await widget.db.transaction(() async {
          await widget.db.productDao.updateProduct(updatedProduct);
          for (final v in _variants) {
            if (_removedVariantIds.contains(v.id)) {
              await widget.db.productVariantDao.deleteVariant(v);
            } else if (_dirtyVariantIds.contains(v.id)) {
              await widget.db.productVariantDao.updateVariant(v);
            }
          }
          for (final d in _drafts) {
            await widget.db.productVariantDao.insertVariant(
              ProductVariantsCompanion.insert(
                productId: oldProduct.id,
                name: d.name,
                quantity: Value(d.quantity),
                price: Value(d.price),
                barcode: Value(d.barcode),
              ),
            );
          }
        });

        try {
          await AuditService.log(
            db: widget.db,
            action: 'UPDATE',
            tableName: 'products',
            recordId: updatedProduct.id,
            details: 'تعديل منتج: ${updatedProduct.name}',
            oldValue: oldProduct.toJson(),
            newValue: updatedProduct.toJson(),
          );
        } catch (auditErr) {
          debugPrint('Audit log skipped (non-fatal): $auditErr');
        }
      }

      if (mounted) {
        Navigator.of(context).pop(savedProduct);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              widget.product == null
                  ? context.l10n.save_product
                  : context.l10n.product_updated_successfully,
            ),
            backgroundColor: Colors.green,
          ),
        );
      }
    } catch (e) {
      if (mounted) {
        setState(() => _saving = false);
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text('${context.l10n.error}: $e'),
            backgroundColor: Colors.red,
          ),
        );
      }
    }
  }

  List<DropdownMenuItem<String?>> _productTypeItems() {
    const items = <DropdownMenuItem<String?>>[
      DropdownMenuItem<String?>(
        value: null,
        child: Text('عادي / للبيع المباشر'),
      ),
      DropdownMenuItem<String?>(
        value: 'raw_material',
        child: Text('مادة خام'),
      ),
      DropdownMenuItem<String?>(
        value: 'semi_finished',
        child: Text('نصف مصنع'),
      ),
      DropdownMenuItem<String?>(
        value: 'finished_product',
        child: Text('منتج تام (مُصنع)'),
      ),
      DropdownMenuItem<String?>(
        value: 'custody_only',
        child: Text('عهدة عميل (تصنيع للغير)'),
      ),
    ];
    if (selectedProductType != null &&
        !items.any((it) => it.value == selectedProductType)) {
      return [
        ...items,
        DropdownMenuItem<String?>(
          value: selectedProductType,
          child: Text(selectedProductType!),
        ),
      ];
    }
    return items;
  }

  List<DropdownMenuItem<String>> _statusItems(BuildContext context) {
    final items = <DropdownMenuItem<String>>[
      DropdownMenuItem(value: 'Active', child: Text(context.l10n.active)),
      DropdownMenuItem(value: 'Inactive', child: Text(context.l10n.inactive)),
      const DropdownMenuItem(value: 'Custody', child: Text('عهدة عميل')),
    ];
    if (!items.any((it) => it.value == selectedStatus)) {
      items.add(
        DropdownMenuItem(value: selectedStatus, child: Text(selectedStatus)),
      );
    }
    return items;
  }

  @override
  Widget build(BuildContext context) {
    final colorScheme = Theme.of(context).colorScheme;
    final screenWidth = MediaQuery.sizeOf(context).width;
    final isMobile = screenWidth < 600;

    final nameField = TextFormField(
      controller: nameCtrl,
      decoration: _fieldDecoration(
        label: context.l10n.product_name,
        prefixIcon: Icons.inventory_2_outlined,
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return context.l10n.enter_valid_product_name;
        }
        return null;
      },
    );

    final barcodeField = TextFormField(
      controller: barcodeCtrl,
      decoration: _fieldDecoration(
        label: 'الباركود',
        prefixIcon: Icons.qr_code_2_rounded,
      ),
    );

    final categoryField = TextFormField(
      controller: categoryCtrl,
      decoration: _fieldDecoration(
        label: 'الفئة',
        prefixIcon: Icons.category_outlined,
      ),
    );

    final productTypeField = DropdownButtonFormField<String?>(
      initialValue: selectedProductType,
      isExpanded: true,
      decoration: _fieldDecoration(
        label: 'نوع المنتج',
        prefixIcon: Icons.factory_outlined,
        helperText: 'يحدد هل المنتج مادة خام أم منتج تام للتصنيع',
      ),
      items: _productTypeItems(),
      onChanged: (value) => setState(() => selectedProductType = value),
    );

    final statusField = DropdownButtonFormField<String>(
      initialValue: selectedStatus,
      isExpanded: true,
      decoration: _fieldDecoration(
        label: context.l10n.status,
        prefixIcon: Icons.toggle_on_outlined,
      ),
      items: _statusItems(context),
      onChanged: (value) {
        if (value != null) {
          setState(() => selectedStatus = value);
        }
      },
    );

    final priceField = TextFormField(
      controller: priceCtrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: _fieldDecoration(
        label: context.l10n.price,
        prefixIcon: Icons.sell_outlined,
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return context.l10n.enter_valid_price;
        }
        if (double.tryParse(value) == null || double.parse(value) < 0) {
          return context.l10n.enter_valid_price;
        }
        return null;
      },
    );

    final costField = TextFormField(
      controller: costPriceCtrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: _fieldDecoration(
        label: 'سعر التكلفة',
        prefixIcon: Icons.price_change_outlined,
      ),
      validator: (value) {
        if (value != null && value.trim().isNotEmpty) {
          if (double.tryParse(value) == null || double.parse(value) < 0) {
            return context.l10n.enter_valid_price;
          }
        }
        return null;
      },
    );

    final quantityField = TextFormField(
      controller: quantityCtrl,
      enabled: !(AppFeatures.hasProductVariants && _hasVariants),
      keyboardType: TextInputType.number,
      decoration: _fieldDecoration(
        label: context.l10n.quantity,
        prefixIcon: Icons.inventory_2_outlined,
        helperText: (AppFeatures.hasProductVariants && _hasVariants)
            ? 'تُحسب تلقائيًا = مجموع الأصناف ($_variantsTotal)'
            : null,
      ),
      validator: (value) {
        if (value == null || value.trim().isEmpty) {
          return context.l10n.enter_valid_quantity;
        }
        final qty = int.tryParse(value);
        if (qty == null || qty < 0) {
          return context.l10n.enter_valid_quantity;
        }
        if (qty > 999999) {
          return 'الكمية كبيرة جداً — تأكد من عدم مسح الباركود في حقل الكمية';
        }
        return null;
      },
    );

    final unitField = TextFormField(
      controller: unitCtrl,
      decoration: _fieldDecoration(
        label: 'الوحدة (مثال: قطعة)',
        prefixIcon: Icons.straighten_rounded,
      ),
    );

    final minStockField = TextFormField(
      controller: minStockCtrl,
      keyboardType: TextInputType.number,
      decoration: _fieldDecoration(
        label: 'الحد الأدنى للمخزون',
        prefixIcon: Icons.warning_amber_rounded,
      ),
    );

    final cartonQtyField = TextFormField(
      controller: cartonQtyCtrl,
      keyboardType: TextInputType.number,
      decoration: _fieldDecoration(
        label: 'الكمية بالكرتونة',
        prefixIcon: Icons.all_inbox_outlined,
      ),
    );

    final cartonPriceField = TextFormField(
      controller: cartonPriceCtrl,
      keyboardType: const TextInputType.numberWithOptions(decimal: true),
      decoration: _fieldDecoration(
        label: 'سعر الكرتونة',
        prefixIcon: Icons.payments_outlined,
      ),
    );

    return Scaffold(
      backgroundColor: context.bgCanvas,
      appBar: AppBar(
        backgroundColor: context.bgCard,
        foregroundColor: context.textPrimary,
        elevation: 0,
        scrolledUnderElevation: 0,
        surfaceTintColor: Colors.transparent,
        title: Text(
          widget.product == null
              ? context.l10n.add_product
              : context.l10n.edit_product,
          style: TextStyle(
            fontWeight: FontWeight.bold,
            color: context.textPrimary,
          ),
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(1),
          child: Divider(height: 1, color: context.borderSubtle),
        ),
      ),
      body: Form(
        key: _formKey,
        child: SingleChildScrollView(
          padding: EdgeInsets.symmetric(
            horizontal: isMobile ? 14 : 24,
            vertical: isMobile ? 16 : 24,
          ),
          child: Center(
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 880),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _buildSectionCard(
                    icon: Icons.badge_outlined,
                    title: 'المعلومات الأساسية',
                    subtitle: 'الاسم والباركود والتصنيف وحالة الصنف',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        nameField,
                        const Gap(14),
                        _responsiveTwoCol(isMobile, barcodeField, categoryField),
                        const Gap(14),
                        _responsiveTwoCol(
                          isMobile,
                          productTypeField,
                          statusField,
                        ),
                      ],
                    ),
                  ),
                  const Gap(16),
                  _buildSectionCard(
                    icon: Icons.attach_money_rounded,
                    title: 'التسعير والمخزون',
                    subtitle: 'سعر البيع والتكلفة والرصيد الافتتاحي',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _responsiveTwoCol(isMobile, priceField, costField),
                        _buildProfitMarginPreview(),
                        const Gap(14),
                        if (isMobile) ...[
                          quantityField,
                          const Gap(14),
                          _responsiveTwoCol(false, unitField, minStockField),
                        ] else
                          Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: quantityField),
                              const Gap(14),
                              Expanded(child: unitField),
                              const Gap(14),
                              Expanded(child: minStockField),
                            ],
                          ),
                      ],
                    ),
                  ),
                  if (AppFeatures.hasProductVariants) ...[
                    const Gap(16),
                    _buildVariantsSection(),
                  ],
                  const Gap(16),
                  _buildSectionCard(
                    icon: Icons.inventory_outlined,
                    title: 'التعبئة والخصائص الإضافية',
                    subtitle: 'إعدادات الكرتونة والعبوات القابلة للاسترجاع',
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        _responsiveTwoCol(
                          isMobile,
                          cartonQtyField,
                          cartonPriceField,
                        ),
                        const Gap(14),
                        Material(
                          color: context.bgSurface.withValues(alpha: 0.35),
                          shape: RoundedRectangleBorder(
                            borderRadius: BorderRadius.circular(12),
                            side: BorderSide(color: context.borderSubtle),
                          ),
                          clipBehavior: Clip.antiAlias,
                          child: SwitchListTile(
                            contentPadding: const EdgeInsets.symmetric(
                              horizontal: 12,
                              vertical: 2,
                            ),
                            secondary: Icon(
                              Icons.eco_outlined,
                              color: context.primaryColor,
                            ),
                            title: Text(
                              'منتج برنيكه (عبوة قابلة للاسترجاع)',
                              style: TextStyle(
                                fontWeight: FontWeight.w600,
                                color: context.textPrimary,
                              ),
                            ),
                            subtitle: Text(
                              'يُتتبَّع للعملاء: كم أخذ وكم رجع من العبوات',
                              style: TextStyle(
                                fontSize: 12,
                                color: context.textSecondary,
                              ),
                            ),
                            value: isBarneka,
                            onChanged: (value) =>
                                setState(() => isBarneka = value),
                          ),
                        ),
                      ],
                    ),
                  ),
                  const Gap(24),
                  FilledButton.icon(
                    onPressed: _saving ? null : _saveProduct,
                    style: FilledButton.styleFrom(
                      minimumSize: const Size.fromHeight(52),
                      backgroundColor: colorScheme.primary,
                      foregroundColor: colorScheme.onPrimary,
                      shape: RoundedRectangleBorder(
                        borderRadius: BorderRadius.circular(14),
                      ),
                    ),
                    icon: _saving
                        ? SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2,
                              color: colorScheme.onPrimary,
                            ),
                          )
                        : Icon(
                            widget.product == null
                                ? Icons.add_task_rounded
                                : Icons.save_outlined,
                          ),
                    label: Text(
                      widget.product == null
                          ? context.l10n.save_product
                          : context.l10n.update_product,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.bold,
                      ),
                    ),
                  ),
                  const Gap(16),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}

/// مسودة صنف جديد (قبل حفظ المنتج — لسه مالوش id).
class _VariantDraft {
  String name;
  int quantity;
  double? price;
  String? barcode;

  _VariantDraft({
    required this.name,
    required this.quantity,
    this.price,
    this.barcode,
  });
}
