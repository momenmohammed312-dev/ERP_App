import 'package:pos_offline_desktop/core/database/app_database.dart';
import 'package:pos_offline_desktop/core/database/dao/staff_management_dao.dart';
import 'package:pos_offline_desktop/core/models/user_model.dart';
import 'package:pos_offline_desktop/core/services/validation/permission_validator.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_deduction_calculator.dart';
import 'package:pos_offline_desktop/services/attendance/attendance_report_service.dart';

enum StaffReportScope { allEmployees, singleEmployee }

enum StaffReportType {
  comprehensive,
  payroll,
  attendance,
  departure,
  advances,
  permissions,
  rewards,
  penalties,
}

class StaffReportAccess {
  const StaffReportAccess({required this.canViewSalaries, this.canExport = true});

  final bool canViewSalaries;
  final bool canExport;

  factory StaffReportAccess.fromUser(User? user) => StaffReportAccess(
    canViewSalaries:
        PermissionValidator.hasPermission(user, Permission.viewSalaries) ||
        PermissionValidator.hasPermission(user, Permission.manageSalaries),
    canExport: user == null
        ? false
        : (PermissionValidator.hasPermission(user, Permission.exportReports) ||
            PermissionValidator.hasPermission(user, Permission.viewReports) ||
            PermissionValidator.hasPermission(user, Permission.viewEmployees)),
  );

  Map<String, dynamic> toJson() => {
    'canViewSalaries': canViewSalaries,
    'canExport': canExport,
  };
}

class StaffReportFilter {
  const StaffReportFilter({
    required this.from,
    required this.to,
    this.scope = StaffReportScope.allEmployees,
    this.staffId,
    this.department,
    this.position,
    this.employeeStatus,
    this.searchQuery,
    this.sortBy,
    this.sortAscending = true,
  });

  final DateTime from;
  final DateTime to;
  final StaffReportScope scope;
  final String? staffId;
  final String? department;
  final String? position;
  final String? employeeStatus;
  final String? searchQuery;
  final String? sortBy;
  final bool sortAscending;
}

class StaffReportEmployeeRef {
  const StaffReportEmployeeRef({
    required this.staffId,
    required this.name,
    this.department,
    required this.position,
    required this.status,
    required this.isActive,
  });

  final String staffId;
  final String name;
  final String? department;
  final String position;
  final String status;
  final bool isActive;

  Map<String, dynamic> toJson() => {
    'staffId': staffId,
    'name': name,
    'department': department,
    'position': position,
    'status': status,
    'isActive': isActive,
  };
}

class StaffReportFilterOptions {
  const StaffReportFilterOptions({
    required this.departments,
    required this.positions,
    required this.statuses,
    required this.employees,
  });

  final List<String> departments;
  final List<String> positions;
  final List<String> statuses;
  final List<StaffReportEmployeeRef> employees;

  Map<String, dynamic> toJson() => {
    'departments': departments,
    'positions': positions,
    'statuses': statuses,
    'employees': employees.map((employee) => employee.toJson()).toList(),
  };
}

class DepartureDayEntry {
  const DepartureDayEntry({
    required this.date,
    this.checkInTime,
    this.checkOutTime,
    required this.scheduledEnd,
    required this.status,
    required this.earlyDepartureMinutes,
    required this.actualWorkingHours,
    required this.missingCheckOut,
    required this.excused,
    this.notes,
  });

  final String date;
  final DateTime? checkInTime;
  final DateTime? checkOutTime;
  final String scheduledEnd;
  final String status;
  final int earlyDepartureMinutes;
  final double actualWorkingHours;
  final bool missingCheckOut;
  final bool excused;
  final String? notes;

  Map<String, dynamic> toJson() => {
    'date': date,
    'checkInTime': checkInTime?.toIso8601String(),
    'checkOutTime': checkOutTime?.toIso8601String(),
    'scheduledEnd': scheduledEnd,
    'status': status,
    'earlyDepartureMinutes': earlyDepartureMinutes,
    'actualWorkingHours': actualWorkingHours,
    'missingCheckOut': missingCheckOut,
    'excused': excused,
    'notes': notes,
  };
}

class EmployeeDepartureSummary {
  const EmployeeDepartureSummary({
    required this.staffId,
    required this.staffName,
    this.department,
    required this.position,
    required this.recordedCheckoutDays,
    required this.missingCheckoutDays,
    required this.earlyDepartureDays,
    required this.totalEarlyDepartureMinutes,
    required this.totalActualWorkingHours,
    required this.averageWorkingHours,
    this.averageCheckOutTime,
    this.earliestCheckOutTime,
  });

  final String staffId;
  final String staffName;
  final String? department;
  final String position;
  final int recordedCheckoutDays;
  final int missingCheckoutDays;
  final int earlyDepartureDays;
  final int totalEarlyDepartureMinutes;
  final double totalActualWorkingHours;
  final double averageWorkingHours;
  final String? averageCheckOutTime;
  final String? earliestCheckOutTime;

  Map<String, dynamic> toJson() => {
    'staffId': staffId,
    'staffName': staffName,
    'department': department,
    'position': position,
    'recordedCheckoutDays': recordedCheckoutDays,
    'missingCheckoutDays': missingCheckoutDays,
    'earlyDepartureDays': earlyDepartureDays,
    'totalEarlyDepartureMinutes': totalEarlyDepartureMinutes,
    'totalActualWorkingHours': totalActualWorkingHours,
    'averageWorkingHours': averageWorkingHours,
    'averageCheckOutTime': averageCheckOutTime,
    'earliestCheckOutTime': earliestCheckOutTime,
  };
}

class DepartureReportTotals {
  const DepartureReportTotals({
    required this.employeesCount,
    required this.recordedCheckoutDays,
    required this.missingCheckoutDays,
    required this.earlyDepartureDays,
    required this.totalEarlyDepartureMinutes,
    required this.totalActualWorkingHours,
    required this.averageWorkingHours,
  });

  final int employeesCount;
  final int recordedCheckoutDays;
  final int missingCheckoutDays;
  final int earlyDepartureDays;
  final int totalEarlyDepartureMinutes;
  final double totalActualWorkingHours;
  final double averageWorkingHours;

  Map<String, dynamic> toJson() => {
    'employeesCount': employeesCount,
    'recordedCheckoutDays': recordedCheckoutDays,
    'missingCheckoutDays': missingCheckoutDays,
    'earlyDepartureDays': earlyDepartureDays,
    'totalEarlyDepartureMinutes': totalEarlyDepartureMinutes,
    'totalActualWorkingHours': totalActualWorkingHours,
    'averageWorkingHours': averageWorkingHours,
  };
}

class DepartureReport {
  const DepartureReport({
    required this.fromDate,
    required this.toDate,
    required this.generatedAt,
    required this.totals,
    required this.employees,
    required this.entries,
  });

  final String fromDate;
  final String toDate;
  final DateTime generatedAt;
  final DepartureReportTotals totals;
  final List<EmployeeDepartureSummary> employees;
  final List<DepartureDayEntry> entries;

  Map<String, dynamic> toJson() => {
    'fromDate': fromDate,
    'toDate': toDate,
    'generatedAt': generatedAt.toIso8601String(),
    'totals': totals.toJson(),
    'employees': employees.map((employee) => employee.toJson()).toList(),
    'entries': entries.map((entry) => entry.toJson()).toList(),
  };
}

class PayrollSlipEntry {
  const PayrollSlipEntry({
    required this.id,
    required this.staffId,
    required this.staffName,
    this.department,
    required this.position,
    required this.payrollPeriod,
    required this.periodStart,
    required this.periodEnd,
    required this.basicSalary,
    required this.allowances,
    required this.overtimePay,
    required this.rewardsAndBonuses,
    required this.grossEarnings,
    required this.advances,
    required this.lateDeduction,
    required this.permissionDeduction,
    required this.penaltiesTotal,
    required this.taxesAndInsurance,
    required this.otherDeductions,
    required this.totalDeductions,
    required this.netSalary,
    required this.status,
    this.paymentDate,
    this.paymentMethod,
  });

  final int id;
  final String staffId;
  final String staffName;
  final String? department;
  final String position;
  final String payrollPeriod;
  final String periodStart;
  final String periodEnd;
  final double basicSalary;
  final double allowances;
  final double overtimePay;
  final double rewardsAndBonuses;
  final double grossEarnings;
  final double advances;
  final double lateDeduction;
  final double permissionDeduction;
  final double penaltiesTotal;
  final double taxesAndInsurance;
  final double otherDeductions;
  final double totalDeductions;
  final double netSalary;
  final String status;
  final String? paymentDate;
  final String? paymentMethod;

  Map<String, dynamic> toJson() => {
    'id': id,
    'staffId': staffId,
    'staffName': staffName,
    'department': department,
    'position': position,
    'payrollPeriod': payrollPeriod,
    'periodStart': periodStart,
    'periodEnd': periodEnd,
    'basicSalary': basicSalary,
    'allowances': allowances,
    'overtimePay': overtimePay,
    'rewardsAndBonuses': rewardsAndBonuses,
    'grossEarnings': grossEarnings,
    'advances': advances,
    'lateDeduction': lateDeduction,
    'permissionDeduction': permissionDeduction,
    'penaltiesTotal': penaltiesTotal,
    'taxesAndInsurance': taxesAndInsurance,
    'otherDeductions': otherDeductions,
    'totalDeductions': totalDeductions,
    'netSalary': netSalary,
    'status': status,
    'paymentDate': paymentDate,
    'paymentMethod': paymentMethod,
  };
}

class EmployeePayrollSummary {
  const EmployeePayrollSummary({
    required this.staffId,
    required this.staffName,
    this.department,
    required this.position,
    required this.slipsCount,
    required this.basicSalary,
    required this.allowances,
    required this.overtimePay,
    required this.rewardsAndBonuses,
    required this.grossEarnings,
    required this.advances,
    required this.lateDeduction,
    required this.permissionDeduction,
    required this.penaltiesTotal,
    required this.taxesAndInsurance,
    required this.otherDeductions,
    required this.totalDeductions,
    required this.netSalary,
    required this.paidNetTotal,
    required this.unpaidNetTotal,
  });

  final String staffId;
  final String staffName;
  final String? department;
  final String position;
  final int slipsCount;
  final double basicSalary;
  final double allowances;
  final double overtimePay;
  final double rewardsAndBonuses;
  final double grossEarnings;
  final double advances;
  final double lateDeduction;
  final double permissionDeduction;
  final double penaltiesTotal;
  final double taxesAndInsurance;
  final double otherDeductions;
  final double totalDeductions;
  final double netSalary;
  final double paidNetTotal;
  final double unpaidNetTotal;

  Map<String, dynamic> toJson() => {
    'staffId': staffId,
    'staffName': staffName,
    'department': department,
    'position': position,
    'slipsCount': slipsCount,
    'basicSalary': basicSalary,
    'allowances': allowances,
    'overtimePay': overtimePay,
    'rewardsAndBonuses': rewardsAndBonuses,
    'grossEarnings': grossEarnings,
    'advances': advances,
    'lateDeduction': lateDeduction,
    'permissionDeduction': permissionDeduction,
    'penaltiesTotal': penaltiesTotal,
    'taxesAndInsurance': taxesAndInsurance,
    'otherDeductions': otherDeductions,
    'totalDeductions': totalDeductions,
    'netSalary': netSalary,
    'paidNetTotal': paidNetTotal,
    'unpaidNetTotal': unpaidNetTotal,
  };
}

class PayrollReportTotals {
  const PayrollReportTotals({
    required this.employeesCount,
    required this.slipsCount,
    required this.basicSalary,
    required this.allowances,
    required this.overtimePay,
    required this.rewardsAndBonuses,
    required this.grossEarnings,
    required this.advances,
    required this.lateDeduction,
    required this.permissionDeduction,
    required this.penaltiesTotal,
    required this.taxesAndInsurance,
    required this.otherDeductions,
    required this.totalDeductions,
    required this.netSalary,
    required this.paidNetTotal,
    required this.unpaidNetTotal,
  });

  final int employeesCount;
  final int slipsCount;
  final double basicSalary;
  final double allowances;
  final double overtimePay;
  final double rewardsAndBonuses;
  final double grossEarnings;
  final double advances;
  final double lateDeduction;
  final double permissionDeduction;
  final double penaltiesTotal;
  final double taxesAndInsurance;
  final double otherDeductions;
  final double totalDeductions;
  final double netSalary;
  final double paidNetTotal;
  final double unpaidNetTotal;

  Map<String, dynamic> toJson() => {
    'employeesCount': employeesCount,
    'slipsCount': slipsCount,
    'basicSalary': basicSalary,
    'allowances': allowances,
    'overtimePay': overtimePay,
    'rewardsAndBonuses': rewardsAndBonuses,
    'grossEarnings': grossEarnings,
    'advances': advances,
    'lateDeduction': lateDeduction,
    'permissionDeduction': permissionDeduction,
    'penaltiesTotal': penaltiesTotal,
    'taxesAndInsurance': taxesAndInsurance,
    'otherDeductions': otherDeductions,
    'totalDeductions': totalDeductions,
    'netSalary': netSalary,
    'paidNetTotal': paidNetTotal,
    'unpaidNetTotal': unpaidNetTotal,
  };
}

class PayrollReport {
  const PayrollReport({
    required this.fromDate,
    required this.toDate,
    required this.generatedAt,
    required this.totals,
    required this.employees,
    required this.slips,
  });

  final String fromDate;
  final String toDate;
  final DateTime generatedAt;
  final PayrollReportTotals totals;
  final List<EmployeePayrollSummary> employees;
  final List<PayrollSlipEntry> slips;

  Map<String, dynamic> toJson() => {
    'fromDate': fromDate,
    'toDate': toDate,
    'generatedAt': generatedAt.toIso8601String(),
    'totals': totals.toJson(),
    'employees': employees.map((employee) => employee.toJson()).toList(),
    'slips': slips.map((slip) => slip.toJson()).toList(),
  };
}

class AdvanceReportEntry {
  const AdvanceReportEntry({
    required this.id,
    required this.staffId,
    required this.staffName,
    this.department,
    required this.position,
    required this.amount,
    required this.paidAmount,
    required this.remainingAmount,
    required this.status,
    required this.requestDate,
    this.paymentDate,
    this.deductOnPeriod,
    this.installmentMonths,
    this.monthlyDeduction,
    this.reason,
    this.paymentMethod,
    required this.scheduleSummary,
  });

  final int id;
  final String staffId;
  final String staffName;
  final String? department;
  final String position;
  final double amount;
  final double paidAmount;
  final double remainingAmount;
  final String status;
  final String requestDate;
  final String? paymentDate;
  final String? deductOnPeriod;
  final int? installmentMonths;
  final double? monthlyDeduction;
  final String? reason;
  final String? paymentMethod;
  final String scheduleSummary;

  Map<String, dynamic> toJson() => {
    'id': id,
    'staffId': staffId,
    'staffName': staffName,
    'department': department,
    'position': position,
    'amount': amount,
    'paidAmount': paidAmount,
    'remainingAmount': remainingAmount,
    'status': status,
    'requestDate': requestDate,
    'paymentDate': paymentDate,
    'deductOnPeriod': deductOnPeriod,
    'installmentMonths': installmentMonths,
    'monthlyDeduction': monthlyDeduction,
    'reason': reason,
    'paymentMethod': paymentMethod,
    'scheduleSummary': scheduleSummary,
  };
}

class EmployeeAdvancesSummary {
  const EmployeeAdvancesSummary({
    required this.staffId,
    required this.staffName,
    this.department,
    required this.position,
    required this.advancesCount,
    required this.disbursedTotal,
    required this.pendingTotal,
    required this.rejectedCount,
    required this.repaidTotal,
    required this.remainingTotal,
    required this.activeInstallmentsCount,
    this.nextDeductionPeriod,
  });

  final String staffId;
  final String staffName;
  final String? department;
  final String position;
  final int advancesCount;
  final double disbursedTotal;
  final double pendingTotal;
  final int rejectedCount;
  final double repaidTotal;
  final double remainingTotal;
  final int activeInstallmentsCount;
  final String? nextDeductionPeriod;

  Map<String, dynamic> toJson() => {
    'staffId': staffId,
    'staffName': staffName,
    'department': department,
    'position': position,
    'advancesCount': advancesCount,
    'disbursedTotal': disbursedTotal,
    'pendingTotal': pendingTotal,
    'rejectedCount': rejectedCount,
    'repaidTotal': repaidTotal,
    'remainingTotal': remainingTotal,
    'activeInstallmentsCount': activeInstallmentsCount,
    'nextDeductionPeriod': nextDeductionPeriod,
  };
}

class AdvancesReportTotals {
  const AdvancesReportTotals({
    required this.employeesCount,
    required this.advancesCount,
    required this.disbursedTotal,
    required this.pendingTotal,
    required this.rejectedCount,
    required this.repaidTotal,
    required this.remainingTotal,
    required this.activeInstallmentsCount,
  });

  final int employeesCount;
  final int advancesCount;
  final double disbursedTotal;
  final double pendingTotal;
  final int rejectedCount;
  final double repaidTotal;
  final double remainingTotal;
  final int activeInstallmentsCount;

  Map<String, dynamic> toJson() => {
    'employeesCount': employeesCount,
    'advancesCount': advancesCount,
    'disbursedTotal': disbursedTotal,
    'pendingTotal': pendingTotal,
    'rejectedCount': rejectedCount,
    'repaidTotal': repaidTotal,
    'remainingTotal': remainingTotal,
    'activeInstallmentsCount': activeInstallmentsCount,
  };
}

class AdvancesReport {
  const AdvancesReport({
    required this.fromDate,
    required this.toDate,
    required this.generatedAt,
    required this.totals,
    required this.employees,
    required this.entries,
  });

  final String fromDate;
  final String toDate;
  final DateTime generatedAt;
  final AdvancesReportTotals totals;
  final List<EmployeeAdvancesSummary> employees;
  final List<AdvanceReportEntry> entries;

  Map<String, dynamic> toJson() => {
    'fromDate': fromDate,
    'toDate': toDate,
    'generatedAt': generatedAt.toIso8601String(),
    'totals': totals.toJson(),
    'employees': employees.map((employee) => employee.toJson()).toList(),
    'entries': entries.map((entry) => entry.toJson()).toList(),
  };
}

class PermissionReportEntry {
  const PermissionReportEntry({
    required this.attendanceId,
    required this.staffId,
    required this.staffName,
    this.department,
    required this.position,
    required this.date,
    required this.permissionType,
    required this.permissionTypeLabel,
    required this.durationHours,
    required this.excusedHours,
    required this.status,
    required this.approvalStatus,
    this.approvedBy,
    this.notes,
  });

  final int attendanceId;
  final String staffId;
  final String staffName;
  final String? department;
  final String position;
  final String date;
  final String permissionType;
  final String permissionTypeLabel;
  final double durationHours;
  final double excusedHours;
  final String status;
  final String approvalStatus;
  final String? approvedBy;
  final String? notes;

  Map<String, dynamic> toJson() => {
    'attendanceId': attendanceId,
    'staffId': staffId,
    'staffName': staffName,
    'department': department,
    'position': position,
    'date': date,
    'permissionType': permissionType,
    'permissionTypeLabel': permissionTypeLabel,
    'durationHours': durationHours,
    'excusedHours': excusedHours,
    'status': status,
    'approvalStatus': approvalStatus,
    'approvedBy': approvedBy,
    'notes': notes,
  };
}

class EmployeePermissionsSummary {
  const EmployeePermissionsSummary({
    required this.staffId,
    required this.staffName,
    this.department,
    required this.position,
    required this.totalCount,
    required this.fullDayCount,
    required this.partialCount,
    required this.lateExcuseCount,
    required this.totalPermissionHours,
    required this.totalExcusedHours,
    required this.approvedCount,
  });

  final String staffId;
  final String staffName;
  final String? department;
  final String position;
  final int totalCount;
  final int fullDayCount;
  final int partialCount;
  final int lateExcuseCount;
  final double totalPermissionHours;
  final double totalExcusedHours;
  final int approvedCount;

  Map<String, dynamic> toJson() => {
    'staffId': staffId,
    'staffName': staffName,
    'department': department,
    'position': position,
    'totalCount': totalCount,
    'fullDayCount': fullDayCount,
    'partialCount': partialCount,
    'lateExcuseCount': lateExcuseCount,
    'totalPermissionHours': totalPermissionHours,
    'totalExcusedHours': totalExcusedHours,
    'approvedCount': approvedCount,
  };
}

class PermissionsReportTotals {
  const PermissionsReportTotals({
    required this.employeesCount,
    required this.totalCount,
    required this.fullDayCount,
    required this.partialCount,
    required this.lateExcuseCount,
    required this.totalPermissionHours,
    required this.totalExcusedHours,
    required this.approvedCount,
  });

  final int employeesCount;
  final int totalCount;
  final int fullDayCount;
  final int partialCount;
  final int lateExcuseCount;
  final double totalPermissionHours;
  final double totalExcusedHours;
  final int approvedCount;

  Map<String, dynamic> toJson() => {
    'employeesCount': employeesCount,
    'totalCount': totalCount,
    'fullDayCount': fullDayCount,
    'partialCount': partialCount,
    'lateExcuseCount': lateExcuseCount,
    'totalPermissionHours': totalPermissionHours,
    'totalExcusedHours': totalExcusedHours,
    'approvedCount': approvedCount,
  };
}

class PermissionsReport {
  const PermissionsReport({
    required this.fromDate,
    required this.toDate,
    required this.generatedAt,
    required this.totals,
    required this.employees,
    required this.entries,
  });

  final String fromDate;
  final String toDate;
  final DateTime generatedAt;
  final PermissionsReportTotals totals;
  final List<EmployeePermissionsSummary> employees;
  final List<PermissionReportEntry> entries;

  Map<String, dynamic> toJson() => {
    'fromDate': fromDate,
    'toDate': toDate,
    'generatedAt': generatedAt.toIso8601String(),
    'totals': totals.toJson(),
    'employees': employees.map((employee) => employee.toJson()).toList(),
    'entries': entries.map((entry) => entry.toJson()).toList(),
  };
}

class RewardPenaltyReportEntry {
  const RewardPenaltyReportEntry({
    required this.id,
    required this.staffId,
    required this.staffName,
    this.department,
    required this.position,
    required this.type,
    required this.category,
    required this.categoryLabel,
    required this.title,
    this.description,
    required this.amount,
    required this.effectiveDate,
    required this.issuedBy,
    required this.status,
    this.notes,
  });

  final int id;
  final String staffId;
  final String staffName;
  final String? department;
  final String position;
  final String type;
  final String category;
  final String categoryLabel;
  final String title;
  final String? description;
  final double amount;
  final String effectiveDate;
  final String issuedBy;
  final String status;
  final String? notes;

  Map<String, dynamic> toJson() => {
    'id': id,
    'staffId': staffId,
    'staffName': staffName,
    'department': department,
    'position': position,
    'type': type,
    'category': category,
    'categoryLabel': categoryLabel,
    'title': title,
    'description': description,
    'amount': amount,
    'effectiveDate': effectiveDate,
    'issuedBy': issuedBy,
    'status': status,
    'notes': notes,
  };
}

class EmployeeRewardsPenaltiesSummary {
  const EmployeeRewardsPenaltiesSummary({
    required this.staffId,
    required this.staffName,
    this.department,
    required this.position,
    required this.count,
    required this.totalAmount,
    this.latestDate,
  });

  final String staffId;
  final String staffName;
  final String? department;
  final String position;
  final int count;
  final double totalAmount;
  final String? latestDate;

  Map<String, dynamic> toJson() => {
    'staffId': staffId,
    'staffName': staffName,
    'department': department,
    'position': position,
    'count': count,
    'totalAmount': totalAmount,
    'latestDate': latestDate,
  };
}

class RewardsPenaltiesReportTotals {
  const RewardsPenaltiesReportTotals({
    required this.employeesCount,
    required this.entriesCount,
    required this.totalAmount,
  });

  final int employeesCount;
  final int entriesCount;
  final double totalAmount;

  Map<String, dynamic> toJson() => {
    'employeesCount': employeesCount,
    'entriesCount': entriesCount,
    'totalAmount': totalAmount,
  };
}

class RewardsPenaltiesReport {
  const RewardsPenaltiesReport({
    required this.kind,
    required this.fromDate,
    required this.toDate,
    required this.generatedAt,
    required this.totals,
    required this.employees,
    required this.entries,
  });

  final String kind;
  final String fromDate;
  final String toDate;
  final DateTime generatedAt;
  final RewardsPenaltiesReportTotals totals;
  final List<EmployeeRewardsPenaltiesSummary> employees;
  final List<RewardPenaltyReportEntry> entries;

  Map<String, dynamic> toJson() => {
    'kind': kind,
    'fromDate': fromDate,
    'toDate': toDate,
    'generatedAt': generatedAt.toIso8601String(),
    'totals': totals.toJson(),
    'employees': employees.map((employee) => employee.toJson()).toList(),
    'entries': entries.map((entry) => entry.toJson()).toList(),
  };
}

class EmployeeVacationSummary {
  const EmployeeVacationSummary({
    required this.staffId,
    required this.requestsCount,
    required this.approvedCount,
    required this.approvedDays,
    required this.pendingCount,
  });

  final String staffId;
  final int requestsCount;
  final int approvedCount;
  final int approvedDays;
  final int pendingCount;

  Map<String, dynamic> toJson() => {
    'staffId': staffId,
    'requestsCount': requestsCount,
    'approvedCount': approvedCount,
    'approvedDays': approvedDays,
    'pendingCount': pendingCount,
  };
}

class StaffMovementEvent {
  const StaffMovementEvent({
    required this.timestamp,
    required this.category,
    required this.title,
    required this.subtitle,
    this.amountOrHours,
    required this.status,
  });

  final DateTime timestamp;
  final String category;
  final String title;
  final String subtitle;
  final double? amountOrHours;
  final String status;

  Map<String, dynamic> toJson() => {
    'timestamp': timestamp.toIso8601String(),
    'category': category,
    'title': title,
    'subtitle': subtitle,
    'amountOrHours': amountOrHours,
    'status': status,
  };
}

class ComprehensiveEmployeeRow {
  const ComprehensiveEmployeeRow({
    required this.staffId,
    required this.staffName,
    this.department,
    required this.position,
    required this.status,
    required this.attendanceRatePercent,
    required this.presentDays,
    required this.absentDays,
    required this.lateDays,
    required this.totalWorkingHours,
    required this.earlyDepartureDays,
    required this.totalEarlyDepartureMinutes,
    required this.permissionsCount,
    required this.totalPermissionHours,
    required this.advancesDisbursed,
    required this.advancesRemaining,
    required this.vacationsApprovedDays,
    this.netSalary,
    this.grossEarnings,
    this.totalDeductions,
  });

  final String staffId;
  final String staffName;
  final String? department;
  final String position;
  final String status;
  final double attendanceRatePercent;
  final int presentDays;
  final int absentDays;
  final int lateDays;
  final double totalWorkingHours;
  final int earlyDepartureDays;
  final int totalEarlyDepartureMinutes;
  final int permissionsCount;
  final double totalPermissionHours;
  final double advancesDisbursed;
  final double advancesRemaining;
  final int vacationsApprovedDays;
  final double? netSalary;
  final double? grossEarnings;
  final double? totalDeductions;

  Map<String, dynamic> toJson() => {
    'staffId': staffId,
    'staffName': staffName,
    'department': department,
    'position': position,
    'status': status,
    'attendanceRatePercent': attendanceRatePercent,
    'presentDays': presentDays,
    'absentDays': absentDays,
    'lateDays': lateDays,
    'totalWorkingHours': totalWorkingHours,
    'earlyDepartureDays': earlyDepartureDays,
    'totalEarlyDepartureMinutes': totalEarlyDepartureMinutes,
    'permissionsCount': permissionsCount,
    'totalPermissionHours': totalPermissionHours,
    'advancesDisbursed': advancesDisbursed,
    'advancesRemaining': advancesRemaining,
    'vacationsApprovedDays': vacationsApprovedDays,
    'netSalary': netSalary,
    'grossEarnings': grossEarnings,
    'totalDeductions': totalDeductions,
  };
}

class ComprehensiveStaffReport {
  const ComprehensiveStaffReport({
    required this.fromDate,
    required this.toDate,
    required this.generatedAt,
    required this.salaryRestricted,
    required this.attendance,
    required this.departure,
    required this.advances,
    required this.permissions,
    this.payroll,
    required this.rows,
    required this.totals,
  });

  final String fromDate;
  final String toDate;
  final DateTime generatedAt;
  final bool salaryRestricted;
  final GeneralAttendanceReport attendance;
  final DepartureReport departure;
  final AdvancesReport advances;
  final PermissionsReport permissions;
  final PayrollReport? payroll;
  final List<ComprehensiveEmployeeRow> rows;
  final Map<String, dynamic> totals;

  Map<String, dynamic> toJson() => {
    'fromDate': fromDate,
    'toDate': toDate,
    'generatedAt': generatedAt.toIso8601String(),
    'salaryRestricted': salaryRestricted,
    'attendance': attendance.toJson(),
    'departure': departure.toJson(),
    'advances': advances.toJson(),
    'permissions': permissions.toJson(),
    'payroll': payroll?.toJson(),
    'rows': rows.map((row) => row.toJson()).toList(),
    'totals': Map<String, dynamic>.from(totals),
  };
}

class EmployeeComprehensiveDossier {
  const EmployeeComprehensiveDossier({
    required this.employee,
    required this.fromDate,
    required this.toDate,
    required this.generatedAt,
    required this.salaryRestricted,
    required this.attendance,
    required this.departure,
    required this.advances,
    required this.permissions,
    this.payroll,
    this.rewards,
    this.penalties,
    required this.vacationSummary,
    required this.timeline,
  });

  final Map<String, dynamic> employee;
  final String fromDate;
  final String toDate;
  final DateTime generatedAt;
  final bool salaryRestricted;
  final EmployeeAttendanceReport attendance;
  final DepartureReport departure;
  final AdvancesReport advances;
  final PermissionsReport permissions;
  final PayrollReport? payroll;
  final RewardsPenaltiesReport? rewards;
  final RewardsPenaltiesReport? penalties;
  final EmployeeVacationSummary vacationSummary;
  final List<StaffMovementEvent> timeline;

  Map<String, dynamic> toJson() => {
    'employee': Map<String, dynamic>.from(employee),
    'fromDate': fromDate,
    'toDate': toDate,
    'generatedAt': generatedAt.toIso8601String(),
    'salaryRestricted': salaryRestricted,
    'attendance': attendance.toJson(),
    'departure': departure.toJson(),
    'advances': advances.toJson(),
    'permissions': permissions.toJson(),
    'payroll': payroll?.toJson(),
    if (rewards != null) 'rewards': rewards!.toJson(),
    if (penalties != null) 'penalties': penalties!.toJson(),
    'vacationSummary': vacationSummary.toJson(),
    'timeline': timeline.map((event) => event.toJson()).toList(),
  };
}

class StaffReportBundle {
  const StaffReportBundle({
    required this.type,
    required this.scope,
    required this.fromDate,
    required this.toDate,
    required this.generatedAt,
    required this.salaryRestricted,
    this.comprehensiveReport,
    this.employeeDossier,
    this.payrollReport,
    this.attendanceReport,
    this.employeeAttendanceReport,
    this.departureReport,
    this.advancesReport,
    this.permissionsReport,
    this.rewardsReport,
    this.penaltiesReport,
  });

  final StaffReportType type;
  final StaffReportScope scope;
  final String fromDate;
  final String toDate;
  final DateTime generatedAt;
  final bool salaryRestricted;
  final ComprehensiveStaffReport? comprehensiveReport;
  final EmployeeComprehensiveDossier? employeeDossier;
  final PayrollReport? payrollReport;
  final GeneralAttendanceReport? attendanceReport;
  final EmployeeAttendanceReport? employeeAttendanceReport;
  final DepartureReport? departureReport;
  final AdvancesReport? advancesReport;
  final PermissionsReport? permissionsReport;
  final RewardsPenaltiesReport? rewardsReport;
  final RewardsPenaltiesReport? penaltiesReport;

  Map<String, dynamic> toJson() => {
    'type': type.name,
    'scope': scope.name,
    'fromDate': fromDate,
    'toDate': toDate,
    'generatedAt': generatedAt.toIso8601String(),
    'salaryRestricted': salaryRestricted,
    'comprehensiveReport': comprehensiveReport?.toJson(),
    'employeeDossier': employeeDossier?.toJson(),
    'payrollReport': payrollReport?.toJson(),
    'attendanceReport': attendanceReport?.toJson(),
    'employeeAttendanceReport': employeeAttendanceReport?.toJson(),
    'departureReport': departureReport?.toJson(),
    'advancesReport': advancesReport?.toJson(),
    'permissionsReport': permissionsReport?.toJson(),
    if (rewardsReport != null) 'rewardsReport': rewardsReport!.toJson(),
    if (penaltiesReport != null) 'penaltiesReport': penaltiesReport!.toJson(),
  };
}

class _ReportParts {
  _ReportParts({
    required this.attendance,
    this.employeeAttendance,
    required this.departure,
    required this.advances,
    required this.permissions,
    required this.rewards,
    required this.penalties,
    required this.payroll,
    required this.vacations,
    required this.vacationSummaries,
    required this.timeline,
  });

  final GeneralAttendanceReport attendance;
  final EmployeeAttendanceReport? employeeAttendance;
  final DepartureReport departure;
  final AdvancesReport advances;
  final PermissionsReport permissions;
  final RewardsPenaltiesReport rewards;
  final RewardsPenaltiesReport penalties;
  final PayrollReport? payroll;
  final List<Vacation> vacations;
  final Map<String, EmployeeVacationSummary> vacationSummaries;
  final List<StaffMovementEvent> timeline;
}

class StaffReportsCenterService {
  StaffReportsCenterService(
    this._db, {
    StaffManagementDao? dao,
    AttendanceReportService? attendanceReportService,
  }) : _dao = dao ?? _db.staffManagementDao,
       _attendanceService =
           attendanceReportService ??
           AttendanceReportService(dao ?? _db.staffManagementDao);

  final AppDatabase _db;
  final StaffManagementDao _dao;
  final AttendanceReportService _attendanceService;

  Future<StaffReportFilterOptions> getFilterOptions() async {
    final staff = await _dao.getAllStaff();
    final departments = <String>{};
    final positions = <String>{};
    final employees = <StaffReportEmployeeRef>[];
    for (final member in staff) {
      final department = (member.department ?? '').trim();
      if (department.isNotEmpty) departments.add(department);
      final position = member.position.trim();
      if (position.isNotEmpty) positions.add(position);
      employees.add(
        StaffReportEmployeeRef(
          staffId: member.staffId,
          name: member.name,
          department: member.department,
          position: member.position,
          status: member.status,
          isActive: member.isActive,
        ),
      );
    }
    final sortedEmployees = employees.toList()
      ..sort((a, b) => a.staffId.compareTo(b.staffId));
    return StaffReportFilterOptions(
      departments: departments.toList()..sort(),
      positions: positions.toList()..sort(),
      statuses: const ['active', 'on_leave', 'terminated'],
      employees: sortedEmployees,
    );
  }

  Future<StaffReportBundle> generateReport({
    required StaffReportType type,
    required StaffReportFilter filter,
    required StaffReportAccess access,
    bool includeEntries = false,
  }) async {
    final bundle = await generateEmployeeReportBundle(
      type: type,
      filter: filter,
      access: access,
      includeEntries: includeEntries,
    );
    if (bundle == null) throw StateError('Employee not found');
    return bundle;
  }

  Future<StaffReportBundle?> generateReportForEmployee({
    required StaffReportType type,
    required StaffReportFilter filter,
    required StaffReportAccess access,
    bool includeEntries = true,
  }) =>
      generateEmployeeReportBundle(
        type: type,
        filter: filter,
        access: access,
        includeEntries: includeEntries,
      );

  Future<StaffReportBundle?> generateEmployeeReportBundle({
    required StaffReportType type,
    required StaffReportFilter filter,
    required StaffReportAccess access,
    bool includeEntries = false,
  }) async {
    final fromDay = _day(filter.from);
    final toDay = _day(filter.to);
    if (fromDay.isAfter(toDay)) {
      throw ArgumentError('from must not be after to');
    }
    if (type == StaffReportType.payroll && !access.canViewSalaries) {
      throw PermissionException('لا تملك صلاحية عرض بيانات الرواتب والاستقطاعات');
    }

    final allStaff = await _dao.getAllStaff();
    final single = filter.scope == StaffReportScope.singleEmployee;
    if (single && (filter.staffId == null || filter.staffId!.trim().isEmpty)) {
      throw ArgumentError('staffId is required for single employee reports');
    }

    Staff? employee;
    List<Staff> staff;
    if (single) {
      for (final member in allStaff) {
        if (member.staffId == filter.staffId &&
            member.status.toLowerCase() != 'deleted') {
          employee = member;
          break;
        }
      }
      if (employee == null) return null;
      staff = [employee];
    } else {
      staff = _filterStaff(allStaff, filter);
    }

    final salaryRestricted = !access.canViewSalaries;
    final parts = await _buildParts(
      fromDay: fromDay,
      toDay: toDay,
      staff: staff,
      employee: employee,
      access: access,
      includeEntries: includeEntries || single,
    );

    final generatedAt = DateTime.now();
    final fromText = _formatDay(fromDay);
    final toText = _formatDay(toDay);
    final payrollForPayload = access.canViewSalaries ? parts.payroll : null;

    ComprehensiveStaffReport? comprehensive;
    EmployeeComprehensiveDossier? dossier;
    if (type == StaffReportType.comprehensive) {
      if (single && employee != null) {
        final attendance = parts.employeeAttendance!;
        final employeeJson = <String, dynamic>{
          'staffId': employee.staffId,
          'name': employee.name,
          'department': employee.department,
          'position': employee.position,
          'employmentType': employee.employmentType,
          'status': employee.status,
          'isActive': employee.isActive,
        };
        if (!salaryRestricted) employeeJson['basicSalary'] = employee.basicSalary;
        dossier = EmployeeComprehensiveDossier(
          employee: employeeJson,
          fromDate: fromText,
          toDate: toText,
          generatedAt: generatedAt,
          salaryRestricted: salaryRestricted,
          attendance: attendance,
          departure: parts.departure,
          advances: parts.advances,
          permissions: parts.permissions,
          payroll: payrollForPayload,
          rewards: parts.rewards,
          penalties: parts.penalties,
          vacationSummary:
              parts.vacationSummaries[employee.staffId] ??
              EmployeeVacationSummary(
                staffId: employee.staffId,
                requestsCount: 0,
                approvedCount: 0,
                approvedDays: 0,
                pendingCount: 0,
              ),
          timeline: parts.timeline,
        );
      } else {
        comprehensive = ComprehensiveStaffReport(
          fromDate: fromText,
          toDate: toText,
          generatedAt: generatedAt,
          salaryRestricted: salaryRestricted,
          attendance: parts.attendance,
          departure: parts.departure,
          advances: parts.advances,
          permissions: parts.permissions,
          payroll: payrollForPayload,
          rows: _buildComprehensiveRows(
            staff: staff,
            attendance: parts.attendance,
            departure: parts.departure,
            advances: parts.advances,
            permissions: parts.permissions,
            vacations: parts.vacationSummaries,
            payroll: payrollForPayload,
            salaryRestricted: salaryRestricted,
          ),
          totals: _comprehensiveTotals(
            staff,
            parts,
            payrollForPayload,
            salaryRestricted,
          ),
        );
      }
    }

    return StaffReportBundle(
      type: type,
      scope: filter.scope,
      fromDate: fromText,
      toDate: toText,
      generatedAt: generatedAt,
      salaryRestricted: salaryRestricted,
      comprehensiveReport: comprehensive,
      employeeDossier: dossier,
      payrollReport: type == StaffReportType.payroll ? payrollForPayload : null,
      attendanceReport: type == StaffReportType.attendance ||
              (type == StaffReportType.comprehensive && !single)
          ? parts.attendance
          : null,
      employeeAttendanceReport:
          type == StaffReportType.attendance && single
              ? parts.employeeAttendance
              : null,
      departureReport:
          type == StaffReportType.departure ? parts.departure : null,
      advancesReport: type == StaffReportType.advances ? parts.advances : null,
      permissionsReport:
          type == StaffReportType.permissions ? parts.permissions : null,
      rewardsReport: type == StaffReportType.rewards ? parts.rewards : null,
      penaltiesReport: type == StaffReportType.penalties ? parts.penalties : null,
    );
  }

  Future<_ReportParts> _buildParts({
    required DateTime fromDay,
    required DateTime toDay,
    required List<Staff> staff,
    required Staff? employee,
    required StaffReportAccess access,
    required bool includeEntries,
  }) async {
    final single = employee != null;
    final allowedIds = staff.map((member) => member.staffId).toSet();

    EmployeeAttendanceReport? employeeAttendance;
    GeneralAttendanceReport generalAttendance;
    if (single) {
      employeeAttendance = await _attendanceService.generateEmployeeReport(
        staffId: employee.staffId,
        from: fromDay,
        to: toDay,
      );
      if (employeeAttendance == null) throw StateError('Employee not found');
      final base = await _attendanceService.generateGeneralReport(
        from: fromDay,
        to: toDay,
        activeOnly: false,
      );
      final rows =
          base.employees
              .where((row) => row.staffId == employee.staffId)
              .toList();
      generalAttendance = GeneralAttendanceReport(
        fromDate: base.fromDate,
        toDate: base.toDate,
        departmentFilter: base.departmentFilter,
        statusFilter: base.statusFilter,
        generatedAt: base.generatedAt,
        analytics: _analyticsFromSummaries(rows, 1),
        employees: rows,
      );
    } else {
      final onlyActive = true;
      generalAttendance = await _attendanceService.generateGeneralReport(
        from: fromDay,
        to: toDay,
        activeOnly: onlyActive,
      );
      generalAttendance = _restrictGeneralReport(generalAttendance, allowedIds);
    }

    final records = await _dao.getAttendanceByDateRange(fromDay, toDay);
    final relevantRecords =
        records.where((record) => allowedIds.contains(record.staffId)).toList();
    final settings = <String, String>{
      for (final row in await _db.select(_db.attendanceSettings).get())
        row.settingKey: row.settingValue,
    };

    final payrollReport = access.canViewSalaries
        ? await _buildPayrollReport(
            fromDay: fromDay,
            toDay: toDay,
            staff: staff,
            rows: await _dao.getPayrollsByDateRange(fromDay, toDay),
          )
        : null;

    final advanceRows = single
        ? (await _dao.getAllAdvances())
            .where((row) => row.staffId == employee.staffId)
            .toList()
        : (await _dao.getAdvancesByDateRange(fromDay, toDay))
            .where((row) => allowedIds.contains(row.staffId))
            .toList();
    final advancesReport = _buildAdvancesReport(
      fromDay: fromDay,
      toDay: toDay,
      staff: staff,
      rows: advanceRows,
    );

    final permissionReport = _buildPermissionsReport(
      fromDay: fromDay,
      toDay: toDay,
      staff: staff,
      records: relevantRecords,
    );

    final departureReport = _buildDepartureReport(
      fromDay: fromDay,
      toDay: toDay,
      staff: staff,
      records: relevantRecords,
      settings: settings,
      includeEntries: includeEntries,
    );

    final vacations =
        (await _dao.getVacationsByDateRange(fromDay, toDay))
            .where((row) => allowedIds.contains(row.staffId))
            .toList();
    final vacationSummaries = _buildVacationSummaries(staff, vacations);

    final activeRewardsPenalties =
        (await _dao.getActiveRewardsPenaltiesByDateRange(fromDay, toDay))
            .where((row) => allowedIds.contains(row.staffId))
            .toList();
    final rewardRows = activeRewardsPenalties
        .where((row) => row.type == 'reward' || row.category == 'allowance')
        .toList();
    final penaltyRows = activeRewardsPenalties
        .where((row) => row.type == 'penalty' && row.category != 'allowance')
        .toList();
    final rewardsReport = _buildRewardsPenaltiesReport(
      kind: 'reward',
      fromDay: fromDay,
      toDay: toDay,
      staff: staff,
      rows: rewardRows,
    );
    final penaltiesReport = _buildRewardsPenaltiesReport(
      kind: 'penalty',
      fromDay: fromDay,
      toDay: toDay,
      staff: staff,
      rows: penaltyRows,
    );

    final timeline = _buildTimeline(
      staff: staff,
      records: relevantRecords,
      advances: advanceRows,
      payroll: payrollReport,
      vacations: vacations,
      rewardsPenalties: activeRewardsPenalties,
      salaryRestricted: !access.canViewSalaries,
      settings: settings,
    );

    return _ReportParts(
      attendance: generalAttendance,
      employeeAttendance: employeeAttendance,
      departure: departureReport,
      advances: advancesReport,
      permissions: permissionReport,
      rewards: rewardsReport,
      penalties: penaltiesReport,
      payroll: payrollReport,
      vacations: vacations,
      vacationSummaries: vacationSummaries,
      timeline: timeline,
    );
  }

  List<Staff> _filterStaff(List<Staff> source, StaffReportFilter filter) {
    final department = _normalizedFilter(filter.department);
    final position = _normalizedFilter(filter.position);
    final employeeStatus = _normalizedFilter(filter.employeeStatus);
    final search = _normalizedFilter(filter.searchQuery);
    final allowed = source.where((member) {
      if (member.status.toLowerCase() == 'deleted') return false;
      if (department != null &&
          (member.department ?? '').trim().toLowerCase() != department) {
        return false;
      }
      if (position != null && member.position.trim().toLowerCase() != position) {
        return false;
      }
      if (employeeStatus != null &&
          member.status.trim().toLowerCase() != employeeStatus) {
        return false;
      }
      if (search != null) {
        final haystack = [
          member.name,
          member.staffId,
          member.department ?? '',
          member.position,
        ].join(' ').toLowerCase();
        if (!haystack.contains(search)) return false;
      }
      return true;
    }).toList();

    final sortBy = (filter.sortBy ?? 'staffId').trim().toLowerCase();
    int compare(Staff a, Staff b) {
      final result = switch (sortBy) {
        'name' => a.name.toLowerCase().compareTo(b.name.toLowerCase()),
        'department' => (a.department ?? '').toLowerCase().compareTo(
          (b.department ?? '').toLowerCase(),
        ),
        'position' => a.position.toLowerCase().compareTo(b.position.toLowerCase()),
        'status' => a.status.toLowerCase().compareTo(b.status.toLowerCase()),
        'isactive' => a.isActive.toString().compareTo(b.isActive.toString()),
        _ => a.staffId.compareTo(b.staffId),
      };
      return result == 0 ? a.staffId.compareTo(b.staffId) : result;
    }

    allowed.sort((a, b) {
      final result = compare(a, b);
      return filter.sortAscending ? result : -result;
    });
    return allowed;
  }

  GeneralAttendanceReport _restrictGeneralReport(
    GeneralAttendanceReport report,
    Set<String> allowedIds,
  ) {
    if (report.employees.every((row) => allowedIds.contains(row.staffId)) &&
        report.employees.length == allowedIds.length) {
      return report;
    }
    final rows =
        report.employees
            .where((row) => allowedIds.contains(row.staffId))
            .toList();
    return GeneralAttendanceReport(
      fromDate: report.fromDate,
      toDate: report.toDate,
      departmentFilter: report.departmentFilter,
      statusFilter: report.statusFilter,
      generatedAt: report.generatedAt,
      analytics: _analyticsFromSummaries(rows, rows.length),
      employees: rows,
    );
  }

  AttendanceAnalytics _analyticsFromSummaries(
    List<EmployeeAttendanceSummary> summaries,
    int totalActiveStaff,
  ) {
    var recorded = 0;
    var present = 0;
    var late = 0;
    var absent = 0;
    var leave = 0;
    var excused = 0;
    var hours = 0.0;
    var overtime = 0.0;
    var lateMinutes = 0;
    var rateSum = 0.0;
    for (final row in summaries) {
      recorded += row.recordedDays;
      present += row.presentDays;
      late += row.lateDays;
      absent += row.absentDays;
      leave += row.leaveDays;
      excused += row.excusedDays;
      hours += row.totalWorkingHours;
      overtime += row.totalOvertimeHours;
      lateMinutes += row.totalLateMinutes;
      rateSum += row.attendanceRatePercent;
    }
    final compliant = summaries.toList()..sort((a, b) {
      final byRate = b.attendanceRatePercent.compareTo(a.attendanceRatePercent);
      if (byRate != 0) return byRate;
      return a.staffId.compareTo(b.staffId);
    });
    final mostLate =
        summaries.where((row) => row.totalLateMinutes > 0).toList()..sort((
      a,
      b,
    ) {
      final byMinutes = b.totalLateMinutes.compareTo(a.totalLateMinutes);
      return byMinutes != 0 ? byMinutes : a.staffId.compareTo(b.staffId);
    });
    final mostAbsent =
        summaries.where((row) => row.absentDays > 0).toList()..sort((a, b) {
      final byAbsent = b.absentDays.compareTo(a.absentDays);
      return byAbsent != 0 ? byAbsent : a.staffId.compareTo(b.staffId);
    });
    AttendanceRankingItem item(
      EmployeeAttendanceSummary row,
      double value,
    ) => AttendanceRankingItem(
      staffId: row.staffId,
      staffName: row.staffName,
      department: row.department,
      value: value,
    );
    return AttendanceAnalytics(
      totalActiveStaff: totalActiveStaff,
      totalRecordedDays: recorded,
      totalPresentDays: present,
      totalLateDays: late,
      totalAbsentDays: absent,
      totalLeaveDays: leave,
      totalExcusedDays: excused,
      totalWorkingHours: _round2(hours),
      totalOvertimeHours: _round2(overtime),
      totalLateMinutes: lateMinutes,
      averageAttendanceRatePercent:
          summaries.isEmpty ? 0.0 : _round1(rateSum / summaries.length),
      topCompliantEmployees:
          compliant
              .take(5)
              .map((row) => item(row, row.attendanceRatePercent))
              .toList(),
      mostLateEmployees:
          mostLate
              .take(5)
              .map((row) => item(row, row.totalLateMinutes.toDouble()))
              .toList(),
      mostAbsentEmployees:
          mostAbsent
              .take(5)
              .map((row) => item(row, row.absentDays.toDouble()))
              .toList(),
    );
  }

  DepartureReport _buildDepartureReport({
    required DateTime fromDay,
    required DateTime toDay,
    required List<Staff> staff,
    required List<Attendance> records,
    required Map<String, String> settings,
    required bool includeEntries,
  }) {
    final defaultStart = _parseTime(settings['default_work_start'], 9 * 60);
    final defaultEnd = _parseTime(settings['default_work_end'], 17 * 60);
    final restEnabled =
        (settings['rest_break_enabled'] ?? 'false').toLowerCase() == 'true';
    final restStart = _parseTime(settings['rest_break_start'], 13 * 60);
    final restEnd = _parseTime(settings['rest_break_end'], 14 * 60);
    final byStaff = <String, List<Attendance>>{};
    for (final record in records) {
      byStaff.putIfAbsent(record.staffId, () => []).add(record);
    }

    final summaries = <EmployeeDepartureSummary>[];
    final entries = <DepartureDayEntry>[];
    for (final member in staff) {
      final shift = _shiftFor(member, defaultStart, defaultEnd);
      final shiftStart = shift.$1;
      final shiftEnd = shift.$2;
      var recorded = 0;
      var missing = 0;
      var earlyDays = 0;
      var earlyMinutes = 0;
      var hours = 0.0;
      final checkOutMinutes = <int>[];

      for (final record in byStaff[member.staffId] ?? const <Attendance>[]) {
        final checkOut = record.checkOutTime;
        final isMissingCheckOut =
            record.checkInTime != null &&
            checkOut == null &&
            record.status != 'absent' &&
            record.status != 'leave';
        if (isMissingCheckOut) {
          missing++;
        } else if (checkOut != null) {
          recorded++;
          checkOutMinutes.add(checkOut.hour * 60 + checkOut.minute);
        }
        var effectiveCheckOut = checkOut == null
            ? 0
            : checkOut.hour * 60 + checkOut.minute;
        var effectiveShiftEnd = shiftEnd;
        if (effectiveShiftEnd <= shiftStart &&
            checkOut != null &&
            effectiveCheckOut < shiftStart) {
          effectiveShiftEnd += 1440;
          effectiveCheckOut += 1440;
        }
        final fullyExcused =
            record.excused &&
            record.status == 'excused' &&
            record.permissionHours == 0 &&
            record.excusedHours == 0;
        var early = 0;
        if (!fullyExcused && checkOut != null && effectiveCheckOut < effectiveShiftEnd) {
          var gross = effectiveShiftEnd - effectiveCheckOut;
          if (restEnabled) {
            gross -= AttendanceDeductionRules.calculateWindowOverlap(
              windowAStart: effectiveCheckOut,
              windowAEnd: effectiveShiftEnd,
              windowBStart: restStart,
              windowBEnd: restEnd,
            );
          }
          early = gross > 0 ? gross : 0;
        }
        if (early > 0) {
          earlyDays++;
          earlyMinutes += early;
        }
        final worked = _actualWorkingHours(record, shiftStart, effectiveShiftEnd);
        hours += worked;
        if (includeEntries) {
          entries.add(
            DepartureDayEntry(
              date: _formatDay(record.date),
              checkInTime: record.checkInTime,
              checkOutTime: record.checkOutTime,
              scheduledEnd: _formatTime(shiftEnd),
              status: record.status,
              earlyDepartureMinutes: early,
              actualWorkingHours: worked,
              missingCheckOut: isMissingCheckOut,
              excused: record.excused,
              notes: record.notes,
            ),
          );
        }
      }
      checkOutMinutes.sort();
      summaries.add(
        EmployeeDepartureSummary(
          staffId: member.staffId,
          staffName: member.name,
          department: member.department,
          position: member.position,
          recordedCheckoutDays: recorded,
          missingCheckoutDays: missing,
          earlyDepartureDays: earlyDays,
          totalEarlyDepartureMinutes: earlyMinutes,
          totalActualWorkingHours: _round2(hours),
          averageWorkingHours: recorded + missing == 0
              ? 0.0
              : _round2(hours / (recorded + missing)),
          averageCheckOutTime: checkOutMinutes.isEmpty
              ? null
              : _formatTime(
                  checkOutMinutes.reduce((a, b) => a + b) ~/
                      checkOutMinutes.length,
                ),
          earliestCheckOutTime: checkOutMinutes.isEmpty
              ? null
              : _formatTime(checkOutMinutes.first),
        ),
      );
    }
    final recorded = summaries.fold<int>(0, (sum, row) => sum + row.recordedCheckoutDays);
    final missing = summaries.fold<int>(0, (sum, row) => sum + row.missingCheckoutDays);
    final earlyDays = summaries.fold<int>(0, (sum, row) => sum + row.earlyDepartureDays);
    final earlyMinutes = summaries.fold<int>(
      0,
      (sum, row) => sum + row.totalEarlyDepartureMinutes,
    );
    final totalHours = _round2(
      summaries.fold<double>(0, (sum, row) => sum + row.totalActualWorkingHours),
    );
    return DepartureReport(
      fromDate: _formatDay(fromDay),
      toDate: _formatDay(toDay),
      generatedAt: DateTime.now(),
      totals: DepartureReportTotals(
        employeesCount: summaries.length,
        recordedCheckoutDays: recorded,
        missingCheckoutDays: missing,
        earlyDepartureDays: earlyDays,
        totalEarlyDepartureMinutes: earlyMinutes,
        totalActualWorkingHours: totalHours,
        averageWorkingHours: summaries.isEmpty
            ? 0.0
            : _round2(totalHours / summaries.length),
      ),
      employees: summaries,
      entries: entries,
    );
  }

  Future<PayrollReport> _buildPayrollReport({
    required DateTime fromDay,
    required DateTime toDay,
    required List<Staff> staff,
    required List<Payroll> rows,
  }) async {
    final members = {for (final member in staff) member.staffId: member};
    final slips = <PayrollSlipEntry>[];
    for (final row in rows) {
      final member = members[row.staffId];
      if (member == null) continue;
      final rewards = _round2(
        row.bonus + row.commission + row.incentives + row.rewardsTotal,
      );
      final gross = _round2(
        row.basicSalary + row.allowances + row.overtimePay + rewards,
      );
      slips.add(
        PayrollSlipEntry(
          id: row.id,
          staffId: row.staffId,
          staffName: member.name,
          department: member.department,
          position: member.position,
          payrollPeriod: row.payrollPeriod,
          periodStart: _formatDay(row.periodStart),
          periodEnd: _formatDay(row.periodEnd),
          basicSalary: _round2(row.basicSalary),
          allowances: _round2(row.allowances),
          overtimePay: _round2(row.overtimePay),
          rewardsAndBonuses: rewards,
          grossEarnings: gross,
          advances: _round2(row.advances),
          lateDeduction: _round2(row.lateDeduction),
          permissionDeduction: _round2(row.permissionDeduction),
          penaltiesTotal: _round2(row.penaltiesTotal),
          taxesAndInsurance: _round2(row.taxes + row.insurance),
          otherDeductions: _round2(row.otherDeductions),
          totalDeductions: _round2(row.deductions),
          netSalary: _round2(row.netSalary),
          status: row.status,
          paymentDate: row.paymentDate == null
              ? null
              : _formatDay(row.paymentDate!),
          paymentMethod: row.paymentMethod,
        ),
      );
    }

    final summaries = <EmployeePayrollSummary>[];
    for (final member in staff) {
      final own = slips.where((slip) => slip.staffId == member.staffId).toList();
      if (own.isEmpty) continue;
      double sum(double Function(PayrollSlipEntry) pick) =>
          _round2(own.fold<double>(0, (value, slip) => value + pick(slip)));
      final paid = own.where((slip) => slip.status == 'paid').toList();
      double paidSum(double Function(PayrollSlipEntry) pick) =>
          _round2(paid.fold<double>(0, (value, slip) => value + pick(slip)));
      final net = sum((slip) => slip.netSalary);
      final paidNet = paidSum((slip) => slip.netSalary);
      summaries.add(
        EmployeePayrollSummary(
          staffId: member.staffId,
          staffName: member.name,
          department: member.department,
          position: member.position,
          slipsCount: own.length,
          basicSalary: sum((slip) => slip.basicSalary),
          allowances: sum((slip) => slip.allowances),
          overtimePay: sum((slip) => slip.overtimePay),
          rewardsAndBonuses: sum((slip) => slip.rewardsAndBonuses),
          grossEarnings: sum((slip) => slip.grossEarnings),
          advances: sum((slip) => slip.advances),
          lateDeduction: sum((slip) => slip.lateDeduction),
          permissionDeduction: sum((slip) => slip.permissionDeduction),
          penaltiesTotal: sum((slip) => slip.penaltiesTotal),
          taxesAndInsurance: sum((slip) => slip.taxesAndInsurance),
          otherDeductions: sum((slip) => slip.otherDeductions),
          totalDeductions: sum((slip) => slip.totalDeductions),
          netSalary: net,
          paidNetTotal: paidNet,
          unpaidNetTotal: _round2(net - paidNet),
        ),
      );
    }

    double total(double Function(EmployeePayrollSummary) pick) =>
        _round2(summaries.fold<double>(0, (value, row) => value + pick(row)));
    return PayrollReport(
      fromDate: _formatDay(fromDay),
      toDate: _formatDay(toDay),
      generatedAt: DateTime.now(),
      totals: PayrollReportTotals(
        employeesCount: summaries.length,
        slipsCount: slips.length,
        basicSalary: total((row) => row.basicSalary),
        allowances: total((row) => row.allowances),
        overtimePay: total((row) => row.overtimePay),
        rewardsAndBonuses: total((row) => row.rewardsAndBonuses),
        grossEarnings: total((row) => row.grossEarnings),
        advances: total((row) => row.advances),
        lateDeduction: total((row) => row.lateDeduction),
        permissionDeduction: total((row) => row.permissionDeduction),
        penaltiesTotal: total((row) => row.penaltiesTotal),
        taxesAndInsurance: total((row) => row.taxesAndInsurance),
        otherDeductions: total((row) => row.otherDeductions),
        totalDeductions: total((row) => row.totalDeductions),
        netSalary: total((row) => row.netSalary),
        paidNetTotal: total((row) => row.paidNetTotal),
        unpaidNetTotal: total((row) => row.unpaidNetTotal),
      ),
      employees: summaries,
      slips: slips,
    );
  }

  AdvancesReport _buildAdvancesReport({
    required DateTime fromDay,
    required DateTime toDay,
    required List<Staff> staff,
    required List<StaffAdvance> rows,
  }) {
    final members = {for (final member in staff) member.staffId: member};
    final entries = <AdvanceReportEntry>[];
    for (final row in rows) {
      final member = members[row.staffId];
      if (member == null) continue;
      final amount = _round2(row.amount);
      final paid = _round2(_safeDouble(row.paidAmount).clamp(0.0, amount));
      final remaining = _round2(amount - paid);
      final months = row.installmentMonths;
      final monthly = row.monthlyDeduction;
      final schedule = months != null && months > 1 && monthly != null
          ? '$months شهر × ${_formatNumber(monthly)} (بدء ${row.deductOnPeriod ?? 'غير محدد'})'
          : (row.deductOnPeriod ?? 'لا يوجد جدول تقسيط');
      entries.add(
        AdvanceReportEntry(
          id: row.id,
          staffId: row.staffId,
          staffName: member.name,
          department: member.department,
          position: member.position,
          amount: amount,
          paidAmount: paid,
          remainingAmount: remaining,
          status: row.status,
          requestDate: _formatDay(row.requestDate),
          paymentDate: row.paymentDate == null
              ? null
              : _formatDay(row.paymentDate!),
          deductOnPeriod: row.deductOnPeriod,
          installmentMonths: months,
          monthlyDeduction: monthly == null ? null : _round2(monthly),
          reason: row.reason,
          paymentMethod: row.paymentMethod,
          scheduleSummary: schedule,
        ),
      );
    }

    final summaries = <EmployeeAdvancesSummary>[];
    for (final member in staff) {
      final own = entries.where((entry) => entry.staffId == member.staffId).toList();
      if (own.isEmpty) continue;
      final disbursed = _round2(
        own
            .where(
              (entry) =>
                  entry.status == 'approved' || entry.status == 'paid',
            )
            .fold<double>(0, (value, entry) => value + entry.amount),
      );
      final pending = _round2(
        own
            .where((entry) => entry.status == 'pending')
            .fold<double>(0, (value, entry) => value + entry.amount),
      );
      final repaid = _round2(
        own
            .where(
              (entry) =>
                  entry.status == 'approved' || entry.status == 'paid',
            )
            .fold<double>(0, (value, entry) => value + entry.paidAmount),
      );
      final periods =
          own
              .where(
                (entry) =>
                    (entry.status == 'approved' || entry.status == 'paid') &&
                    entry.remainingAmount > 0 &&
                    entry.installmentMonths != null &&
                    entry.installmentMonths! > 1 &&
                    entry.deductOnPeriod != null,
              )
              .map((entry) => entry.deductOnPeriod!)
              .toList()
            ..sort();
      summaries.add(
        EmployeeAdvancesSummary(
          staffId: member.staffId,
          staffName: member.name,
          department: member.department,
          position: member.position,
          advancesCount: own.length,
          disbursedTotal: disbursed,
          pendingTotal: pending,
          rejectedCount: own.where((entry) => entry.status == 'rejected').length,
          repaidTotal: repaid,
          remainingTotal: _round2(disbursed - repaid),
          activeInstallmentsCount:
              own
                  .where(
                    (entry) =>
                        (entry.status == 'approved' || entry.status == 'paid') &&
                        entry.remainingAmount > 0 &&
                        entry.installmentMonths != null &&
                        entry.installmentMonths! > 1,
                  )
                  .length,
          nextDeductionPeriod: periods.isEmpty ? null : periods.first,
        ),
      );
    }

    double total(double Function(EmployeeAdvancesSummary) pick) =>
        _round2(summaries.fold<double>(0, (value, row) => value + pick(row)));
    int count(int Function(EmployeeAdvancesSummary) pick) =>
        summaries.fold<int>(0, (value, row) => value + pick(row));
    return AdvancesReport(
      fromDate: _formatDay(fromDay),
      toDate: _formatDay(toDay),
      generatedAt: DateTime.now(),
      totals: AdvancesReportTotals(
        employeesCount: summaries.length,
        advancesCount: entries.length,
        disbursedTotal: total((row) => row.disbursedTotal),
        pendingTotal: total((row) => row.pendingTotal),
        rejectedCount: count((row) => row.rejectedCount),
        repaidTotal: total((row) => row.repaidTotal),
        remainingTotal: total((row) => row.remainingTotal),
        activeInstallmentsCount: count((row) => row.activeInstallmentsCount),
      ),
      employees: summaries,
      entries: entries,
    );
  }

  PermissionsReport _buildPermissionsReport({
    required DateTime fromDay,
    required DateTime toDay,
    required List<Staff> staff,
    required List<Attendance> records,
  }) {
    final members = {for (final member in staff) member.staffId: member};
    final entries = <PermissionReportEntry>[];
    for (final record in records) {
      final member = members[record.staffId];
      if (member == null) continue;
      final type = _permissionType(record);
      if (type == null) continue;
      entries.add(
        PermissionReportEntry(
          attendanceId: record.id,
          staffId: record.staffId,
          staffName: member.name,
          department: member.department,
          position: member.position,
          date: _formatDay(record.date),
          permissionType: type,
          permissionTypeLabel: _permissionLabel(type),
          durationHours: _permissionDurationHours(record, type),
          excusedHours: _round2(record.excusedHours),
          status: record.status,
          approvalStatus: record.approvedBy != null &&
                  record.approvedBy!.trim().isNotEmpty
              ? 'approved'
              : 'recorded',
          approvedBy: record.approvedBy,
          notes: record.notes,
        ),
      );
    }

    final summaries = <EmployeePermissionsSummary>[];
    for (final member in staff) {
      final own = entries.where((entry) => entry.staffId == member.staffId).toList();
      if (own.isEmpty) continue;
      summaries.add(
        EmployeePermissionsSummary(
          staffId: member.staffId,
          staffName: member.name,
          department: member.department,
          position: member.position,
          totalCount: own.length,
          fullDayCount: own.where((entry) => entry.permissionType == 'full_day_excuse').length,
          partialCount: own.where((entry) => entry.permissionType == 'partial_permission').length,
          lateExcuseCount: own.where((entry) => entry.permissionType == 'excused_late').length,
          totalPermissionHours: _round2(
            own.fold<double>(0, (value, entry) => value + entry.durationHours),
          ),
          totalExcusedHours: _round2(
            own.fold<double>(0, (value, entry) => value + entry.excusedHours),
          ),
          approvedCount: own.where((entry) => entry.approvalStatus == 'approved').length,
        ),
      );
    }

    double totalHours(double Function(EmployeePermissionsSummary) pick) =>
        _round2(summaries.fold<double>(0, (value, row) => value + pick(row)));
    int count(int Function(EmployeePermissionsSummary) pick) =>
        summaries.fold<int>(0, (value, row) => value + pick(row));
    return PermissionsReport(
      fromDate: _formatDay(fromDay),
      toDate: _formatDay(toDay),
      generatedAt: DateTime.now(),
      totals: PermissionsReportTotals(
        employeesCount: summaries.length,
        totalCount: count((row) => row.totalCount),
        fullDayCount: count((row) => row.fullDayCount),
        partialCount: count((row) => row.partialCount),
        lateExcuseCount: count((row) => row.lateExcuseCount),
        totalPermissionHours: totalHours((row) => row.totalPermissionHours),
        totalExcusedHours: totalHours((row) => row.totalExcusedHours),
        approvedCount: count((row) => row.approvedCount),
      ),
      employees: summaries,
      entries: entries,
    );
  }

  RewardsPenaltiesReport _buildRewardsPenaltiesReport({
    required String kind,
    required DateTime fromDay,
    required DateTime toDay,
    required List<Staff> staff,
    required List<RewardPenalty> rows,
  }) {
    final members = {for (final member in staff) member.staffId: member};
    final entries = <RewardPenaltyReportEntry>[];
    for (final row in rows) {
      final member = members[row.staffId];
      if (member == null) continue;
      final amount = _round2(_safeDouble(row.amount));
      entries.add(
        RewardPenaltyReportEntry(
          id: row.id,
          staffId: row.staffId,
          staffName: member.name,
          department: member.department,
          position: member.position,
          type: row.type,
          category: row.category,
          categoryLabel: _rewardCategoryLabel(row.category),
          title: row.title,
          description: row.description,
          amount: amount,
          effectiveDate: _formatDay(row.effectiveDate),
          issuedBy: row.issuedBy,
          status: row.status,
          notes: row.notes,
        ),
      );
    }

    final summaries = <EmployeeRewardsPenaltiesSummary>[];
    for (final member in staff) {
      final own = entries.where((e) => e.staffId == member.staffId).toList();
      if (own.isEmpty) continue;
      final dates = own.map((e) => e.effectiveDate).toList()..sort();
      summaries.add(
        EmployeeRewardsPenaltiesSummary(
          staffId: member.staffId,
          staffName: member.name,
          department: member.department,
          position: member.position,
          count: own.length,
          totalAmount: _round2(
            own.fold<double>(0, (sum, entry) => sum + entry.amount),
          ),
          latestDate: dates.isEmpty ? null : dates.last,
        ),
      );
    }

    final totalAmount = _round2(
      summaries.fold<double>(0, (sum, row) => sum + row.totalAmount),
    );
    return RewardsPenaltiesReport(
      kind: kind,
      fromDate: _formatDay(fromDay),
      toDate: _formatDay(toDay),
      generatedAt: DateTime.now(),
      totals: RewardsPenaltiesReportTotals(
        employeesCount: summaries.length,
        entriesCount: entries.length,
        totalAmount: totalAmount,
      ),
      employees: summaries,
      entries: entries,
    );
  }

  String _rewardCategoryLabel(String category) => switch (category.trim().toLowerCase()) {
    'bonus' => 'مكافأة / إضافي',
    'allowance' => 'بدل',
    'performance' => 'مكافأة أداء',
    'attendance' => 'حضور / انتظام',
    'penalty' => 'خصم / جزاء',
    'damage' => 'تلف / كسر',
    'behavior' => 'سلوك / مخالفة',
    _ => category,
  };

  Map<String, EmployeeVacationSummary> _buildVacationSummaries(
    List<Staff> staff,
    List<Vacation> vacations,
  ) {
    final result = <String, EmployeeVacationSummary>{};
    for (final member in staff) {
      final own = vacations.where((row) => row.staffId == member.staffId).toList();
      result[member.staffId] = EmployeeVacationSummary(
        staffId: member.staffId,
        requestsCount: own.length,
        approvedCount: own.where((row) => row.status == 'approved').length,
        approvedDays: own
            .where((row) => row.status == 'approved')
            .fold<int>(0, (value, row) => value + row.totalDays),
        pendingCount: own.where((row) => row.status == 'pending').length,
      );
    }
    return result;
  }

  List<ComprehensiveEmployeeRow> _buildComprehensiveRows({
    required List<Staff> staff,
    required GeneralAttendanceReport attendance,
    required DepartureReport departure,
    required AdvancesReport advances,
    required PermissionsReport permissions,
    required Map<String, EmployeeVacationSummary> vacations,
    required PayrollReport? payroll,
    required bool salaryRestricted,
  }) {
    final attendanceById = {
      for (final row in attendance.employees) row.staffId: row,
    };
    final departureById = {
      for (final row in departure.employees) row.staffId: row,
    };
    final advancesById = {for (final row in advances.employees) row.staffId: row};
    final permissionsById = {
      for (final row in permissions.employees) row.staffId: row,
    };
    final payrollById = {
      for (final row in payroll?.employees ?? const <EmployeePayrollSummary>[])
        row.staffId: row,
    };
    final rows = <ComprehensiveEmployeeRow>[];
    for (final member in staff) {
      final att = attendanceById[member.staffId];
      final dep = departureById[member.staffId];
      final adv = advancesById[member.staffId];
      final per = permissionsById[member.staffId];
      final pay = payrollById[member.staffId];
      final vacation = vacations[member.staffId];
      rows.add(
        ComprehensiveEmployeeRow(
          staffId: member.staffId,
          staffName: member.name,
          department: member.department,
          position: member.position,
          status: member.status,
          attendanceRatePercent: att?.attendanceRatePercent ?? 0.0,
          presentDays: att?.presentDays ?? 0,
          absentDays: att?.absentDays ?? 0,
          lateDays: att?.lateDays ?? 0,
          totalWorkingHours: att?.totalWorkingHours ?? 0.0,
          earlyDepartureDays: dep?.earlyDepartureDays ?? 0,
          totalEarlyDepartureMinutes: dep?.totalEarlyDepartureMinutes ?? 0,
          permissionsCount: per?.totalCount ?? 0,
          totalPermissionHours: per?.totalPermissionHours ?? 0.0,
          advancesDisbursed: adv?.disbursedTotal ?? 0.0,
          advancesRemaining: adv?.remainingTotal ?? 0.0,
          vacationsApprovedDays: vacation?.approvedDays ?? 0,
          netSalary: salaryRestricted ? null : pay?.netSalary ?? 0.0,
          grossEarnings: salaryRestricted ? null : pay?.grossEarnings ?? 0.0,
          totalDeductions: salaryRestricted ? null : pay?.totalDeductions ?? 0.0,
        ),
      );
    }
    return rows;
  }

  Map<String, dynamic> _comprehensiveTotals(
    List<Staff> staff,
    _ReportParts parts,
    PayrollReport? payroll,
    bool salaryRestricted,
  ) {
    final rows = _buildComprehensiveRows(
      staff: staff,
      attendance: parts.attendance,
      departure: parts.departure,
      advances: parts.advances,
      permissions: parts.permissions,
      vacations: parts.vacationSummaries,
      payroll: payroll,
      salaryRestricted: salaryRestricted,
    );
    double sum(double? Function(ComprehensiveEmployeeRow) pick) => _round2(
      rows.fold<double>(0, (value, row) => value + (pick(row) ?? 0.0)),
    );
    int count(int Function(ComprehensiveEmployeeRow) pick) =>
        rows.fold<int>(0, (value, row) => value + pick(row));
    final totals = <String, dynamic>{
      'employeesCount': rows.length,
      'presentDays': count((row) => row.presentDays),
      'absentDays': count((row) => row.absentDays),
      'lateDays': count((row) => row.lateDays),
      'totalWorkingHours': sum((row) => row.totalWorkingHours),
      'earlyDepartureDays': count((row) => row.earlyDepartureDays),
      'totalEarlyDepartureMinutes': count((row) => row.totalEarlyDepartureMinutes),
      'permissionsCount': count((row) => row.permissionsCount),
      'totalPermissionHours': sum((row) => row.totalPermissionHours),
      'advancesDisbursed': sum((row) => row.advancesDisbursed),
      'advancesRemaining': sum((row) => row.advancesRemaining),
      'vacationsApprovedDays': count((row) => row.vacationsApprovedDays),
      'averageAttendanceRatePercent': rows.isEmpty
          ? 0.0
          : _round1(
              rows.fold<double>(
                    0,
                    (value, row) => value + row.attendanceRatePercent,
                  ) /
                  rows.length,
            ),
    };
    if (!salaryRestricted) {
      totals['netSalary'] = sum((row) => row.netSalary);
      totals['grossEarnings'] = sum((row) => row.grossEarnings);
      totals['totalDeductions'] = sum((row) => row.totalDeductions);
    }
    return totals;
  }

  List<StaffMovementEvent> _buildTimeline({
    required List<Staff> staff,
    required List<Attendance> records,
    required List<StaffAdvance> advances,
    required PayrollReport? payroll,
    required List<Vacation> vacations,
    required List<RewardPenalty> rewardsPenalties,
    required bool salaryRestricted,
    required Map<String, String> settings,
  }) {
    final members = {for (final member in staff) member.staffId: member};
    final events = <StaffMovementEvent>[];
    final defaultStart = _parseTime(settings['default_work_start'], 9 * 60);
    final defaultEnd = _parseTime(settings['default_work_end'], 17 * 60);

    for (final record in records) {
      if (!members.containsKey(record.staffId)) continue;
      final member = members[record.staffId]!;
      final checkIn = record.checkInTime;
      if (checkIn != null) {
        events.add(
          StaffMovementEvent(
            timestamp: checkIn,
            category: 'attendance',
            title: 'تسجيل حضور',
            subtitle: '${member.name} — ${record.status}',
            amountOrHours: _safeDouble(record.workingHours),
            status: record.status,
          ),
        );
      }
      final checkOut = record.checkOutTime;
      if (checkOut != null) {
        final shift = _shiftFor(member, defaultStart, defaultEnd);
        var end = shift.$2;
        var out = checkOut.hour * 60 + checkOut.minute;
        if (end <= shift.$1 && out < shift.$1) {
          end += 1440;
          out += 1440;
        }
        final early = out < end ? end - out : 0;
        events.add(
          StaffMovementEvent(
            timestamp: checkOut,
            category: early > 0 ? 'departure' : 'attendance',
            title: early > 0 ? 'انصراف مبكر' : 'تسجيل انصراف',
            subtitle: '${member.name} — ${_formatTime(shift.$2)}',
            amountOrHours: early.toDouble(),
            status: record.status,
          ),
        );
      }
      final permissionType = _permissionType(record);
      if (permissionType != null) {
        events.add(
          StaffMovementEvent(
            timestamp: checkOut ?? record.date.add(const Duration(hours: 12)),
            category: 'permission',
            title: _permissionLabel(permissionType),
            subtitle: member.name,
            amountOrHours: _permissionDurationHours(record, permissionType),
            status: record.status,
          ),
        );
      }
    }

    for (final advance in advances) {
      final member = members[advance.staffId];
      if (member == null) continue;
      final when = advance.paymentDate ?? advance.requestDate;
      events.add(
        StaffMovementEvent(
          timestamp: when,
          category: 'advance',
          title: advance.paymentDate == null ? 'طلب سلفة' : 'صرف سلفة',
          subtitle: '${member.name} — ${advance.status}',
          amountOrHours: _round2(advance.amount),
          status: advance.status,
        ),
      );
    }

    if (!salaryRestricted && payroll != null) {
      for (final slip in payroll.slips) {
        events.add(
          StaffMovementEvent(
            timestamp: DateTime.tryParse(slip.periodEnd)?.toLocal() ??
                DateTime.fromMillisecondsSinceEpoch(0),
            category: 'payroll',
            title: 'كشف راتب ${slip.payrollPeriod}',
            subtitle: slip.staffName,
            amountOrHours: slip.netSalary,
            status: slip.status,
          ),
        );
      }
    }

    for (final vacation in vacations) {
      final member = members[vacation.staffId];
      if (member == null) continue;
      events.add(
        StaffMovementEvent(
          timestamp: vacation.startDate,
          category: 'vacation',
          title: 'إجازة ${vacation.vacationType}',
          subtitle: '${member.name} — ${vacation.totalDays} يوم',
          amountOrHours: vacation.totalDays.toDouble(),
          status: vacation.status,
        ),
      );
    }

    for (final item in rewardsPenalties) {
      final member = members[item.staffId];
      if (member == null) continue;
      final isPenalty = item.type == 'penalty' && item.category != 'allowance';
      events.add(
        StaffMovementEvent(
          timestamp: item.effectiveDate,
          category: isPenalty ? 'penalty' : 'reward',
          title: item.title,
          subtitle: '${member.name} — ${_rewardCategoryLabel(item.category)}',
          amountOrHours: _round2(_safeDouble(item.amount)),
          status: item.status,
        ),
      );
    }

    events.sort((a, b) {
      final byTime = b.timestamp.compareTo(a.timestamp);
      if (byTime != 0) return byTime;
      final byCategory = a.category.compareTo(b.category);
      if (byCategory != 0) return byCategory;
      return a.title.compareTo(b.title);
    });
    return events;
  }

  String? _permissionType(Attendance record) {
    final fullyExcused =
        record.excused &&
        record.status == 'excused' &&
        record.permissionHours == 0 &&
        record.excusedHours == 0;
    if (fullyExcused) return 'full_day_excuse';
    if (record.status == 'excused_late' ||
        (record.excused && record.lateMinutes > 0 && record.permissionHours == 0)) {
      return 'excused_late';
    }
    if (record.excused ||
        record.status == 'excused' ||
        record.excusedHours > 0 ||
        record.permissionHours > 0) {
      return 'partial_permission';
    }
    return null;
  }

  String _permissionLabel(String type) => switch (type) {
    'full_day_excuse' => 'إذن يوم كامل',
    'excused_late' => 'إذن تأخير',
    _ => 'إذن جزئي',
  };

  double _permissionDurationHours(Attendance record, String type) {
    if (type == 'full_day_excuse') return 8.0;
    if (type == 'excused_late') {
      return _round2(record.lateMinutes / 60.0);
    }
    final explicit = record.excusedHours > 0
        ? record.excusedHours
        : record.permissionHours;
    return _round2(explicit > 0 ? explicit : 0.0);
  }

  double _actualWorkingHours(
    Attendance record,
    int shiftStart,
    int effectiveShiftEnd,
  ) {
    final stored = record.workingHours;
    if (stored != null &&
        !stored.isNaN &&
        !stored.isInfinite &&
        stored >= 0) {
      return _round2(stored);
    }
    final checkIn = record.checkInTime;
    final checkOut = record.checkOutTime;
    if (checkIn == null || checkOut == null) return 0.0;
    var start = checkIn.hour * 60 + checkIn.minute;
    var end = checkOut.hour * 60 + checkOut.minute;
    if (end <= shiftStart && start >= shiftStart) end += 1440;
    if (end <= start) return 0.0;
    return _round2((end - start) / 60.0);
  }

  (int, int) _shiftFor(Staff staff, int defaultStart, int defaultEnd) {
    final useDefault = staff.useDefaultSchedule || staff.workScheduleEnd == null;
    final start = !useDefault && staff.workScheduleStart != null
        ? _parseTime(staff.workScheduleStart, defaultStart)
        : defaultStart;
    final end = !useDefault
        ? _parseTime(staff.workScheduleEnd, defaultEnd)
        : defaultEnd;
    return (start, end);
  }

  int _parseTime(String? raw, int fallback) {
    if (raw == null) return fallback;
    final parts = raw.trim().split(':');
    if (parts.isEmpty) return fallback;
    final hour = int.tryParse(parts[0]);
    final minute = parts.length > 1 ? int.tryParse(parts[1]) : 0;
    if (hour == null || minute == null) return fallback;
    if (hour < 0 || hour > 23 || minute < 0 || minute > 59) return fallback;
    return hour * 60 + minute;
  }

  String? _normalizedFilter(String? value) {
    if (value == null) return null;
    final trimmed = value.trim().toLowerCase();
    return trimmed.isEmpty || trimmed == 'all' || trimmed == 'الكل'
        ? null
        : trimmed;
  }

  DateTime _day(DateTime value) => DateTime(value.year, value.month, value.day);

  String _formatDay(DateTime day) =>
      '${day.year.toString().padLeft(4, '0')}-'
      '${day.month.toString().padLeft(2, '0')}-'
      '${day.day.toString().padLeft(2, '0')}';

  String _formatTime(int minutes) {
    final safe = minutes % 1440;
    return '${(safe ~/ 60).toString().padLeft(2, '0')}:'
        '${(safe % 60).toString().padLeft(2, '0')}';
  }

  String _formatNumber(double value) {
    final rounded = _round2(value);
    return rounded == rounded.roundToDouble()
        ? rounded.round().toString()
        : rounded.toString();
  }

  double _safeDouble(double? value) =>
      value == null || value.isNaN || value.isInfinite ? 0.0 : value;

  double _round2(double? value) {
    final safe = _safeDouble(value);
    return (safe * 100).round() / 100.0;
  }

  double _round1(double? value) {
    final safe = _safeDouble(value);
    return (safe * 10).round() / 10.0;
  }
}
