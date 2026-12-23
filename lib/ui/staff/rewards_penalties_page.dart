import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:intl/intl.dart';

import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/database/dao/staff_management_dao.dart';
import 'package:pos_offline_desktop/core/provider/app_database_provider.dart';
import 'package:pos_offline_desktop/core/provider/auth_provider.dart';
import 'package:pos_offline_desktop/core/theme/madar_colors.dart';
import 'package:pos_offline_desktop/core/utils/currency_helper.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_report_service.dart';
import 'package:pos_offline_desktop/ui/staff/widgets/reward_penalty_dialog.dart';

/// Per-employee tab to view, add, filter, and soft-cancel custom
/// rewards/additions and manual penalties/deductions.
class RewardsPenaltiesPage extends ConsumerStatefulWidget {
  const RewardsPenaltiesPage({super.key, required this.staff});

  final Staff staff;

  @override
  ConsumerState<RewardsPenaltiesPage> createState() =>
      _RewardsPenaltiesPageState();
}

class _RewardsPenaltiesPageState extends ConsumerState<RewardsPenaltiesPage> {
  late AppDatabase _db;
  late StaffManagementDao _dao;
  List<RewardPenalty> _records = [];
  String _filter = 'all'; // 'all' | 'reward' | 'penalty'
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadData();
  }

  Future<void> _loadData() async {
    if (mounted) setState(() => _isLoading = true);
    _db = ref.read(appDatabaseProvider);
    _dao = _db.staffManagementDao;
    try {
      final rows = await _dao.getRewardsPenaltiesByStaff(widget.staff.staffId);
      if (!mounted) return;
      setState(() {
        _records = rows.where((r) => r.status == 'active').toList();
        _isLoading = false;
      });
    } catch (e) {
      if (!mounted) return;
      setState(() => _isLoading = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('خطأ في تحميل المكافآت والخصومات: $e')),
      );
    }
  }

  bool _isPenalty(RewardPenalty r) =>
      r.type == 'penalty' && r.category != 'allowance';

  List<RewardPenalty> get _filteredRecords {
    if (_filter == 'reward') {
      return _records.where((r) => !_isPenalty(r)).toList();
    }
    if (_filter == 'penalty') {
      return _records.where(_isPenalty).toList();
    }
    return _records;
  }

  double get _totalRewards => _records
      .where((r) => !_isPenalty(r))
      .fold<double>(0.0, (sum, r) => sum + (r.amount ?? 0.0));

  double get _totalPenalties => _records
      .where(_isPenalty)
      .fold<double>(0.0, (sum, r) => sum + (r.amount ?? 0.0));

  Future<void> _openAddDialog(String initialType) async {
    final user = ref.read(authProvider);
    final saved = await RewardPenaltyDialog.show(
      context,
      db: _db,
      staffList: [widget.staff],
      initialStaff: widget.staff,
      initialType: initialType,
      issuedBy: user?.username ?? 'ui',
    );
    if (saved) {
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(
          content: Text(
            initialType == 'penalty'
                ? 'تم تسجيل الخصم / الجزاء بنجاح'
                : 'تم تسجيل المكافأة / الإضافي بنجاح',
          ),
          backgroundColor: MadarColors.success,
        ),
      );
    }
  }

  Future<void> _confirmCancel(RewardPenalty record) async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('تأكيد الحذف'),
        content: Text('هل تريد إلغاء السجل "${record.title}"؟'),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('تراجع'),
          ),
          ElevatedButton(
            style: ElevatedButton.styleFrom(
              backgroundColor: MadarColors.error,
              foregroundColor: Colors.white,
            ),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('حذف'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;

    final service = AttendanceReportService(_dao);
    final ok = await service.deleteRewardFromApi(record.id);
    if (!mounted) return;
    if (ok) {
      await _loadData();
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('تم إلغاء السجل بنجاح'),
          backgroundColor: MadarColors.success,
        ),
      );
    }
  }

  String _categoryLabel(String category) => switch (category.trim().toLowerCase()) {
    'bonus' => 'مكافأة / إضافي',
    'allowance' => 'بدل',
    'performance' => 'مكافأة أداء',
    'attendance' => 'حافز انتظام',
    'penalty' => 'خصم / جزاء',
    'damage' => 'تلف / كسر',
    'behavior' => 'سلوك / مخالفة',
    _ => category,
  };

  @override
  Widget build(BuildContext context) {
    final totalRewards = _totalRewards;
    final totalPenalties = _totalPenalties;
    final net = totalRewards - totalPenalties;
    final items = _filteredRecords;

    return Scaffold(
      backgroundColor: context.bgCanvas,
      body: _isLoading
          ? const Center(child: CircularProgressIndicator())
          : Column(
              children: [
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Row(
                        children: [
                          Expanded(
                            child: _summaryCard(
                              'إجمالي المكافآت',
                              CurrencyHelper.formatCurrency(totalRewards),
                              MadarColors.success,
                              Icons.trending_up,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _summaryCard(
                              'إجمالي الخصومات',
                              CurrencyHelper.formatCurrency(totalPenalties),
                              MadarColors.error,
                              Icons.trending_down,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: _summaryCard(
                              'الصافي',
                              CurrencyHelper.formatCurrency(net),
                              net >= 0 ? context.primaryColor : MadarColors.error,
                              Icons.account_balance_wallet_outlined,
                            ),
                          ),
                        ],
                      ),
                      const SizedBox(height: 12),
                      Wrap(
                        spacing: 8,
                        runSpacing: 8,
                        alignment: WrapAlignment.spaceBetween,
                        crossAxisAlignment: WrapCrossAlignment.center,
                        children: [
                          Wrap(
                            spacing: 8,
                            children: [
                              ChoiceChip(
                                label: Text('الكل (${_records.length})'),
                                selected: _filter == 'all',
                                onSelected: (_) =>
                                    setState(() => _filter = 'all'),
                              ),
                              ChoiceChip(
                                label: Text(
                                  'المكافآت (${_records.where((r) => !_isPenalty(r)).length})',
                                ),
                                selected: _filter == 'reward',
                                onSelected: (_) =>
                                    setState(() => _filter = 'reward'),
                              ),
                              ChoiceChip(
                                label: Text(
                                  'الخصومات (${_records.where(_isPenalty).length})',
                                ),
                                selected: _filter == 'penalty',
                                onSelected: (_) =>
                                    setState(() => _filter = 'penalty'),
                              ),
                            ],
                          ),
                          Wrap(
                            spacing: 8,
                            children: [
                              ElevatedButton.icon(
                                onPressed: () => _openAddDialog('reward'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: MadarColors.success,
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(Icons.add, size: 18),
                                label: const Text('إضافة مكافأة'),
                              ),
                              ElevatedButton.icon(
                                onPressed: () => _openAddDialog('penalty'),
                                style: ElevatedButton.styleFrom(
                                  backgroundColor: MadarColors.error,
                                  foregroundColor: Colors.white,
                                ),
                                icon: const Icon(Icons.remove, size: 18),
                                label: const Text('إضافة خصم'),
                              ),
                            ],
                          ),
                        ],
                      ),
                    ],
                  ),
                ),
                const Divider(height: 1),
                Expanded(
                  child: items.isEmpty
                      ? Center(
                          child: Column(
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              Icon(
                                Icons.card_giftcard_outlined,
                                size: 64,
                                color: context.textMuted,
                              ),
                              const SizedBox(height: 12),
                              Text(
                                'لا توجد مكافآت أو خصومات مسجلة',
                                style: TextStyle(
                                  fontSize: 16,
                                  color: context.textSecondary,
                                ),
                              ),
                            ],
                          ),
                        )
                      : ListView.builder(
                          padding: const EdgeInsets.all(16),
                          itemCount: items.length,
                          itemBuilder: (context, index) =>
                              _buildRecordCard(items[index]),
                        ),
                ),
              ],
            ),
    );
  }

  Widget _summaryCard(
    String label,
    String value,
    Color color,
    IconData icon,
  ) {
    return Container(
      padding: const EdgeInsets.all(12),
      decoration: BoxDecoration(
        color: context.bgCard,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: color.withValues(alpha: 0.3)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(icon, size: 16, color: color),
              const SizedBox(width: 6),
              Expanded(
                child: Text(
                  label,
                  style: TextStyle(color: context.textSecondary, fontSize: 12),
                  overflow: TextOverflow.ellipsis,
                ),
              ),
            ],
          ),
          const SizedBox(height: 6),
          Text(
            value,
            style: TextStyle(
              color: color,
              fontSize: 16,
              fontWeight: FontWeight.bold,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildRecordCard(RewardPenalty record) {
    final isPenalty = _isPenalty(record);
    final color = isPenalty ? MadarColors.error : MadarColors.success;

    return Card(
      color: context.bgCard,
      margin: const EdgeInsets.only(bottom: 10),
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: BorderSide(color: context.borderColor),
      ),
      child: Padding(
        padding: const EdgeInsets.all(14),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  decoration: BoxDecoration(
                    color: color.withValues(alpha: 0.14),
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: color.withValues(alpha: 0.45)),
                  ),
                  child: Text(
                    isPenalty ? 'خصم / جزاء' : 'مكافأة / إضافي',
                    style: TextStyle(
                      color: color,
                      fontSize: 12,
                      fontWeight: FontWeight.bold,
                    ),
                  ),
                ),
                const SizedBox(width: 8),
                Text(
                  _categoryLabel(record.category),
                  style: TextStyle(color: context.textSecondary, fontSize: 12),
                ),
                const Spacer(),
                Text(
                  CurrencyHelper.formatCurrency(record.amount ?? 0.0),
                  style: TextStyle(
                    color: color,
                    fontSize: 17,
                    fontWeight: FontWeight.bold,
                  ),
                ),
              ],
            ),
            const SizedBox(height: 10),
            Text(
              record.title,
              style: TextStyle(
                color: context.textPrimary,
                fontSize: 15,
                fontWeight: FontWeight.w600,
              ),
            ),
            if (record.notes != null && record.notes!.trim().isNotEmpty) ...[
              const SizedBox(height: 4),
              Text(
                record.notes!,
                style: TextStyle(color: context.textSecondary, fontSize: 13),
              ),
            ],
            const Divider(height: 18),
            Row(
              children: [
                Icon(Icons.event_outlined, size: 15, color: context.textMuted),
                const SizedBox(width: 4),
                Text(
                  DateFormat('yyyy-MM-dd').format(record.effectiveDate),
                  style: TextStyle(color: context.textSecondary, fontSize: 12),
                ),
                const SizedBox(width: 14),
                Icon(Icons.person_outline, size: 15, color: context.textMuted),
                const SizedBox(width: 4),
                Text(
                  record.issuedBy,
                  style: TextStyle(color: context.textSecondary, fontSize: 12),
                ),
                const Spacer(),
                OutlinedButton.icon(
                  onPressed: () => _confirmCancel(record),
                  icon: const Icon(
                    Icons.delete_outline,
                    size: 16,
                    color: MadarColors.error,
                  ),
                  label: const Text(
                    'حذف',
                    style: TextStyle(color: MadarColors.error),
                  ),
                  style: OutlinedButton.styleFrom(
                    side: const BorderSide(color: MadarColors.error),
                    padding: const EdgeInsets.symmetric(
                      horizontal: 10,
                      vertical: 6,
                    ),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
