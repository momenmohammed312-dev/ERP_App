import 'dart:async';

import 'package:flutter/material.dart';
import 'package:gap/gap.dart';
import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/theme/madar_colors.dart';

/// Searchable customer picker for manufacturing and receipt dialogs.
///
/// Replaces plain [DropdownButtonFormField] customer lists so users can type
/// a customer's name, phone number, or ID instead of scrolling a long menu.
/// Participates in [Form] validation via [FormField] and constrains the dropdown
/// results list height so it cannot overflow mobile or desktop layouts.
class SearchableCustomerPicker extends StatefulWidget {
  final AppDatabase db;
  final String label;
  final String? hintText;
  final String? initialCustomerId;
  final ValueChanged<Customer?> onSelected;
  final String? Function(Customer?)? validator;
  final bool enabled;

  /// Optional pre-loaded list of customers. When omitted, loads via
  /// [CustomerDao.getCustomersForManufacturing].
  final List<Customer>? customers;

  /// Optional inline action to add a new customer without leaving the dialog.
  final VoidCallback? onAddNewCustomer;

  const SearchableCustomerPicker({
    super.key,
    required this.db,
    required this.onSelected,
    this.label = 'العميل *',
    this.hintText = 'ابحث باسم العميل أو رقم الهاتف...',
    this.initialCustomerId,
    this.validator,
    this.enabled = true,
    this.customers,
    this.onAddNewCustomer,
  });

  @override
  State<SearchableCustomerPicker> createState() =>
      _SearchableCustomerPickerState();
}

class _SearchableCustomerPickerState extends State<SearchableCustomerPicker> {
  final _fieldKey = GlobalKey<FormFieldState<Customer?>>();
  final _searchCtrl = TextEditingController();
  Timer? _debounce;
  List<Customer> _allCustomers = [];
  List<Customer> _results = [];
  Customer? _selected;
  bool _loading = true;
  bool _searchOpen = false;

  @override
  void initState() {
    super.initState();
    _initCustomers();
  }

  @override
  void didUpdateWidget(SearchableCustomerPicker oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.customers != null && widget.customers != oldWidget.customers) {
      _allCustomers = List.of(widget.customers!);
      _applyInitial();
      return;
    }
    if (oldWidget.initialCustomerId != widget.initialCustomerId) {
      _applyInitial();
    }
  }

  Future<void> _initCustomers() async {
    try {
      final list = widget.customers ??
          await widget.db.customerDao.getCustomersForManufacturing();
      if (!mounted) return;
      setState(() {
        _allCustomers = List.of(list);
        _loading = false;
      });
      await _applyInitial();
    } catch (_) {
      if (mounted) setState(() => _loading = false);
    }
  }

  Future<void> _applyInitial() async {
    final id = widget.initialCustomerId;
    if (id == null || id.isEmpty) {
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
    var match = _allCustomers.where((c) => c.id == id);
    if (match.isEmpty && widget.customers == null) {
      try {
        final refreshed =
            await widget.db.customerDao.getCustomersForManufacturing();
        if (!mounted) return;
        _allCustomers = List.of(refreshed);
        match = _allCustomers.where((c) => c.id == id);
      } catch (_) {
        // ignore reload failure; keep fallback lookup
      }
    }
    if (match.isNotEmpty && mounted) {
      final found = match.first;
      setState(() {
        _selected = found;
        _searchOpen = false;
        _results = [];
      });
      _searchCtrl.clear();
      _syncField(found);
    }
  }

  void _syncField(Customer? value) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) {
        _fieldKey.currentState?.didChange(value);
      }
    });
  }

  List<Customer> _filter(String query) {
    final q = query.trim().toLowerCase();
    final filtered = q.isEmpty
        ? List.of(_allCustomers)
        : _allCustomers.where((c) {
            final hay = '${c.name} ${c.phone ?? ''} ${c.id}'.toLowerCase();
            return hay.contains(q);
          }).toList();
    if (filtered.length > 50) {
      return filtered.sublist(0, 50);
    }
    return filtered;
  }

  void _onSearchChanged(String query) {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 180), () {
      if (!mounted || !widget.enabled) return;
      setState(() {
        _results = _filter(query);
        _searchOpen = true;
      });
    });
  }

  void _select(FormFieldState<Customer?> field, Customer c) {
    setState(() {
      _selected = c;
      _searchOpen = false;
      _results = [];
    });
    _searchCtrl.clear();
    field.didChange(c);
    widget.onSelected(c);
  }

  void _clear(FormFieldState<Customer?> field) {
    setState(() {
      _selected = null;
      _results = _filter('');
      _searchOpen = false;
    });
    _searchCtrl.clear();
    field.didChange(null);
    widget.onSelected(null);
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _searchCtrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return FormField<Customer?>(
      key: _fieldKey,
      initialValue: _selected,
      validator: widget.validator,
      builder: (field) {
        return Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            if (_loading)
              const Padding(
                padding: EdgeInsets.symmetric(vertical: 8),
                child: Center(child: CircularProgressIndicator(strokeWidth: 2)),
              )
            else if (_selected != null)
              InputDecorator(
                decoration: InputDecoration(
                  labelText: widget.label,
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.person_outline),
                  errorText: field.errorText,
                  filled: true,
                  fillColor: context.bgSurface.withValues(alpha: 0.45),
                  suffixIcon: widget.enabled
                      ? IconButton(
                          icon: const Icon(Icons.clear),
                          tooltip: 'تغيير العميل',
                          onPressed: () => _clear(field),
                        )
                      : null,
                ),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Text(
                      _selected!.name,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontWeight: FontWeight.bold,
                        color: context.textPrimary,
                      ),
                    ),
                    if (_selected!.phone != null &&
                        _selected!.phone!.trim().isNotEmpty)
                      Text(
                        _selected!.phone!,
                        overflow: TextOverflow.ellipsis,
                        style: theme.textTheme.bodySmall?.copyWith(
                          color: context.textSecondary,
                        ),
                      ),
                  ],
                ),
              )
            else
              TextField(
                controller: _searchCtrl,
                enabled: widget.enabled,
                decoration: InputDecoration(
                  labelText: widget.label,
                  hintText: widget.hintText,
                  border: const OutlineInputBorder(),
                  prefixIcon: const Icon(Icons.search),
                  errorText: field.errorText,
                  suffixIcon: widget.onAddNewCustomer != null && widget.enabled
                      ? IconButton(
                          icon: Icon(
                            Icons.person_add_alt_1,
                            color: context.primaryColor,
                          ),
                          tooltip: 'إضافة عميل جديد',
                          onPressed: widget.onAddNewCustomer,
                        )
                      : null,
                ),
                onChanged: _onSearchChanged,
                onTap: () {
                  if (!widget.enabled) return;
                  setState(() {
                    _results = _filter(_searchCtrl.text);
                    _searchOpen = true;
                  });
                },
              ),
            if (_selected == null &&
                !_loading &&
                _searchOpen &&
                widget.enabled) ...[
              const Gap(4),
              ConstrainedBox(
                constraints: const BoxConstraints(maxHeight: 220),
                child: Material(
                  color: context.bgCard,
                  shape: RoundedRectangleBorder(
                    borderRadius: BorderRadius.circular(10),
                    side: BorderSide(color: context.borderColor),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: _results.isEmpty
                      ? Padding(
                          padding: const EdgeInsets.all(12),
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Text(
                                'لا يوجد عميل مطابق للبحث',
                                textAlign: TextAlign.center,
                                style: TextStyle(color: context.textSecondary),
                              ),
                              if (widget.onAddNewCustomer != null) ...[
                                const Gap(8),
                                FilledButton.tonalIcon(
                                  onPressed: widget.onAddNewCustomer,
                                  icon: const Icon(Icons.person_add, size: 18),
                                  label: const Text('إضافة عميل جديد'),
                                ),
                              ],
                            ],
                          ),
                        )
                      : ListView.separated(
                          shrinkWrap: true,
                          itemCount: _results.length,
                          separatorBuilder: (_, _) =>
                              Divider(height: 1, color: context.borderSubtle),
                          itemBuilder: (_, i) {
                            final c = _results[i];
                            final phone = c.phone?.trim();
                            return ListTile(
                              dense: true,
                              leading: CircleAvatar(
                                radius: 14,
                                backgroundColor: context.primaryContainer,
                                child: Icon(
                                  Icons.person,
                                  size: 16,
                                  color: context.primaryColor,
                                ),
                              ),
                              title: Text(
                                c.name,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontWeight: FontWeight.w600,
                                  color: context.textPrimary,
                                ),
                              ),
                              subtitle: Text(
                                (phone != null && phone.isNotEmpty)
                                    ? '$phone • ${c.id}'
                                    : c.id,
                                overflow: TextOverflow.ellipsis,
                                style: TextStyle(
                                  fontSize: 12,
                                  color: context.textSecondary,
                                ),
                              ),
                              onTap: () => _select(field, c),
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
