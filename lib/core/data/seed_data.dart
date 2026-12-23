// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import '../../models/app_state.dart';
// import '../../models/commerce_models.dart';
// import '../../models/core_models.dart';
// import '../../models/enums.dart';
// import '../services/billing_engine.dart';
//
// class SeedData {
//   SeedData._();
//
//   static AppStateData create() {
//     final now = DateTime.now();
//     final today = DateTime(now.year, now.month, now.day, 11, 30);
//
//     // 1. Employees matching Subhash Jewellers + SRS docs
//     final employees = [
//       Employee(
//         id: 'emp_admin',
//         code: 'SJ-001',
//         name: 'Subhash Admin',
//         phone: '9815000032',
//         role: StaffRole.admin,
//         pin: '1234',
//         joinedAt: today.subtract(const Duration(days: 720)),
//       ),
//       Employee(
//         id: 'emp_sanjay',
//         code: 'SJ-002',
//         name: 'Sanjay',
//         phone: '9815011101',
//         role: StaffRole.incharge,
//         teamId: 'team_jewellery',
//         joinedAt: today.subtract(const Duration(days: 540)),
//       ),
//       Employee(
//         id: 'emp_neha',
//         code: 'SJ-003',
//         name: 'Neha',
//         phone: '9815011102',
//         role: StaffRole.consultant,
//         teamId: 'team_jewellery',
//         joinedAt: today.subtract(const Duration(days: 420)),
//       ),
//       Employee(
//         id: 'emp_iram',
//         code: 'SJ-004',
//         name: 'Iram',
//         phone: '9815011103',
//         role: StaffRole.salesman,
//         teamId: 'team_jewellery',
//         joinedAt: today.subtract(const Duration(days: 380)),
//       ),
//       Employee(
//         id: 'emp_sidharth',
//         code: 'SJ-005',
//         name: 'Sidharth',
//         phone: '9815011104',
//         role: StaffRole.helper,
//         teamId: 'team_jewellery',
//         joinedAt: today.subtract(const Duration(days: 300)),
//       ),
//       Employee(
//         id: 'emp_aman',
//         code: 'SJ-006',
//         name: 'Aman',
//         phone: '9815011105',
//         role: StaffRole.assembler,
//         teamId: 'team_jewellery',
//         joinedAt: today.subtract(const Duration(days: 280)),
//       ),
//       Employee(
//         id: 'emp_dolly',
//         code: 'SJ-007',
//         name: 'Dolly',
//         phone: '9815011106',
//         role: StaffRole.salesman,
//         teamId: 'team_bridal',
//         joinedAt: today.subtract(const Duration(days: 360)),
//       ),
//       Employee(
//         id: 'emp_lakhvinder',
//         code: 'SJ-008',
//         name: 'Lakhvinder',
//         phone: '9815011107',
//         role: StaffRole.helper,
//         teamId: 'team_bridal',
//         joinedAt: today.subtract(const Duration(days: 290)),
//       ),
//       Employee(
//         id: 'emp_vikram',
//         code: 'SJ-009',
//         name: 'Vikram',
//         phone: '9815011108',
//         role: StaffRole.rm,
//         teamId: 'team_bridal',
//         joinedAt: today.subtract(const Duration(days: 500)),
//       ),
//       Employee(
//         id: 'emp_priya',
//         code: 'SJ-010',
//         name: 'Priya',
//         phone: '9815011109',
//         role: StaffRole.receptionist,
//         teamId: 'team_jewellery',
//         joinedAt: today.subtract(const Duration(days: 210)),
//       ),
//       Employee(
//         id: 'emp_rakesh',
//         code: 'SJ-011',
//         name: 'Rakesh',
//         phone: '9815011110',
//         role: StaffRole.biller,
//         joinedAt: today.subtract(const Duration(days: 410)),
//       ),
//       Employee(
//         id: 'emp_meena',
//         code: 'SJ-012',
//         name: 'Meena',
//         phone: '9815011111',
//         role: StaffRole.cashier,
//         joinedAt: today.subtract(const Duration(days: 390)),
//       ),
//     ];
//
//     // 2. Teams
//     const teams = [
//       Team(
//         id: 'team_jewellery',
//         name: 'Jewellery Team',
//         leaderId: 'emp_sanjay',
//         defaultInchargeId: 'emp_sanjay',
//         defaultConsultantId: 'emp_neha',
//         defaultSalesmanId: 'emp_iram',
//         defaultHelperId: 'emp_sidharth',
//         defaultAssemblerId: 'emp_aman',
//         memberIds: [
//           'emp_sanjay',
//           'emp_neha',
//           'emp_iram',
//           'emp_sidharth',
//           'emp_aman',
//           'emp_priya',
//         ],
//       ),
//       Team(
//         id: 'team_bridal',
//         name: 'Bridal Gold Team',
//         leaderId: 'emp_vikram',
//         defaultInchargeId: 'emp_vikram',
//         defaultConsultantId: 'emp_neha',
//         defaultSalesmanId: 'emp_dolly',
//         defaultHelperId: 'emp_lakhvinder',
//         defaultAssemblerId: 'emp_aman',
//         memberIds: [
//           'emp_vikram',
//           'emp_dolly',
//           'emp_lakhvinder',
//           'emp_aman',
//         ],
//       ),
//     ];
//
//     // 3. Categories
//     const categories = [
//       JewelleryCategory(
//         id: 'cat_silver',
//         name: 'Silver Jewellery',
//         hsnCode: '7114',
//         gstRate: 3.0,
//       ),
//       JewelleryCategory(
//         id: 'cat_gold',
//         name: 'Gold Jewellery',
//         hsnCode: '7113',
//         gstRate: 3.0,
//       ),
//       JewelleryCategory(
//         id: 'cat_diamond',
//         name: 'Diamond Jewellery',
//         hsnCode: '7113',
//         gstRate: 3.0,
//       ),
//       JewelleryCategory(
//         id: 'cat_artificial',
//         name: 'Artificial Jewellery',
//         hsnCode: '7117',
//         gstRate: 3.0,
//       ),
//     ];
//
//     // 4. Items
//     const items = [
//       JewelleryItem(
//         id: 'item_ring_silver',
//         categoryId: 'cat_silver',
//         name: 'Ring',
//         subcategory: 'Sterling Band',
//         hsnCode: '7114',
//         gstRate: 3.0,
//         unit: 'PC',
//       ),
//       JewelleryItem(
//         id: 'item_earrings',
//         categoryId: 'cat_silver',
//         name: 'Earrings',
//         subcategory: 'Silver Drop',
//         hsnCode: '7114',
//         gstRate: 3.0,
//         unit: 'PAIR',
//       ),
//       JewelleryItem(
//         id: 'item_payal',
//         categoryId: 'cat_silver',
//         name: 'Payal',
//         subcategory: 'Anklet',
//         hsnCode: '7114',
//         gstRate: 3.0,
//         unit: 'PAIR',
//       ),
//       JewelleryItem(
//         id: 'item_ring_gold',
//         categoryId: 'cat_gold',
//         name: 'Gold Ring',
//         subcategory: '22K 916',
//         hsnCode: '7113',
//         gstRate: 3.0,
//         unit: 'PC',
//       ),
//       JewelleryItem(
//         id: 'item_necklace',
//         categoryId: 'cat_gold',
//         name: 'Necklace',
//         subcategory: 'Bridal Set',
//         hsnCode: '7113',
//         gstRate: 3.0,
//         unit: 'SET',
//       ),
//       JewelleryItem(
//         id: 'item_bangles',
//         categoryId: 'cat_diamond',
//         name: 'Bangles',
//         subcategory: 'Solitaire Kada',
//         hsnCode: '7113',
//         gstRate: 3.0,
//         unit: 'PAIR',
//       ),
//       JewelleryItem(
//         id: 'item_tops',
//         categoryId: 'cat_artificial',
//         name: 'Tops',
//         subcategory: 'Fashion Studs',
//         hsnCode: '7117',
//         gstRate: 3.0,
//         unit: 'PAIR',
//       ),
//     ];
//
//     // 5. Variants (including low stock items for dashboard alerts!)
//     const variants = [
//       ItemVariant(
//         id: 'var_ring_std',
//         itemId: 'item_ring_silver',
//         name: 'Standard Silver Band',
//         sku: 'SLV-RNG-01',
//         purchasePrice: 780,
//         sellingPrice: 1100,
//         weightGrams: 5.2,
//         makingCharge: 0,
//         incentivePerPiece: 50,
//         stockQty: 24,
//       ),
//       ItemVariant(
//         id: 'var_ring_disc',
//         itemId: 'item_ring_silver',
//         name: 'Classic Discounted Ring',
//         sku: 'SLV-RNG-02',
//         purchasePrice: 750,
//         sellingPrice: 1100,
//         weightGrams: 5.0,
//         makingCharge: 0,
//         defaultDiscountPercent: 5,
//         incentivePerPiece: 40,
//         stockQty: 18,
//       ),
//       ItemVariant(
//         id: 'var_earring_drop',
//         itemId: 'item_earrings',
//         name: 'Traditional Jhumka Drop',
//         sku: 'SLV-EAR-01',
//         purchasePrice: 1850,
//         sellingPrice: 2500,
//         weightGrams: 11.4,
//         makingCharge: 0,
//         incentivePerPiece: 80,
//         stockQty: 14,
//       ),
//       ItemVariant(
//         id: 'var_payal_daily',
//         itemId: 'item_payal',
//         name: 'Daily Wear Payal',
//         sku: 'SLV-PYL-01',
//         purchasePrice: 130,
//         sellingPrice: 200,
//         weightGrams: 8.0,
//         makingCharge: 0,
//         incentivePerPiece: 15,
//         stockQty: 32,
//       ),
//       ItemVariant(
//         id: 'var_payal_bridal',
//         itemId: 'item_payal',
//         name: 'Bridal Heavy Payal',
//         sku: 'SLV-PYL-02',
//         purchasePrice: 5200,
//         sellingPrice: 6800,
//         weightGrams: 45.0,
//         makingCharge: 350,
//         incentivePerPiece: 150,
//         stockQty: 4, // low stock!
//       ),
//       ItemVariant(
//         id: 'var_gold_ring_916',
//         itemId: 'item_ring_gold',
//         name: 'Mirage 22K 916 Band',
//         sku: 'GLD-RNG-916',
//         purchasePrice: 16200,
//         sellingPrice: 18500,
//         weightGrams: 2.5,
//         makingCharge: 1200,
//         incentivePerPiece: 300,
//         stockQty: 5, // low stock!
//       ),
//       ItemVariant(
//         id: 'var_necklace_heritage',
//         itemId: 'item_necklace',
//         name: 'Heritage Kundan Choker',
//         sku: 'GLD-NCK-01',
//         purchasePrice: 82000,
//         sellingPrice: 95000,
//         weightGrams: 14.2,
//         makingCharge: 4500,
//         incentivePerPiece: 900,
//         stockQty: 3, // low stock!
//       ),
//       ItemVariant(
//         id: 'var_bangle_solitaire',
//         itemId: 'item_bangles',
//         name: 'Solitaire Diamond Kada',
//         sku: 'DMD-BNG-01',
//         purchasePrice: 41000,
//         sellingPrice: 48000,
//         weightGrams: 12.0,
//         makingCharge: 2500,
//         incentivePerPiece: 600,
//         stockQty: 6,
//       ),
//       ItemVariant(
//         id: 'var_tops_floral',
//         itemId: 'item_tops',
//         name: 'Floral Pearl Tops',
//         sku: 'ART-TOP-01',
//         purchasePrice: 220,
//         sellingPrice: 450,
//         weightGrams: 4.0,
//         makingCharge: 0,
//         incentivePerPiece: 25,
//         stockQty: 40,
//       ),
//     ];
//
//     // 6. Configurable Incentive Rules (never hardcoded in engine!)
//     const incentiveRules = [
//       IncentiveRule(
//         id: 'rule_incharge',
//         role: StaffRole.incharge,
//         calcType: IncentiveCalcType.percentageOfSales,
//         value: 0.5,
//       ),
//       IncentiveRule(
//         id: 'rule_consultant',
//         role: StaffRole.consultant,
//         calcType: IncentiveCalcType.percentageOfSales,
//         value: 0.8,
//       ),
//       IncentiveRule(
//         id: 'rule_salesman',
//         role: StaffRole.salesman,
//         calcType: IncentiveCalcType.percentageOfSales,
//         value: 2.0,
//       ),
//       IncentiveRule(
//         id: 'rule_helper',
//         role: StaffRole.helper,
//         calcType: IncentiveCalcType.percentageOfSales,
//         value: 0.5,
//       ),
//       IncentiveRule(
//         id: 'rule_assembler',
//         role: StaffRole.assembler,
//         calcType: IncentiveCalcType.fixedPerPiece,
//         value: 35,
//       ),
//       IncentiveRule(
//         id: 'rule_biller',
//         role: StaffRole.biller,
//         calcType: IncentiveCalcType.fixedPerBill,
//         value: 25,
//       ),
//       IncentiveRule(
//         id: 'rule_cashier',
//         role: StaffRole.cashier,
//         calcType: IncentiveCalcType.fixedPerBill,
//         value: 20,
//       ),
//     ];
//
//     // 7. Customers
//     final customers = [
//       Customer(
//         id: 'cust_mishra',
//         name: 'Mishra Ji',
//         phone: '9876543210',
//         address: 'Sector 15, Chandigarh',
//         createdAt: today.subtract(const Duration(days: 3)),
//       ),
//       Customer(
//         id: 'cust_sharma',
//         name: 'Anita Sharma',
//         phone: '9814022334',
//         address: 'Sector 9, Panchkula',
//         createdAt: today.subtract(const Duration(days: 2)),
//       ),
//       Customer(
//         id: 'cust_gill',
//         name: 'Harpreet Gill',
//         phone: '9872055441',
//         address: 'Phase 7, Mohali',
//         createdAt: today.subtract(const Duration(days: 1)),
//       ),
//       Customer(
//         id: 'cust_kapoor',
//         name: 'Ritu Kapoor',
//         phone: '9915188776',
//         address: 'Sector 8-B, Chandigarh',
//         createdAt: today,
//       ),
//     ];
//
//     const jewelleryAssignment = RoleAssignmentSnapshot(
//       teamId: 'team_jewellery',
//       teamName: 'Jewellery Team',
//       receptionistId: 'emp_priya',
//       receptionistName: 'Priya',
//       inchargeId: 'emp_sanjay',
//       inchargeName: 'Sanjay',
//       consultantId: 'emp_neha',
//       consultantName: 'Neha',
//       salesmanId: 'emp_iram',
//       salesmanName: 'Iram',
//       helperId: 'emp_sidharth',
//       helperName: 'Sidharth',
//       assemblerId: 'emp_aman',
//       assemblerName: 'Aman',
//       billerId: 'emp_rakesh',
//       billerName: 'Rakesh',
//       cashierId: 'emp_meena',
//       cashierName: 'Meena',
//     );
//
//     const bridalAssignment = RoleAssignmentSnapshot(
//       teamId: 'team_bridal',
//       teamName: 'Bridal Gold Team',
//       receptionistId: 'emp_priya',
//       receptionistName: 'Priya',
//       inchargeId: 'emp_vikram',
//       inchargeName: 'Vikram',
//       consultantId: 'emp_neha',
//       consultantName: 'Neha',
//       salesmanId: 'emp_dolly',
//       salesmanName: 'Dolly',
//       helperId: 'emp_lakhvinder',
//       helperName: 'Lakhvinder',
//       assemblerId: 'emp_aman',
//       assemblerName: 'Aman',
//       billerId: 'emp_rakesh',
//       billerName: 'Rakesh',
//       cashierId: 'emp_meena',
//       cashierName: 'Meena',
//     );
//
//     // 8. Leads (including exact walk-in Payal example from prompt!)
//     final leads = [
//       Lead(
//         id: 'lead_001',
//         leadNo: 'LD-0001',
//         customerId: 'cust_kapoor',
//         customerName: 'Ritu Kapoor',
//         customerPhone: '9915188776',
//         customerAddress: 'Sector 8-B, Chandigarh',
//         requirements: ['Payal'],
//         assignment: jewelleryAssignment,
//         status: LeadStatus.assigned,
//         followUpDate: today.add(const Duration(days: 1)),
//         notes: [
//           FollowUpNote(
//             id: 'note_1',
//             note: 'Customer walked in asking for Bridal & Daily Wear Payal.',
//             addedBy: 'Priya',
//             createdAt: today,
//           ),
//         ],
//         createdAt: today,
//         updatedAt: today,
//       ),
//       Lead(
//         id: 'lead_002',
//         leadNo: 'LD-0002',
//         customerId: 'cust_mishra',
//         customerName: 'Mishra Ji',
//         customerPhone: '9876543210',
//         customerAddress: 'Sector 15, Chandigarh',
//         requirements: ['Ring', 'Earrings', 'Payal'],
//         assignment: jewelleryAssignment,
//         status: LeadStatus.converted,
//         billIds: ['bill_001'],
//         notes: [
//           FollowUpNote(
//             id: 'note_2',
//             note: 'Selected silver ring, earrings, and daily wear payal.',
//             addedBy: 'Iram',
//             createdAt: today.subtract(const Duration(hours: 2)),
//           ),
//         ],
//         createdAt: today.subtract(const Duration(hours: 3)),
//         updatedAt: today.subtract(const Duration(hours: 1)),
//       ),
//       Lead(
//         id: 'lead_003',
//         leadNo: 'LD-0003',
//         customerId: 'cust_gill',
//         customerName: 'Harpreet Gill',
//         customerPhone: '9872055441',
//         customerAddress: 'Phase 7, Mohali',
//         requirements: ['Necklace', 'Bangles'],
//         assignment: bridalAssignment,
//         status: LeadStatus.followUp,
//         followUpDate: today.add(const Duration(days: 2)),
//         notes: [
//           FollowUpNote(
//             id: 'note_3',
//             note: 'Comparing Kundan choker weights. Returning with family.',
//             addedBy: 'Dolly',
//             createdAt: today.subtract(const Duration(days: 1)),
//           ),
//         ],
//         createdAt: today.subtract(const Duration(days: 1)),
//         updatedAt: today.subtract(const Duration(days: 1)),
//       ),
//     ];
//
//     // 9. Sample Bills (spanning last 5 days so Dashboard chart looks lively!)
//     Bill buildSeedBill({
//       required String id,
//       required String invoiceNo,
//       String? leadId,
//       String? leadNo,
//       required Customer customer,
//       required List<(JewelleryCategory, JewelleryItem, ItemVariant, int)> lines,
//       required RoleAssignmentSnapshot assignment,
//       required PaymentMode payMode,
//       double paidFraction = 1.0,
//       required DateTime createdAt,
//     }) {
//       final itemsList = lines
//           .map((l) => BillingEngine.calculateLineItem(
//                 category: l.$1,
//                 item: l.$2,
//                 variant: l.$3,
//                 qty: l.$4,
//                 taxMode: TaxMode.exclusive,
//               ))
//           .toList();
//       final totals = BillingEngine.calculateBillTotals(
//         items: itemsList,
//         billDiscount: 0,
//         taxMode: TaxMode.exclusive,
//       );
//       final paidAmount = (totals.grandTotal * paidFraction * 100).round() / 100;
//       return Bill(
//         id: id,
//         invoiceNo: invoiceNo,
//         leadId: leadId,
//         leadNo: leadNo,
//         customerId: customer.id,
//         customerName: customer.name,
//         customerPhone: customer.phone,
//         customerAddress: customer.address,
//         items: itemsList,
//         subtotal: totals.subtotal,
//         billDiscount: totals.billDiscount,
//         taxableTotal: totals.taxableTotal,
//         gstTotal: totals.gstTotal,
//         grandTotal: totals.grandTotal,
//         taxMode: TaxMode.exclusive,
//         splitCgstSgst: true,
//         payments: paidAmount > 0
//             ? [
//                 BillPayment(
//                   id: 'pay_$id',
//                   mode: payMode,
//                   amount: paidAmount,
//                   paidAt: createdAt,
//                 ),
//               ]
//             : const [],
//         assignment: assignment,
//         status: BillStatus.confirmed,
//         createdAt: createdAt,
//       );
//     }
//
//     final silver = categories[0];
//     final gold = categories[1];
//     final diamond = categories[2];
//     final artificial = categories[3];
//
//     final bills = [
//       // Today: Mishra Ji exact sample bill (Ring 1100 + Ring 1100 + Earrings 2500 + Payal 200)
//       buildSeedBill(
//         id: 'bill_001',
//         invoiceNo: 'INV-0001',
//         leadId: 'lead_002',
//         leadNo: 'LD-0002',
//         customer: customers[0],
//         lines: [
//           (silver, items[0], variants[0], 1),
//           (silver, items[0], variants[1], 1),
//           (silver, items[1], variants[2], 1),
//           (silver, items[2], variants[3], 1),
//         ],
//         assignment: jewelleryAssignment,
//         payMode: PaymentMode.upi,
//         createdAt: today.subtract(const Duration(minutes: 45)),
//       ),
//       // Today: Gold Ring + Bridal Payal (partial payment -> pending balance shown!)
//       buildSeedBill(
//         id: 'bill_002',
//         invoiceNo: 'INV-0002',
//         customer: customers[1],
//         lines: [
//           (gold, items[3], variants[5], 1),
//           (silver, items[2], variants[4], 1),
//         ],
//         assignment: bridalAssignment,
//         payMode: PaymentMode.card,
//         paidFraction: 0.7,
//         createdAt: today.subtract(const Duration(minutes: 15)),
//       ),
//       // 1 day ago
//       buildSeedBill(
//         id: 'bill_003',
//         invoiceNo: 'INV-0003',
//         customer: customers[2],
//         lines: [
//           (diamond, items[5], variants[7], 1),
//           (artificial, items[6], variants[8], 2),
//         ],
//         assignment: bridalAssignment,
//         payMode: PaymentMode.bank,
//         createdAt: today.subtract(const Duration(days: 1, hours: 2)),
//       ),
//       // 2 days ago
//       buildSeedBill(
//         id: 'bill_004',
//         invoiceNo: 'INV-0004',
//         customer: customers[3],
//         lines: [
//           (silver, items[1], variants[2], 2),
//           (silver, items[2], variants[4], 1),
//         ],
//         assignment: jewelleryAssignment,
//         payMode: PaymentMode.cash,
//         createdAt: today.subtract(const Duration(days: 2, hours: 3)),
//       ),
//       // 4 days ago
//       buildSeedBill(
//         id: 'bill_005',
//         invoiceNo: 'INV-0005',
//         customer: customers[1],
//         lines: [
//           (gold, items[4], variants[6], 1),
//         ],
//         assignment: bridalAssignment,
//         payMode: PaymentMode.bank,
//         createdAt: today.subtract(const Duration(days: 4, hours: 1)),
//       ),
//     ];
//
//     // Generate real incentive transactions from every seeded bill!
//     final incentiveTx = <IncentiveTransaction>[];
//     for (final b in bills) {
//       incentiveTx.addAll(
//         BillingEngine.generateIncentives(bill: b, rules: incentiveRules),
//       );
//     }
//
//     // 10. Default Role Permissions
//     final permissions = RolePermissionConfig({
//       StaffRole.admin: AppPermission.values.toSet(),
//       StaffRole.rm: {
//         AppPermission.viewDashboard,
//         AppPermission.manageLeads,
//         AppPermission.createBills,
//         AppPermission.manageInventory,
//         AppPermission.viewAllReports,
//         AppPermission.viewOwnIncentives,
//       },
//       StaffRole.incharge: {
//         AppPermission.viewDashboard,
//         AppPermission.manageLeads,
//         AppPermission.createBills,
//         AppPermission.viewAllReports,
//         AppPermission.viewOwnIncentives,
//       },
//       StaffRole.teamLeader: {
//         AppPermission.viewDashboard,
//         AppPermission.manageLeads,
//         AppPermission.viewAllReports,
//         AppPermission.viewOwnIncentives,
//       },
//       StaffRole.receptionist: {
//         AppPermission.viewDashboard,
//         AppPermission.manageLeads,
//         AppPermission.viewOwnIncentives,
//       },
//       StaffRole.consultant: {
//         AppPermission.viewDashboard,
//         AppPermission.manageLeads,
//         AppPermission.viewOwnIncentives,
//       },
//       StaffRole.salesman: {
//         AppPermission.viewDashboard,
//         AppPermission.manageLeads,
//         AppPermission.createBills,
//         AppPermission.viewOwnIncentives,
//       },
//       StaffRole.helper: {
//         AppPermission.viewDashboard,
//         AppPermission.viewOwnIncentives,
//       },
//       StaffRole.assembler: {
//         AppPermission.viewDashboard,
//         AppPermission.viewOwnIncentives,
//       },
//       StaffRole.biller: {
//         AppPermission.viewDashboard,
//         AppPermission.createBills,
//         AppPermission.manageLeads,
//         AppPermission.viewOwnIncentives,
//       },
//       StaffRole.cashier: {
//         AppPermission.viewDashboard,
//         AppPermission.createBills,
//         AppPermission.viewOwnIncentives,
//       },
//     });
//
//     final auditLogs = [
//       AuditLog(
//         id: 'log_init',
//         action: 'SYSTEM_READY',
//         details: 'Subhash Jewellers sample catalog & staff loaded.',
//         actorName: 'System',
//         createdAt: today.subtract(const Duration(hours: 4)),
//       ),
//       AuditLog(
//         id: 'log_b1',
//         action: 'BILL_CREATED',
//         details: 'INV-0001 created for Mishra Ji (Jewellery Team).',
//         actorName: 'Rakesh',
//         createdAt: today.subtract(const Duration(minutes: 45)),
//       ),
//     ];
//
//     return AppStateData(
//       settings: const BusinessSettings(
//         businessName: 'Subhash Jewellers',
//         address: 'SCF 32, Sector 8',
//         cityState: 'Chandigarh',
//         phone: '+91 98150 00032',
//         gstin: '04AAECS1234F1Z5',
//         invoicePrefix: 'INV',
//         nextInvoiceSeq: 6,
//         nextLeadSeq: 4,
//         defaultGstRate: 3.0,
//         taxMode: TaxMode.exclusive,
//         splitCgstSgst: true,
//         lowStockThreshold: 6,
//       ),
//       employees: employees,
//       teams: teams,
//       customers: customers,
//       leads: leads,
//       categories: categories,
//       items: items,
//       variants: variants,
//       bills: bills,
//       incentiveRules: incentiveRules,
//       incentiveTransactions: incentiveTx,
//       stockMovements: const [],
//       auditLogs: auditLogs,
//       rolePermissions: permissions,
//       activeEmployeeId: 'emp_admin',
//     );
//   }
// }
