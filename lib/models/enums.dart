// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// enum StaffRole {
//   admin('Admin', 'admin'),
//   rm('RM', 'rm'),
//   receptionist('Receptionist', 'receptionist'),
//   incharge('Incharge', 'incharge'),
//   teamLeader('Team Leader', 'team_leader'),
//   consultant('Consultant', 'consultant'),
//   salesman('Salesman', 'salesman'),
//   helper('Helper', 'helper'),
//   assembler('Assembler', 'assembler'),
//   biller('Biller', 'biller'),
//   cashier('Cashier', 'cashier');
//
//   const StaffRole(this.label, this.key);
//   final String label;
//   final String key;
//
//   static StaffRole fromKey(String key) {
//     return StaffRole.values.firstWhere(
//       (r) => r.key == key || r.label.toLowerCase() == key.toLowerCase(),
//       orElse: () => StaffRole.salesman,
//     );
//   }
//
//   /// Roles eligible to receive per-bill/per-item incentives.
//   static const List<StaffRole> incentiveRoles = [
//     StaffRole.incharge,
//     StaffRole.consultant,
//     StaffRole.salesman,
//     StaffRole.helper,
//     StaffRole.assembler,
//     StaffRole.biller,
//     StaffRole.cashier,
//   ];
// }
//
// enum LeadStatus {
//   newLead('New', 'new'),
//   assigned('Assigned', 'assigned'),
//   inProgress('In Progress', 'in_progress'),
//   followUp('Follow-up', 'follow_up'),
//   converted('Converted', 'converted'),
//   lost('Lost', 'lost');
//
//   const LeadStatus(this.label, this.key);
//   final String label;
//   final String key;
//
//   static LeadStatus fromKey(String key) {
//     return LeadStatus.values.firstWhere(
//       (s) => s.key == key,
//       orElse: () => LeadStatus.newLead,
//     );
//   }
// }
//
// enum PaymentMode {
//   cash('Cash', 'cash'),
//   upi('UPI', 'upi'),
//   card('Card', 'card'),
//   bank('Bank Transfer', 'bank');
//
//   const PaymentMode(this.label, this.key);
//   final String label;
//   final String key;
//
//   static PaymentMode fromKey(String key) {
//     return PaymentMode.values.firstWhere(
//       (m) => m.key == key,
//       orElse: () => PaymentMode.cash,
//     );
//   }
// }
//
// enum BillStatus {
//   confirmed('Confirmed', 'confirmed'),
//   cancelled('Cancelled', 'cancelled'),
//   returned('Returned', 'returned');
//
//   const BillStatus(this.label, this.key);
//   final String label;
//   final String key;
//
//   static BillStatus fromKey(String key) {
//     return BillStatus.values.firstWhere(
//       (s) => s.key == key,
//       orElse: () => BillStatus.confirmed,
//     );
//   }
// }
//
// enum IncentiveCalcType {
//   percentageOfSales('Percentage of Taxable Value', 'percentage'),
//   fixedPerPiece('Fixed Amount per Piece', 'fixed_per_piece'),
//   fixedPerBill('Fixed Amount per Bill', 'fixed_per_bill');
//
//   const IncentiveCalcType(this.label, this.key);
//   final String label;
//   final String key;
//
//   static IncentiveCalcType fromKey(String key) {
//     return IncentiveCalcType.values.firstWhere(
//       (t) => t.key == key,
//       orElse: () => IncentiveCalcType.percentageOfSales,
//     );
//   }
// }
//
// enum TaxMode {
//   exclusive('Tax Exclusive (GST added on top)', 'exclusive'),
//   inclusive('Tax Inclusive (GST included in price)', 'inclusive');
//
//   const TaxMode(this.label, this.key);
//   final String label;
//   final String key;
//
//   static TaxMode fromKey(String key) {
//     return TaxMode.values.firstWhere(
//       (t) => t.key == key,
//       orElse: () => TaxMode.exclusive,
//     );
//   }
// }
//
// enum AppPermission {
//   viewDashboard('View Dashboard', 'view_dashboard'),
//   manageLeads('Manage Walk-ins & Leads', 'manage_leads'),
//   createBills('Create & Share Bills', 'create_bills'),
//   cancelBills('Cancel / Return Bills', 'cancel_bills'),
//   manageInventory('Manage Products & Stock', 'manage_inventory'),
//   manageStaff('Manage Staff & Teams', 'manage_staff'),
//   configureIncentives('Configure Incentive Rules', 'configure_incentives'),
//   viewAllReports('View All Staff Reports', 'view_all_reports'),
//   viewOwnIncentives('View Own Incentives', 'view_own_incentives'),
//   manageSettings('Business & GST Settings', 'manage_settings');
//
//   const AppPermission(this.label, this.key);
//   final String label;
//   final String key;
//
//   static AppPermission fromKey(String key) {
//     return AppPermission.values.firstWhere(
//       (p) => p.key == key,
//       orElse: () => AppPermission.viewDashboard,
//     );
//   }
// }
//
// enum ReportType {
//   itemWise('Item-wise'),
//   categoryWise('Category-wise'),
//   teamWise('Team-wise'),
//   inchargeWise('Incharge-wise'),
//   salesmanWise('Salesman-wise'),
//   helperWise('Helper-wise'),
//   assemblerWise('Assembler-wise'),
//   billerWise('Biller-wise'),
//   cashierWise('Cashier-wise'),
//   allEmployeesWise('All Employees-wise');
//
//   const ReportType(this.label);
//   final String label;
// }
//
// enum DateFilterPreset {
//   today('Today'),
//   yesterday('Yesterday'),
//   thisWeek('This Week'),
//   thisMonth('This Month'),
//   previousMonth('Prev Month'),
//   allTime('All Time'),
//   custom('Custom');
//
//   const DateFilterPreset(this.label);
//   final String label;
// }
