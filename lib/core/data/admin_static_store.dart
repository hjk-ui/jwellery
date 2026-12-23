import 'package:uuid/uuid.dart';

import '../services/admin_calculators.dart';

/// In-memory static data store for Subhash Jewellers Admin Panel (Phase 1 preview).
/// Supabase integration is kept ready in `supabase/phase1_admin_schema.sql`
/// and commented inside the service layer until the backend is configured.
class AdminStaticStore {
  AdminStaticStore._() {
    _seed();
  }

  static final AdminStaticStore instance = AdminStaticStore._();
  static const _uuid = Uuid();

  int _leadSeq = 1;
  int _billSeq = 1;

  final List<Map<String, dynamic>> roles = [];
  final List<Map<String, dynamic>> permissions = [];
  final Map<String, Set<String>> rolePermissions = {};
  final List<Map<String, dynamic>> employees = [];
  final List<Map<String, dynamic>> teams = [];
  final List<Map<String, dynamic>> customers = [];
  final List<Map<String, dynamic>> leads = [];
  final List<Map<String, dynamic>> categories = [];
  final List<Map<String, dynamic>> items = [];
  final List<Map<String, dynamic>> variants = [];
  final List<Map<String, dynamic>> inventory = [];
  final List<Map<String, dynamic>> inventoryTransactions = [];
  final List<Map<String, dynamic>> bills = [];
  final List<Map<String, dynamic>> payments = [];
  final List<Map<String, dynamic>> incentiveSettings = [];
  final List<Map<String, dynamic>> incentiveTransactions = [];

  String nextId() => _uuid.v4();
  String nextLeadNumber() => 'LD-${(_leadSeq++).toString().padLeft(5, '0')}';
  String nextBillNumber() => 'SJ-${(_billSeq++).toString().padLeft(5, '0')}';

  Map<String, dynamic>? findById(List<Map<String, dynamic>> list, String? id) {
    if (id == null) return null;
    for (final row in list) {
      if (row['id'] == id) return row;
    }
    return null;
  }

  void _seed() {
    final now = DateTime.now();

    // 1. Default Roles (7 requested roles)
    roles.addAll([
      {
        'id': 'role_rm',
        'name': 'RM – Admin',
        'code': 'rm',
        'access_type': 'admin',
        'description': 'Relationship Manager / Admin oversight',
        'is_active': true,
      },
      {
        'id': 'role_receptionist',
        'name': 'Receptionist',
        'code': 'receptionist',
        'access_type': 'front_desk',
        'description': 'Walk-in capture & lead registration',
        'is_active': true,
      },
      {
        'id': 'role_consultant',
        'name': 'Consultant',
        'code': 'consultant',
        'access_type': 'sales',
        'description': 'Jewellery consultation & styling',
        'is_active': true,
      },
      {
        'id': 'role_salesman',
        'name': 'Salesman',
        'code': 'salesman',
        'access_type': 'sales',
        'description': 'Counter sales & customer conversion',
        'is_active': true,
      },
      {
        'id': 'role_helper',
        'name': 'Helper',
        'code': 'helper',
        'access_type': 'support',
        'description': 'Tray & counter assistance',
        'is_active': true,
      },
      {
        'id': 'role_assembler',
        'name': 'Assembler',
        'code': 'assembler',
        'access_type': 'support',
        'description': 'Packing, polishing & assembly',
        'is_active': true,
      },
      {
        'id': 'role_cashier',
        'name': 'Cashier',
        'code': 'cashier',
        'access_type': 'billing',
        'description': 'Billing & payment collection',
        'is_active': true,
      },
    ]);

    // 2. Permissions (Phase 2 ready)
    permissions.addAll([
      {'id': 'perm_dash', 'key': 'dashboard.view', 'label': 'View Dashboard', 'module': 'dashboard'},
      {'id': 'perm_users', 'key': 'users.manage', 'label': 'Manage Employees', 'module': 'users'},
      {'id': 'perm_roles', 'key': 'roles.manage', 'label': 'Manage Roles', 'module': 'roles'},
      {'id': 'perm_teams', 'key': 'teams.manage', 'label': 'Manage Teams', 'module': 'teams'},
      {'id': 'perm_leads', 'key': 'leads.manage', 'label': 'Manage Leads', 'module': 'leads'},
      {'id': 'perm_cat', 'key': 'catalog.manage', 'label': 'Manage Catalog', 'module': 'catalog'},
      {'id': 'perm_inv', 'key': 'inventory.manage', 'label': 'Manage Inventory', 'module': 'inventory'},
      {'id': 'perm_bill', 'key': 'billing.manage', 'label': 'Create & View Bills', 'module': 'billing'},
      {'id': 'perm_pay', 'key': 'payments.manage', 'label': 'Collect Payments', 'module': 'payments'},
      {'id': 'perm_inc', 'key': 'incentives.manage', 'label': 'Manage Incentives', 'module': 'incentives'},
      {'id': 'perm_rep', 'key': 'reports.view', 'label': 'View & Export Reports', 'module': 'reports'},
    ]);
    rolePermissions['role_rm'] = permissions.map((p) => p['id'] as String).toSet();
    rolePermissions['role_salesman'] = {'perm_dash', 'perm_leads', 'perm_bill'};
    rolePermissions['role_cashier'] = {'perm_dash', 'perm_bill', 'perm_pay'};

    // 3. Employees (matching prompt teams: Dolly, Aman, Karan, Sidharth, Sonali, Neha, Iram + others)
    employees.addAll([
      {
        'id': 'emp_dolly',
        'employee_code': 'SJ-001',
        'full_name': 'Dolly',
        'role_id': 'role_salesman',
        'phone': '9815011101',
        'present_address': 'Sector 8, Chandigarh',
        'present_state': 'Chandigarh',
        'permanent_address': 'Sector 15, Chandigarh',
        'aadhaar_number': 'XXXX-XXXX-4521',
        'pan_number': 'ABCDE1234F',
        'emergency_contact_name': 'Rajesh Kumar',
        'emergency_contact_phone': '9815099901',
        'emergency_contact_relation': 'Brother',
        'is_active': true,
      },
      {
        'id': 'emp_aman',
        'employee_code': 'SJ-002',
        'full_name': 'Aman',
        'role_id': 'role_assembler',
        'phone': '9815011102',
        'present_address': 'Sector 22, Chandigarh',
        'present_state': 'Chandigarh',
        'aadhaar_number': 'XXXX-XXXX-7782',
        'pan_number': 'BCDEF2345G',
        'is_active': true,
      },
      {
        'id': 'emp_karan',
        'employee_code': 'SJ-003',
        'full_name': 'Karan',
        'role_id': 'role_salesman',
        'phone': '9815011103',
        'present_address': 'Phase 7, Mohali',
        'present_state': 'Punjab',
        'aadhaar_number': 'XXXX-XXXX-3310',
        'pan_number': '',
        'is_active': true,
      },
      {
        'id': 'emp_sidharth',
        'employee_code': 'SJ-004',
        'full_name': 'Sidharth',
        'role_id': 'role_helper',
        'phone': '9815011104',
        'present_address': 'Sector 19, Chandigarh',
        'present_state': 'Chandigarh',
        'aadhaar_number': 'XXXX-XXXX-6620',
        'pan_number': '',
        'is_active': true,
      },
      {
        'id': 'emp_sonali',
        'employee_code': 'SJ-005',
        'full_name': 'Sonali',
        'role_id': 'role_receptionist',
        'phone': '9815011105',
        'present_address': 'Sector 9, Panchkula',
        'present_state': 'Haryana',
        'aadhaar_number': 'XXXX-XXXX-8812',
        'pan_number': 'CDEFG3456H',
        'is_active': true,
      },
      {
        'id': 'emp_neha',
        'employee_code': 'SJ-006',
        'full_name': 'Neha',
        'role_id': 'role_consultant',
        'phone': '9815011106',
        'present_address': 'Sector 11, Chandigarh',
        'present_state': 'Chandigarh',
        'aadhaar_number': 'XXXX-XXXX-5519',
        'pan_number': 'DEFGH4567J',
        'is_active': true,
      },
      {
        'id': 'emp_iram',
        'employee_code': 'SJ-007',
        'full_name': 'Iram',
        'role_id': 'role_salesman',
        'phone': '9815011107',
        'present_address': 'Sector 16, Chandigarh',
        'present_state': 'Chandigarh',
        'aadhaar_number': 'XXXX-XXXX-2209',
        'pan_number': '',
        'is_active': true,
      },
      {
        'id': 'emp_sanjay',
        'employee_code': 'SJ-008',
        'full_name': 'Sanjay',
        'role_id': 'role_rm',
        'phone': '9815011108',
        'present_address': 'Sector 8-B, Chandigarh',
        'present_state': 'Chandigarh',
        'aadhaar_number': 'XXXX-XXXX-1102',
        'pan_number': 'EFGHJ5678K',
        'is_active': true,
      },
      {
        'id': 'emp_meena',
        'employee_code': 'SJ-009',
        'full_name': 'Meena',
        'role_id': 'role_cashier',
        'phone': '9815011109',
        'present_address': 'Sector 21, Chandigarh',
        'present_state': 'Chandigarh',
        'aadhaar_number': 'XXXX-XXXX-9943',
        'pan_number': 'FGHJK6789L',
        'is_active': true,
      },
    ]);

    // 4. Exact Example Teams from prompt
    teams.addAll([
      {
        'id': 'team_jewellery',
        'name': 'Jewellery Team',
        'leader_id': 'emp_dolly',
        'description': 'Main ground-floor jewellery counter',
        'is_active': true,
        'member_ids': ['emp_aman', 'emp_karan', 'emp_sidharth', 'emp_sonali'],
      },
      {
        'id': 'team_gifting',
        'name': 'Gifting Team',
        'leader_id': 'emp_neha',
        'description': 'Silver & MMTC gifting counter',
        'is_active': true,
        'member_ids': ['emp_karan'],
      },
      {
        'id': 'team_upstairs',
        'name': 'Upstairs Team',
        'leader_id': 'emp_iram',
        'description': 'First-floor bridal & exclusive lounge',
        'is_active': true,
        'member_ids': ['emp_sidharth', 'emp_sonali'],
      },
    ]);

    // 5. Categories (all 6 requested categories)
    categories.addAll([
      {'id': 'cat_artificial', 'name': 'Artificial Jewellery', 'description': 'Fashion & imitation jewellery', 'is_active': true},
      {'id': 'cat_silver', 'name': 'Silver Jewellery', 'description': 'Sterling & traditional silver ornaments', 'is_active': true},
      {'id': 'cat_gold', 'name': 'Gold Jewellery', 'description': 'Hallmarked 22K/18K gold jewellery', 'is_active': true},
      {'id': 'cat_diamond', 'name': 'Diamond Jewellery', 'description': 'Certified diamond jewellery', 'is_active': true},
      {'id': 'cat_mmtc_silver', 'name': 'MMTC Silver', 'description': 'MMTC-PAMP silver coins & bars', 'is_active': true},
      {'id': 'cat_mmtc_gold', 'name': 'MMTC Gold', 'description': 'MMTC-PAMP gold coins & bars', 'is_active': true},
    ]);

    // 6. Items
    items.addAll([
      {'id': 'item_ring', 'category_id': 'cat_silver', 'name': 'Ring', 'hsn_code': '7114', 'gst_percent': 3.0, 'description': 'Silver designer rings', 'is_active': true},
      {'id': 'item_payal', 'category_id': 'cat_silver', 'name': 'Payal', 'hsn_code': '7114', 'gst_percent': 3.0, 'description': 'Silver anklets & bridal payal', 'is_active': true},
      {'id': 'item_earrings', 'category_id': 'cat_silver', 'name': 'Earrings', 'hsn_code': '7114', 'gst_percent': 3.0, 'description': 'Silver drop & jhumka earrings', 'is_active': true},
      {'id': 'item_tops', 'category_id': 'cat_artificial', 'name': 'Tops', 'hsn_code': '7117', 'gst_percent': 3.0, 'description': 'Artificial fashion studs', 'is_active': true},
      {'id': 'item_gold_necklace', 'category_id': 'cat_gold', 'name': 'Gold Necklace', 'hsn_code': '7113', 'gst_percent': 3.0, 'description': '22K 916 hallmarked necklaces', 'is_active': true},
      {'id': 'item_diamond_bangle', 'category_id': 'cat_diamond', 'name': 'Diamond Bangle', 'hsn_code': '7113', 'gst_percent': 3.0, 'description': 'Certified diamond kadas', 'is_active': true},
      {'id': 'item_mmtc_s_coin', 'category_id': 'cat_mmtc_silver', 'name': 'MMTC Silver Coin', 'hsn_code': '7106', 'gst_percent': 3.0, 'description': '999.9 pure silver coins', 'is_active': true},
      {'id': 'item_mmtc_g_coin', 'category_id': 'cat_mmtc_gold', 'name': 'MMTC Gold Coin', 'hsn_code': '7108', 'gst_percent': 3.0, 'description': '999.9 pure gold coins', 'is_active': true},
    ]);

    // 7. Variants (including exact prompt examples: Ring @500, @800, @1100, @1500, @1800)
    void addVariant({
      required String id,
      required String catId,
      required String itemId,
      required String name,
      String mode = 'fixed',
      required double rate,
      double disc = 0,
      double va = 0,
      String unit = 'PC',
      double gst = 3.0,
      double inc = 0,
      double weight = 0,
      required double qty,
      double lowThreshold = 5,
    }) {
      variants.add({
        'id': id,
        'category_id': catId,
        'item_id': itemId,
        'variant_name': name,
        'pricing_mode': mode,
        'rate': rate,
        'discount_percent': disc,
        'value_addition_percent': va,
        'unit': unit,
        'gst_percent': gst,
        'incentive_per_piece': inc,
        'weight_grams': weight,
        'available_qty': qty,
        'is_active': true,
      });
      inventory.add({
        'id': 'inv_$id',
        'variant_id': id,
        'quantity': qty,
        'low_stock_threshold': lowThreshold,
      });
      inventoryTransactions.add({
        'id': _uuid.v4(),
        'variant_id': id,
        'tx_type': 'stock_in',
        'quantity_change': qty,
        'balance_after': qty,
        'reference_type': 'opening_stock',
        'notes': 'Opening showroom stock',
        'created_at': now.subtract(const Duration(days: 5)).toIso8601String(),
      });
    }

    addVariant(id: 'v_ring_500', catId: 'cat_silver', itemId: 'item_ring', name: 'Ring @500', rate: 500, inc: 50, weight: 3.0, qty: 20);
    addVariant(id: 'v_ring_800', catId: 'cat_silver', itemId: 'item_ring', name: 'Ring @800', rate: 800, inc: 80, weight: 4.5, qty: 16);
    addVariant(id: 'v_ring_1100', catId: 'cat_silver', itemId: 'item_ring', name: 'Ring @1100', rate: 1100, inc: 100, weight: 5.5, qty: 18);
    addVariant(id: 'v_ring_1500', catId: 'cat_silver', itemId: 'item_ring', name: 'Ring @1500', rate: 1500, disc: 5, inc: 140, weight: 7.2, qty: 10);
    addVariant(id: 'v_ring_1800', catId: 'cat_silver', itemId: 'item_ring', name: 'Ring @1800', rate: 1800, inc: 180, weight: 8.5, qty: 4); // low stock alert!
    addVariant(id: 'v_payal_daily', catId: 'cat_silver', itemId: 'item_payal', name: 'Daily Wear Payal', rate: 200, unit: 'PAIR', inc: 40, weight: 8.0, qty: 28);
    addVariant(id: 'v_payal_bridal', catId: 'cat_silver', itemId: 'item_payal', name: 'Bridal Heavy Payal', rate: 6800, unit: 'PAIR', va: 5, inc: 400, weight: 45.0, qty: 3); // low stock!
    addVariant(id: 'v_earring_drop', catId: 'cat_silver', itemId: 'item_earrings', name: 'Jhumka Earrings', rate: 2500, unit: 'PAIR', inc: 200, weight: 12.0, qty: 12);
    addVariant(id: 'v_tops_floral', catId: 'cat_artificial', itemId: 'item_tops', name: 'Floral Pearl Tops', rate: 450, unit: 'PAIR', inc: 40, qty: 35);
    addVariant(id: 'v_gold_neck', catId: 'cat_gold', itemId: 'item_gold_necklace', name: '22K Heritage Choker', mode: 'weight', rate: 7200, va: 12, unit: 'GM', inc: 1000, weight: 12.5, qty: 3);
    addVariant(id: 'v_dia_bangle', catId: 'cat_diamond', itemId: 'item_diamond_bangle', name: 'Solitaire Kada', rate: 48000, unit: 'PAIR', inc: 800, weight: 14.0, qty: 5);
    addVariant(id: 'v_mmtc_s50', catId: 'cat_mmtc_silver', itemId: 'item_mmtc_s_coin', name: 'MMTC 50g Silver Coin', rate: 5200, inc: 120, weight: 50, qty: 15);
    addVariant(id: 'v_mmtc_g1', catId: 'cat_mmtc_gold', itemId: 'item_mmtc_g_coin', name: 'MMTC 1g Gold Coin', rate: 7850, inc: 150, weight: 1, qty: 10);

    // 8. Reference Incentive Distribution (Total = 100%)
    incentiveSettings.addAll([
      {'id': 'inc_rm', 'role_code': 'rm', 'role_name': 'RM – Admin', 'item_id': null, 'percentage': 0.0, 'per_piece_amount': 0.0, 'incentive_base': 'variant_pool', 'is_active': true},
      {'id': 'inc_rec', 'role_code': 'receptionist', 'role_name': 'Receptionist', 'item_id': null, 'percentage': 10.0, 'per_piece_amount': 0.0, 'incentive_base': 'variant_pool', 'is_active': true},
      {'id': 'inc_cons', 'role_code': 'consultant', 'role_name': 'Consultant', 'item_id': null, 'percentage': 20.0, 'per_piece_amount': 0.0, 'incentive_base': 'variant_pool', 'is_active': true},
      {'id': 'inc_sales', 'role_code': 'salesman', 'role_name': 'Salesman', 'item_id': null, 'percentage': 50.0, 'per_piece_amount': 0.0, 'incentive_base': 'variant_pool', 'is_active': true},
      {'id': 'inc_help', 'role_code': 'helper', 'role_name': 'Helper', 'item_id': null, 'percentage': 9.5, 'per_piece_amount': 0.0, 'incentive_base': 'variant_pool', 'is_active': true},
      {'id': 'inc_asm', 'role_code': 'assembler', 'role_name': 'Assembler', 'item_id': null, 'percentage': 9.5, 'per_piece_amount': 0.0, 'incentive_base': 'variant_pool', 'is_active': true},
      {'id': 'inc_cash', 'role_code': 'cashier', 'role_name': 'Cashier', 'item_id': null, 'percentage': 1.0, 'per_piece_amount': 0.0, 'incentive_base': 'variant_pool', 'is_active': true},
    ]);

    // 9. Customers & Leads
    customers.addAll([
      {'id': 'cust_mishra', 'name': 'Mishra Ji', 'phone': '9876543210'},
      {'id': 'cust_ritu', 'name': 'Ritu Kapoor', 'phone': '9915188776'},
      {'id': 'cust_anita', 'name': 'Anita Sharma', 'phone': '9814022334'},
      {'id': 'cust_harpreet', 'name': 'Harpreet Gill', 'phone': '9872055441'},
    ]);

    leads.addAll([
      {
        'id': 'lead_1',
        'lead_number': nextLeadNumber(),
        'lead_date': now.toIso8601String(),
        'customer_id': 'cust_ritu',
        'customer_name': 'Ritu Kapoor',
        'customer_phone': '9915188776',
        'requirement': 'Payal',
        'team_id': 'team_jewellery',
        'team_leader_id': 'emp_dolly',
        'rm_id': 'emp_sanjay',
        'receptionist_id': 'emp_sonali',
        'consultant_id': 'emp_neha',
        'salesman_id': 'emp_dolly',
        'helper_id': 'emp_sidharth',
        'assembler_id': 'emp_aman',
        'notes': 'Walk-in asking for bridal & daily wear payal.',
        'status': 'new',
        'history': [
          {'status': 'new', 'note': 'Walk-in created', 'at': now.toIso8601String()},
        ],
      },
      {
        'id': 'lead_2',
        'lead_number': nextLeadNumber(),
        'lead_date': now.subtract(const Duration(hours: 2)).toIso8601String(),
        'customer_id': 'cust_mishra',
        'customer_name': 'Mishra Ji',
        'customer_phone': '9876543210',
        'requirement': 'Ring @1100, Earrings, Payal',
        'team_id': 'team_jewellery',
        'team_leader_id': 'emp_dolly',
        'rm_id': 'emp_sanjay',
        'receptionist_id': 'emp_sonali',
        'consultant_id': 'emp_neha',
        'salesman_id': 'emp_dolly',
        'helper_id': 'emp_sidharth',
        'assembler_id': 'emp_aman',
        'notes': 'Converted to invoice SJ-00001.',
        'status': 'won',
        'history': [
          {'status': 'won', 'note': 'Bill generated', 'at': now.subtract(const Duration(hours: 1)).toIso8601String()},
        ],
      },
      {
        'id': 'lead_3',
        'lead_number': nextLeadNumber(),
        'lead_date': now.subtract(const Duration(days: 1)).toIso8601String(),
        'customer_id': 'cust_harpreet',
        'customer_name': 'Harpreet Gill',
        'customer_phone': '9872055441',
        'requirement': 'Gold Necklace',
        'team_id': 'team_upstairs',
        'team_leader_id': 'emp_iram',
        'rm_id': 'emp_sanjay',
        'receptionist_id': 'emp_sonali',
        'consultant_id': 'emp_neha',
        'salesman_id': 'emp_iram',
        'helper_id': 'emp_sidharth',
        'assembler_id': 'emp_aman',
        'notes': 'Comparing weights with family.',
        'status': 'in_progress',
        'history': [
          {'status': 'in_progress', 'note': 'Follow-up scheduled', 'at': now.subtract(const Duration(days: 1)).toIso8601String()},
        ],
      },
      {
        'id': 'lead_4',
        'lead_number': nextLeadNumber(),
        'lead_date': now.subtract(const Duration(days: 3)).toIso8601String(),
        'customer_id': 'cust_anita',
        'customer_name': 'Anita Sharma',
        'customer_phone': '9814022334',
        'requirement': 'MMTC Gold Coin',
        'team_id': 'team_gifting',
        'team_leader_id': 'emp_neha',
        'salesman_id': 'emp_karan',
        'notes': 'Deferred purchase to next festival.',
        'status': 'lost',
        'history': [
          {'status': 'lost', 'note': 'Price comparison', 'at': now.subtract(const Duration(days: 2)).toIso8601String()},
        ],
      },
    ]);

    // 10. Seed sample bills using real AdminBillingCalculator & AdminIncentiveCalculator
    createStaticBill(
      customerName: 'Mishra Ji',
      customerPhone: '9876543210',
      leadId: 'lead_2',
      rmId: 'emp_sanjay',
      receptionistId: 'emp_sonali',
      consultantId: 'emp_neha',
      cashierId: 'emp_meena',
      itemSpecs: [
        (variantId: 'v_ring_1100', qty: 1.0, wt: 5.5, disc: 0.0, va: 0.0, salesId: 'emp_dolly', helpId: 'emp_sidharth', asmId: 'emp_aman', teamId: 'team_jewellery'),
        (variantId: 'v_earring_drop', qty: 1.0, wt: 12.0, disc: 0.0, va: 0.0, salesId: 'emp_dolly', helpId: 'emp_sidharth', asmId: 'emp_aman', teamId: 'team_jewellery'),
        (variantId: 'v_payal_daily', qty: 1.0, wt: 8.0, disc: 0.0, va: 0.0, salesId: 'emp_dolly', helpId: 'emp_sidharth', asmId: 'emp_aman', teamId: 'team_jewellery'),
      ],
      paymentList: [(method: 'upi', amount: 3914.0, ref: 'UPI-8821')],
      billDate: now.subtract(const Duration(minutes: 45)),
      deductStock: false,
    );

    createStaticBill(
      customerName: 'Anita Sharma',
      customerPhone: '9814022334',
      rmId: 'emp_sanjay',
      receptionistId: 'emp_sonali',
      consultantId: 'emp_neha',
      cashierId: 'emp_meena',
      itemSpecs: [
        (variantId: 'v_mmtc_s50', qty: 2.0, wt: 50.0, disc: 0.0, va: 0.0, salesId: 'emp_karan', helpId: 'emp_sidharth', asmId: 'emp_aman', teamId: 'team_gifting'),
        (variantId: 'v_ring_1500', qty: 1.0, wt: 7.2, disc: 5.0, va: 0.0, salesId: 'emp_karan', helpId: 'emp_sidharth', asmId: 'emp_aman', teamId: 'team_gifting'),
      ],
      paymentList: [(method: 'card', amount: 8000.0, ref: 'CARD-4410')],
      billDate: now.subtract(const Duration(minutes: 20)),
      deductStock: false,
    );
  }

  Map<String, dynamic> createStaticBill({
    required String customerName,
    required String customerPhone,
    String? leadId,
    String? rmId,
    String? receptionistId,
    String? consultantId,
    String? cashierId,
    required List<({
      String variantId,
      double qty,
      double wt,
      double disc,
      double va,
      String? salesId,
      String? helpId,
      String? asmId,
      String? teamId,
    })> itemSpecs,
    required List<({String method, double amount, String ref})> paymentList,
    String notes = '',
    bool roundToNearestRupee = true,
    DateTime? billDate,
    bool deductStock = true,
  }) {
    final now = billDate ?? DateTime.now();
    final billId = _uuid.v4();
    final billNo = nextBillNumber();

    // Upsert customer
    Map<String, dynamic>? cust;
    for (final c in customers) {
      if (c['phone'] == customerPhone.trim()) {
        cust = c;
        break;
      }
    }
    if (cust == null) {
      cust = {
        'id': _uuid.v4(),
        'name': customerName.trim(),
        'phone': customerPhone.trim(),
      };
      customers.add(cust);
    }

    final billItems = <Map<String, dynamic>>[];
    final calcs = <CalculatedBillLine>[];

    final ruleInputs = incentiveSettings
        .where((r) => r['is_active'] == true)
        .map((r) => IncentiveRuleInput(
              roleCode: r['role_code'] as String,
              roleName: r['role_name'] as String,
              itemId: r['item_id'] as String?,
              percentage: (r['percentage'] as num?)?.toDouble() ?? 0,
              perPieceAmount: (r['per_piece_amount'] as num?)?.toDouble() ?? 0,
              incentiveBase: r['incentive_base'] as String? ?? 'variant_pool',
              isActive: r['is_active'] as bool? ?? true,
            ))
        .toList();

    for (final spec in itemSpecs) {
      final v = findById(variants, spec.variantId);
      if (v == null) continue;
      final item = findById(items, v['item_id'] as String?);
      final cat = findById(categories, v['category_id'] as String?);

      final calc = AdminBillingCalculator.calculateLine(
        pricingMode: v['pricing_mode'] as String? ?? 'fixed',
        quantity: spec.qty,
        weightGrams: spec.wt,
        unitPrice: (v['rate'] as num?)?.toDouble() ?? 0,
        discountPercent: spec.disc,
        valueAdditionPercent: spec.va,
        gstPercent: (v['gst_percent'] as num?)?.toDouble() ?? 3,
        incentivePerPiece: (v['incentive_per_piece'] as num?)?.toDouble() ?? 0,
      );
      calcs.add(calc);

      final biId = _uuid.v4();
      billItems.add({
        'id': biId,
        'bill_id': billId,
        'category_id': v['category_id'],
        'item_id': v['item_id'],
        'variant_id': v['id'],
        'category_name': cat?['name'] ?? '',
        'item_name': item?['name'] ?? '',
        'variant_name': v['variant_name'],
        'hsn_code': item?['hsn_code'] ?? '',
        'unit': v['unit'] ?? 'PC',
        'pricing_mode': v['pricing_mode'] ?? 'fixed',
        'quantity': spec.qty,
        'weight_grams': spec.wt,
        'unit_price': v['rate'],
        'gross_amount': calc.grossAmount,
        'discount_percent': spec.disc,
        'discount_amount': calc.discountAmount,
        'value_addition_percent': spec.va,
        'value_addition_amount': calc.valueAdditionAmount,
        'taxable_amount': calc.taxableAmount,
        'gst_percent': v['gst_percent'],
        'gst_amount': calc.gstAmount,
        'final_amount': calc.finalAmount,
        'incentive_pool': calc.incentivePool,
        'salesman_id': spec.salesId,
        'helper_id': spec.helpId,
        'assembler_id': spec.asmId,
        'team_id': spec.teamId,
        'created_at': now.toIso8601String(),
      });

      if (deductStock) {
        final cur = (v['available_qty'] as num?)?.toDouble() ?? 0;
        final nextQty = (cur - spec.qty).clamp(0.0, 9999999.0);
        v['available_qty'] = nextQty;
        final inv = inventory.where((x) => x['variant_id'] == v['id']).firstOrNull;
        if (inv != null) inv['quantity'] = nextQty;
        inventoryTransactions.insert(0, {
          'id': _uuid.v4(),
          'variant_id': v['id'],
          'tx_type': 'sale',
          'quantity_change': -spec.qty,
          'balance_after': nextQty,
          'reference_type': 'bill',
          'notes': 'Sold on $billNo',
          'created_at': now.toIso8601String(),
        });
      }

      // Auto-calculate incentives using configurable rules
      final assigned = <String, ({String id, String name})>{};
      void addRole(String code, String? eid) {
        final e = findById(employees, eid);
        if (e != null) {
          assigned[code] = (id: e['id'] as String, name: e['full_name'] as String);
        }
      }

      addRole('rm', rmId);
      addRole('receptionist', receptionistId);
      addRole('consultant', consultantId);
      addRole('cashier', cashierId);
      addRole('salesman', spec.salesId);
      addRole('helper', spec.helpId);
      addRole('assembler', spec.asmId);

      final shares = AdminIncentiveCalculator.distributeForBillItem(
        rules: ruleInputs,
        assignedByRole: assigned,
        itemId: v['item_id'] as String?,
        quantity: spec.qty,
        incentivePool: calc.incentivePool,
        taxableAmount: calc.taxableAmount,
        finalAmount: calc.finalAmount,
      );
      final team = findById(teams, spec.teamId);
      for (final s in shares) {
        incentiveTransactions.insert(0, {
          'id': _uuid.v4(),
          'bill_id': billId,
          'bill_item_id': biId,
          'bill_number': billNo,
          'employee_id': s.employeeId,
          'employee_name': s.employeeName,
          'role_code': s.roleCode,
          'role_name': s.roleName,
          'team_id': spec.teamId,
          'team_name': team?['name'] ?? '',
          'item_id': v['item_id'],
          'item_name': item?['name'] ?? '',
          'category_id': v['category_id'],
          'category_name': cat?['name'] ?? '',
          'base_amount': s.baseAmount,
          'percentage_applied': s.percentageApplied,
          'amount': s.amount,
          'status': 'pending',
          'created_at': now.toIso8601String(),
        });
      }
    }

    final summary = AdminBillingCalculator.summarize(
      calcs,
      roundToNearestRupee: roundToNearestRupee,
    );
    final paidTotal = paymentList.fold(0.0, (s, p) => s + p.amount);
    final payStatus = paidTotal >= summary.finalAmount - 0.01
        ? 'paid'
        : paidTotal > 0
            ? 'partial'
            : 'unpaid';

    final billPayments = <Map<String, dynamic>>[];
    for (final p in paymentList) {
      if (p.amount <= 0) continue;
      final pm = {
        'id': _uuid.v4(),
        'bill_id': billId,
        'method': p.method,
        'amount': p.amount,
        'reference_no': p.ref,
        'paid_at': now.toIso8601String(),
      };
      billPayments.add(pm);
      payments.insert(0, pm);
    }

    final bill = {
      'id': billId,
      'bill_number': billNo,
      'bill_date': now.toIso8601String(),
      'lead_id': leadId,
      'customer_id': cust['id'],
      'customer_name': customerName.trim(),
      'customer_phone': customerPhone.trim(),
      'rm_id': rmId,
      'receptionist_id': receptionistId,
      'consultant_id': consultantId,
      'cashier_id': cashierId,
      'subtotal': summary.subtotal,
      'total_discount': summary.totalDiscount,
      'total_value_addition': summary.totalValueAddition,
      'taxable_amount': summary.taxableAmount,
      'gst_amount': summary.gstAmount,
      'round_off': summary.roundOff,
      'final_amount': summary.finalAmount,
      'paid_amount': paidTotal,
      'payment_status': payStatus,
      'status': 'confirmed',
      'notes': notes.trim(),
      'bill_items': billItems,
      'payments': billPayments,
    };
    bills.insert(0, bill);

    if (leadId != null) {
      final lead = findById(leads, leadId);
      if (lead != null) lead['status'] = 'won';
    }
    return bill;
  }
}
