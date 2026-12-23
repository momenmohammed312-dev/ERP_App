import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:intl/intl.dart';

import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/theme/madar_colors.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_report_service.dart';

/// Reusable dialog to add a custom reward/addition or manual penalty/deduction
/// for a staff member inside the desktop app.
class RewardPenaltyDialog extends StatefulWidget {
  const RewardPenaltyDialog({
    super.key,
    required this.db,
    required this.staffList,
    this.initialStaff,
    this.initialType = 'reward',
    required this.issuedBy,
  });

  final AppDatabase db;
  final List<Staff> staffList;
  final Staff? initialStaff;
  final String initialType;
  final String issuedBy;

  static Future<bool> show(
    BuildContext context, {
    required AppDatabase db,
    required List<Staff> staffList,
    Staff? initialStaff,
    String initialType = 'reward',
    required String issuedBy,
  }) async {
    final result = await showDialog<bool>(
      context: context,
      builder: (_) => RewardPenaltyDialog(
        db: db,
        staffList: staffList,
        initialStaff: initialStaff,
        initialType: initialType,
        issuedBy: issuedBy,
      ),
    );
    return result == true;
  }

  @override
  State<RewardPenaltyDialog> createState() => _RewardPenaltyDialogState();
}

class _RewardPenaltyDialogState extends State<RewardPenaltyDialog> {
  static const _rewardCategories = <MapEntry<String, String>>[
    MapEntry('bonus', 'مكافأة / إضافي'),
    MapEntry('allowance', 'بدل'),
    MapEntry('performance', 'مكافأة أداء'),
    MapEntry('attendance', 'حافز انتظام'),
  ];

  static const _penaltyCategories = <MapEntry<String, String>>[
    MapEntry('penalty', 'خصم / جزاء'),
    MapEntry('damage', 'تلف / كسر'),
    MapEntry('behavior', 'سلوك / مخالفة'),
  ];

  static const _rewardPresets = <String>[
    'مكافأة إنتاج',
    'حافز انتظام',
    'إضافي شغل',
    'بدل مواصلات',
  ];

  static const _penaltyPresets = <String>[
    'إتلاف / كسر',
    'تلف خامات',
    'جزاء مخالفة',
    'خصم إداري',
  ];

  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _amountController = TextEditingController();
  final _notesController = TextEditingController();

  late String _type;
  late String _category;
  String? _selectedStaffId;
  late DateTime _effectiveDate;
  bool _saving = false;
  String? _error;

  @override
  void initState() {
    super.initState();
    _type = widget.initialType == 'penalty' ? 'penalty' : 'reward';
    _category = _type == 'penalty' ? 'penalty' : 'bonus';
    final candidates = _activeStaffList;
    _selectedStaffId = widget.initialStaff?.staffId ??
        (candidates.isNotEmpty ? candidates.first.staffId : null);
    final now = DateTime.now();
    _effectiveDate = DateTime(now.year, now.month, now.day);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _amountController.dispose();
    _notesController.dispose();
    super.dispose();
  }

  List<Staff> get _activeStaffList => widget.staffList
      .where((s) => s.status.toLowerCase() != 'deleted')
      .toList();

  List<MapEntry<String, String>> get _categories =>
      _type == 'penalty' ? _penaltyCategories : _rewardCategories;

  List<String> get _presets =>
      _type == 'penalty' ? _penaltyPresets : _rewardPresets;

  void _switchType(String nextType) {
    if (_type == nextType) return;
    setState(() {
      _type = nextType;
      _category = nextType == 'penalty' ? 'penalty' : 'bonus';
      _error = null;
    });
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _effectiveDate,
      firstDate: DateTime(DateTime.now().year - 2),
      lastDate: DateTime(DateTime.now().year + 2),
    );
    if (picked != null && mounted) {
      setState(() {
        _effectiveDate = DateTime(picked.year, picked.month, picked.day);
      });
    }
  }

  Future<void> _submit() async {
    if (_saving) return;
    if (!_formKey.currentState!.validate()) return;
    final staffId = _selectedStaffId;
    if (staffId == null || staffId.isEmpty) {
      setState(() => _error = 'يرجى اختيار الموظف');
      return;
    }
    final amount = double.tryParse(_amountController.text.trim());
    if (amount == null || amount <= 0) {
      setState(() => _error = 'يرجى إدخال مبلغ صحيح أكبر من صفر');
      return;
    }

    setState(() {
      _saving = true;
      _error = null;
    });
    try {
      final service = AttendanceReportService(widget.db.staffManagementDao);
      final created = await service.createRewardFromApi(
        staffId: staffId,
        title: _titleController.text.trim(),
        amount: amount,
        effectiveDate: _effectiveDate,
        category: _category,
        type: _type,
        notes: _notesController.text.trim().isEmpty
            ? null
            : _notesController.text.trim(),
        issuedBy: widget.issuedBy,
      );
      if (!mounted) return;
      if (created == null) {
        setState(() {
          _saving = false;
          _error = 'تعذر العثور على الموظف المحدد';
        });
        return;
      }
      Navigator.of(context).pop(true);
    } catch (e) {
      if (!mounted) return;
      setState(() {
        _saving = false;
        _error = 'فشل الحفظ: $e';
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final isPenalty = _type == 'penalty';
    final accent = isPenalty ? MadarColors.error : MadarColors.success;
    final staffCandidates = _activeStaffList;

    return AlertDialog(
      backgroundColor: context.bgCard,
      title: Row(
        children: [
          Icon(
            isPenalty ? Icons.remove_circle_outline : Icons.add_circle_outline,
            color: accent,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              isPenalty ? 'إضافة خصم / جزاء' : 'إضافة مكافأة / إضافي',
              style: TextStyle(
                color: context.textPrimary,
                fontWeight: FontWeight.bold,
              ),
            ),
          ),
        ],
      ),
      content: SizedBox(
        width: 480,
        child: Form(
          key: _formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                if (widget.initialStaff != null)
                  Container(
                    padding: const EdgeInsets.all(10),
                    decoration: BoxDecoration(
                      color: context.bgSurface,
                      borderRadius: BorderRadius.circular(10),
                      border: Border.all(color: context.borderColor),
                    ),
                    child: Row(
                      children: [
                        Icon(Icons.person_outline, color: context.primaryColor),
                        const SizedBox(width: 8),
                        Expanded(
                          child: Text(
                            '${widget.initialStaff!.name} (${widget.initialStaff!.staffId})',
                            style: TextStyle(
                              color: context.textPrimary,
                              fontWeight: FontWeight.w600,
                            ),
                          ),
                        ),
                      ],
                    ),
                  )
                else
                  DropdownButtonFormField<String>(
                    key: ValueKey<String?>('dlg_staff_$_selectedStaffId'),
                    initialValue: _selectedStaffId,
                    isExpanded: true,
                    decoration: _decoration('الموظف'),
                    items: [
                      for (final s in staffCandidates)
                        DropdownMenuItem<String>(
                          value: s.staffId,
                          child: Text(
                            '${s.name} (${s.staffId})',
                            overflow: TextOverflow.ellipsis,
                          ),
                        ),
                    ],
                    onChanged: (v) => setState(() => _selectedStaffId = v),
                    validator: (v) =>
                        (v == null || v.isEmpty) ? 'اختر الموظف' : null,
                  ),
                const SizedBox(height: 12),
                Wrap(
                  spacing: 8,
                  runSpacing: 8,
                  children: [
                    ChoiceChip(
                      label: const Text('مكافأة / إضافي'),
                      selected: !isPenalty,
                      selectedColor: MadarColors.success.withValues(alpha: 0.18),
                      onSelected: (_) => _switchType('reward'),
                    ),
                    ChoiceChip(
                      label: const Text('خصم / جزاء'),
                      selected: isPenalty,
                      selectedColor: MadarColors.error.withValues(alpha: 0.18),
                      onSelected: (_) => _switchType('penalty'),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                DropdownButtonFormField<String>(
                  key: ValueKey<String>('dlg_cat_${_type}_$_category'),
                  initialValue: _category,
                  isExpanded: true,
                  decoration: _decoration('التصنيف'),
                  items: [
                    for (final entry in _categories)
                      DropdownMenuItem<String>(
                        value: entry.key,
                        child: Text(entry.value),
                      ),
                  ],
                  onChanged: (v) {
                    if (v != null) setState(() => _category = v);
                  },
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _titleController,
                  decoration: _decoration('البيان / السبب'),
                  validator: (v) =>
                      (v == null || v.trim().isEmpty) ? 'البيان مطلوب' : null,
                ),
                const SizedBox(height: 8),
                Wrap(
                  spacing: 6,
                  runSpacing: 6,
                  children: [
                    for (final preset in _presets)
                      ActionChip(
                        label: Text(preset, style: const TextStyle(fontSize: 12)),
                        onPressed: () {
                          _titleController.text = preset;
                        },
                      ),
                  ],
                ),
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: TextFormField(
                        controller: _amountController,
                        keyboardType: const TextInputType.numberWithOptions(
                          decimal: true,
                        ),
                        inputFormatters: [
                          FilteringTextInputFormatter.allow(
                            RegExp(r'^\d*\.?\d{0,2}'),
                          ),
                        ],
                        decoration: _decoration('المبلغ (ج.م)'),
                        validator: (v) {
                          final val = double.tryParse((v ?? '').trim());
                          if (val == null || val <= 0) {
                            return 'أدخل مبلغاً أكبر من 0';
                          }
                          return null;
                        },
                      ),
                    ),
                    const SizedBox(width: 12),
                    Expanded(
                      child: InkWell(
                        onTap: _pickDate,
                        borderRadius: BorderRadius.circular(10),
                        child: InputDecorator(
                          decoration: _decoration('تاريخ الاستحقاق'),
                          child: Row(
                            mainAxisAlignment: MainAxisAlignment.spaceBetween,
                            children: [
                              Text(
                                DateFormat('yyyy-MM-dd').format(_effectiveDate),
                                style: TextStyle(color: context.textPrimary),
                              ),
                              Icon(
                                Icons.calendar_today_outlined,
                                size: 16,
                                color: context.textSecondary,
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: _notesController,
                  maxLines: 2,
                  decoration: _decoration('ملاحظات (اختياري)'),
                ),
                if (_error != null) ...[
                  const SizedBox(height: 10),
                  Text(
                    _error!,
                    style: const TextStyle(color: MadarColors.error, fontSize: 12),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
      actions: [
        TextButton(
          onPressed: _saving ? null : () => Navigator.of(context).pop(false),
          child: const Text('إلغاء'),
        ),
        ElevatedButton.icon(
          onPressed: _saving ? null : _submit,
          style: ElevatedButton.styleFrom(
            backgroundColor: accent,
            foregroundColor: Colors.white,
          ),
          icon: _saving
              ? const SizedBox(
                  width: 16,
                  height: 16,
                  child: CircularProgressIndicator(
                    strokeWidth: 2,
                    color: Colors.white,
                  ),
                )
              : const Icon(Icons.check, size: 18),
          label: Text(isPenalty ? 'حفظ الخصم' : 'حفظ المكافأة'),
        ),
      ],
    );
  }

  InputDecoration _decoration(String label) => InputDecoration(
    labelText: label,
    isDense: true,
    filled: true,
    fillColor: context.bgSurface,
    labelStyle: TextStyle(color: context.textSecondary),
    border: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: context.borderColor),
    ),
    enabledBorder: OutlineInputBorder(
      borderRadius: BorderRadius.circular(10),
      borderSide: BorderSide(color: context.borderColor),
    ),
  );
}
