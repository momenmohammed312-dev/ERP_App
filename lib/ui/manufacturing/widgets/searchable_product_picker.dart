import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/theme/madar_colors.dart';
import 'package:pos_offline_desktop/ui/product/widgets/product_form.dart';

/// Searchable product picker for manufacturing dialogs.
///
/// Replaces unbounded [DropdownButtonFormField] product lists (long product
/// names overflowed the dialog/page). Searches by name/barcode through
/// [ProductDao.searchProducts], always excludes soft-deleted products, and
/// keeps the results list height-constrained so it cannot overflow.
///
/// Participates in [Form] validation via [FormField].
class SearchableProductPicker extends StatefulWidget {
  final AppDatabase db;
  final String label;
  final int? initialProductId;
  final ValueChanged<Product?> onChanged;
  final String? Function(Product?)? validator;
  final bool enabled;
  final String? helperText;
  final String? productTypeHint;
  final bool showAddButton;

  /// When `true`, customer custody products (`productType == 'custody_only'`)
  /// are included in search results alongside regular items.
  final bool includeCustody;

  const SearchableProductPicker({
    super.key,
    required this.db,
    required this.label,
    required this.onChanged,
    this.initialProductId,
    this.validator,
    this.enabled = true,
    this.helperText,
    this.productTypeHint,
    this.showAddButton = true,
    this.includeCustody = false,
  });

  @override
  State<SearchableProductPicker> createState() =>
      _SearchableProductPickerState();
}

class _SearchableProductPickerState extends State<SearchableProductPicker> {
  final _fieldKey = GlobalKey<FormFieldState<Product?>>();
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  List<Product> _results = [];
  Product? _selected;
  bool _loading = false;
  bool _searchOpen = false;

  @override
  void initState() {
    super.initState();
    _loadInitial();
  }

  @override
  void didUpdateWidget(SearchableProductPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.initialProductId != widget.initialProductId) {
      _loadInitial();
    } else if (oldWidget.includeCustody != widget.includeCustody &&
        _searchOpen &&
        _selected == null) {
      _search(_searchCtrl.text);
    }
  }

  void _syncField(Product? value) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _fieldKey.currentState?.didChange(value);
      }
    });
  }

  Future<void> _loadInitial() async {
    final id = widget.initialProductId;
    if (id == null) {
      if (mounted) {
        setState(() {
          _selected = null;
          _results = [];
          _searchOpen = false;
        });
        _searchCtrl.clear();
        _syncField(null);
      }
      return;
    }
    if (_selected?.id == id) return;
    try {
      final p = await widget.db.productDao.getProductById(id);
      if (mounted) {
        setState(() => _selected = p);
        _syncField(p);
      }
    } catch (_) {
      // keep previous selection on error
    }
  }

  Future<void> _search(String query) async {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 220), () async {
      if (!mounted || !widget.enabled) return;
      setState(() => _loading = true);
      try {
        final found = await widget.db.productDao.searchProducts(
          query,
          includeCustody: widget.includeCustody,
        );
        if (!mounted) return;
        setState(() {
          _results =
              found.where((p) => p.status != 'Deleted').take(60).toList();
          _loading = false;
          _searchOpen = true;
        });
      } catch (_) {
        if (mounted) setState(() => _loading = false);
      }
    });
  }

  void _select(FormFieldState<Product?> field, Product p) {
    setState(() {
      _selected = p;
      _searchOpen = false;
      _searchCtrl.clear();
      _results = [];
    });
    field.didChange(p);
    widget.onChanged(p);
  }

  void _clear(FormFieldState<Product?> field) {
    setState(() {
      _selected = null;
      _results = [];
      _searchOpen = false;
    });
    _searchCtrl.clear();
    field.didChange(null);
    widget.onChanged(null);
  }

  Future<void> _openAddProductScreen(FormFieldState<Product?> field) async {
    final nameCandidate = _searchCtrl.text.trim();
    final result = await Navigator.of(context).push<Product?>(
      MaterialPageRoute(
        builder: (context) => ProductForm(
          db: widget.db,
          initialName: nameCandidate.isNotEmpty ? nameCandidate : null,
          initialProductType: widget.productTypeHint,
        ),
      ),
    );
    if (result != null && mounted) {
      _select(field, result);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  Widget _custodyBadge() {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 2),
      decoration: BoxDecoration(
        color: Colors.teal.withValues(alpha: 0.14),
        borderRadius: BorderRadius.circular(6),
        border: Border.all(color: Colors.teal.withValues(alpha: 0.45)),
      ),
      child: const Text(
        'عهدة عميل',
        style: TextStyle(
          fontSize: 10,
          fontWeight: FontWeight.bold,
          color: Colors.teal,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return FormField<Product?>(
      key: _fieldKey,
      initialValue: _selected,
      validator: widget.validator,
      builder: (field) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_selected != null)
              InputDecorator(
                decoration: InputDecoration(
                  labelText: widget.label,
                  border: const OutlineInputBorder(),
                  helperText: widget.helperText,
                  errorText: field.errorText,
                  filled: true,
                  fillColor: context.bgSurface.withValues(alpha: 0.45),
                  suffixIcon: widget.enabled
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          tooltip: 'تغيير المنتج',
                          onPressed: () => _clear(field),
                        )
                      : null,
                ),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _selected!.name,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(
                          fontWeight: FontWeight.bold,
                          color: context.textPrimary,
                        ),
                      ),
                    ),
                    if (_selected!.productType == 'custody_only') ...[
                      const Gap(6),
                      _custodyBadge(),
                    ],
                  ],
                ),
              )
            else
              TextField(
                controller: _searchCtrl,
                enabled: widget.enabled,
                decoration: InputDecoration(
                  labelText: widget.label,
                  hintText: 'ابحث بالاسم أو الباركود…',
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.search),
                  helperText: widget.helperText,
                  errorText: field.errorText,
                  suffixIcon: Row(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      if (_loading)
                        const Padding(
                          padding: EdgeInsets.all(12),
                          child: SizedBox(
                            width: 16,
                            height: 16,
                            child: CircularProgressIndicator(strokeWidth: 2),
                          ),
                        ),
                      if (widget.showAddButton && widget.enabled)
                        IconButton(
                          icon: Icon(
                            Icons.add_circle_outline,
                            color: context.primaryColor,
                          ),
                          tooltip: 'إضافة في شاشة المنتجات',
                          onPressed: () => _openAddProductScreen(field),
                        ),
                    ],
                  ),
                ),
                onChanged: _search,
                onTap: () {
                  if (!widget.enabled) return;
                  if (_results.isEmpty) {
                    _search(_searchCtrl.text);
                  } else {
                    setState(() => _searchOpen = true);
                  }
                },
              ),
            if (_selected == null && _searchOpen && widget.enabled) ...[
              const Gap(4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 200),
                child: Material(
                  color: context.bgCard,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(color: context.borderColor),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _results.isEmpty && !_loading
                      ? Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'لا توجد نتائج مطابقة',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: context.textSecondary),
                              ),
                              if (widget.showAddButton) ...[
                                const Gap(8),
                                FilledButton.tonalIcon(
                                  onPressed: () =>
                                      _openAddProductScreen(field),
                                  icon: const Icon(Icons.add, size: 18),
                                  label: Text(
                                    _searchCtrl.text.trim().isNotEmpty
                                        ? 'إضافة "${_searchCtrl.text.trim()}" في شاشة المنتجات'
                                        : 'إضافة منتج جديد في شاشة المنتجات',
                                  ),
                                ),
                              ],
                            ],
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount:
                              _results.length + (widget.showAddButton ? 1 : 0),
                          separatorBuilder: (_, _) =>
                              Divider(height: 1, color: context.borderSubtle),
                          itemBuilder: (_, i) {
                            if (i == _results.length) {
                              return ListTile(
                                dense: true,
                                leading: Icon(
                                  Icons.add_circle_outline,
                                  color: context.primaryColor,
                                ),
                                title: Text(
                                  _searchCtrl.text.trim().isNotEmpty
                                      ? 'إضافة "${_searchCtrl.text.trim()}" كمنتج جديد...'
                                      : 'إضافة منتج جديد في شاشة المنتجات...',
                                  style: TextStyle(
                                    color: context.primaryColor,
                                    fontWeight: FontWeight.bold,
                                  ),
                                ),
                                onTap: () => _openAddProductScreen(field),
                              );
                            }
                            final p = _results[i];
                            final isCustody =
                                p.productType == 'custody_only';
                            return ListTile(
                              dense: true,
                              title: Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      p.name,
                                      overflow: TextOverflow.ellipsis,
                                      style: TextStyle(
                                        color: context.textPrimary,
                                        fontWeight: FontWeight.w500,
                                      ),
                                    ),
                                  ),
                                  if (isCustody) ...[
                                    const Gap(6),
                                    _custodyBadge(),
                                  ],
                                ],
                              ),
                              subtitle: Text(
                                isCustody
                                    ? 'صنف عهدة (غير مخزني)${p.unit != null ? ' • ${p.unit}' : ''}'
                                    : '${p.quantity} ${p.unit ?? ''}${p.barcode != null && p.barcode!.isNotEmpty ? ' • ${p.barcode}' : ''}',
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  color: context.textSecondary,
                                  fontSize: 12,
                                ),
                              ),
                              onTap: () => _select(field, p),
                            );
                          },
                        ),
                ),
              ),
            ],
          ],
        );
      },
    );
  }
}
