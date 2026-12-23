// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'package:flutter/material.dart';
// import 'package:flutter_riverpod/flutter_riverpod.dart';
//
// import '../../core/theme/app_theme.dart';
// import '../../core/utils/formatters.dart';
// import '../../models/core_models.dart';
// import '../../models/enums.dart';
// import '../../providers/app_provider.dart';
//
// class LeadFormScreen extends ConsumerStatefulWidget {
//   final Lead? existingLead;
//   const LeadFormScreen({super.key, this.existingLead});
//
//   @override
//   ConsumerState<LeadFormScreen> createState() => _LeadFormScreenState();
// }
//
// class _LeadFormScreenState extends ConsumerState<LeadFormScreen> {
//   final _formKey = GlobalKey<FormState>();
//   final _nameCtrl = TextEditingController();
//   final _phoneCtrl = TextEditingController();
//   final _addressCtrl = TextEditingController();
//   final _customReqCtrl = TextEditingController();
//   final _noteCtrl = TextEditingController();
//
//   final Set<String> _selectedReqs = {};
//   final List<String> _presetReqs = const [
//     'Payal',
//     'Ring',
//     'Earrings',
//     'Tops',
//     'Necklace',
//     'Bangles',
//     'Gold Jewellery',
//     'Silver Jewellery',
//     'Diamond',
//   ];
//
//   String? _teamId;
//   String? _receptionistId;
//   String? _inchargeId;
//   String? _consultantId;
//   String? _salesmanId;
//   String? _helperId;
//   String? _assemblerId;
//   LeadStatus _status = LeadStatus.assigned;
//   DateTime? _followUpDate;
//
//   bool get _isEdit => widget.existingLead != null;
//
//   @override
//   void initState() {
//     super.initState();
//     final state = ref.read(appStateProvider);
//     if (_isEdit) {
//       final l = widget.existingLead!;
//       _nameCtrl.text = l.customerName;
//       _phoneCtrl.text = l.customerPhone;
//       _addressCtrl.text = l.customerAddress;
//       _selectedReqs.addAll(l.requirements);
//       _teamId = l.assignment.teamId;
//       _receptionistId = l.assignment.receptionistId;
//       _inchargeId = l.assignment.inchargeId;
//       _consultantId = l.assignment.consultantId;
//       _salesmanId = l.assignment.salesmanId;
//       _helperId = l.assignment.helperId;
//       _assemblerId = l.assignment.assemblerId;
//       _status = l.status;
//       _followUpDate = l.followUpDate;
//     } else if (state.teams.isNotEmpty) {
//       _applyTeamDefaults(state.teams.first);
//     }
//   }
//
//   void _applyTeamDefaults(Team team) {
//     _teamId = team.id;
//     _inchargeId = team.defaultInchargeId;
//     _consultantId = team.defaultConsultantId;
//     _salesmanId = team.defaultSalesmanId;
//     _helperId = team.defaultHelperId;
//     _assemblerId = team.defaultAssemblerId;
//   }
//
//   @override
//   void dispose() {
//     _nameCtrl.dispose();
//     _phoneCtrl.dispose();
//     _addressCtrl.dispose();
//     _customReqCtrl.dispose();
//     _noteCtrl.dispose();
//     super.dispose();
//   }
//
//   void _addCustomRequirement() {
//     final val = _customReqCtrl.text.trim();
//     if (val.isEmpty) return;
//     setState(() {
//       _selectedReqs.add(val);
//       _customReqCtrl.clear();
//     });
//   }
//
//   void _save() {
//     if (!_formKey.currentState!.validate()) return;
//     if (_selectedReqs.isEmpty) {
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('Select at least one customer requirement.')),
//       );
//       return;
//     }
//
//     final state = ref.read(appStateProvider);
//     final team = state.findTeam(_teamId);
//     final assignment = RoleAssignmentSnapshot(
//       teamId: team?.id,
//       teamName: team?.name,
//       receptionistId: _receptionistId,
//       receptionistName: state.findEmployee(_receptionistId)?.name,
//       inchargeId: _inchargeId,
//       inchargeName: state.findEmployee(_inchargeId)?.name,
//       consultantId: _consultantId,
//       consultantName: state.findEmployee(_consultantId)?.name,
//       salesmanId: _salesmanId,
//       salesmanName: state.findEmployee(_salesmanId)?.name,
//       helperId: _helperId,
//       helperName: state.findEmployee(_helperId)?.name,
//       assemblerId: _assemblerId,
//       assemblerName: state.findEmployee(_assemblerId)?.name,
//     );
//
//     final notifier = ref.read(appStateProvider.notifier);
//     if (_isEdit) {
//       notifier.updateLead(
//         widget.existingLead!.copyWith(
//           customerName: _nameCtrl.text.trim(),
//           customerPhone: _phoneCtrl.text.trim(),
//           customerAddress: _addressCtrl.text.trim(),
//           requirements: _selectedReqs.toList(),
//           assignment: assignment,
//           status: _status,
//           followUpDate: _followUpDate,
//         ),
//       );
//       ScaffoldMessenger.of(context).showSnackBar(
//         const SnackBar(content: Text('Lead updated successfully.')),
//       );
//     } else {
//       final created = notifier.createLead(
//         customerName: _nameCtrl.text.trim(),
//         customerPhone: _phoneCtrl.text.trim(),
//         customerAddress: _addressCtrl.text.trim(),
//         requirements: _selectedReqs.toList(),
//         assignment: assignment,
//         status: _status,
//         followUpDate: _followUpDate,
//         initialNote: _noteCtrl.text.trim(),
//       );
//       ScaffoldMessenger.of(context).showSnackBar(
//         SnackBar(content: Text('Walk-in Lead ${created.leadNo} created!')),
//       );
//     }
//     Navigator.of(context).pop();
//   }
//
//   @override
//   Widget build(BuildContext context) {
//     final state = ref.watch(appStateProvider);
//     final activeStaff = state.employees.where((e) => e.active).toList();
//
//     Widget staffDropdown({
//       required String label,
//       required String? value,
//       required ValueChanged<String?> onChanged,
//       StaffRole? preferredRole,
//     }) {
//       // Show matching role first, then all other active staff
//       final sorted = [...activeStaff]..sort((a, b) {
//           final aMatch = a.role == preferredRole ? 0 : 1;
//           final bMatch = b.role == preferredRole ? 0 : 1;
//           if (aMatch != bMatch) return aMatch.compareTo(bMatch);
//           return a.name.compareTo(b.name);
//         });
//       return DropdownButtonFormField<String?>(
//         initialValue: sorted.any((e) => e.id == value) ? value : null,
//         decoration: InputDecoration(labelText: label),
//         items: [
//           const DropdownMenuItem<String?>(
//             value: null,
//             child: Text('Not Assigned'),
//           ),
//           ...sorted.map(
//             (e) => DropdownMenuItem<String?>(
//               value: e.id,
//               child: Text('${e.name} (${e.role.label})'),
//             ),
//           ),
//         ],
//         onChanged: onChanged,
//       );
//     }
//
//     return Scaffold(
//       appBar: AppBar(
//         title: Text(_isEdit ? 'Edit Lead' : 'New Customer Walk-in'),
//       ),
//       body: Form(
//         key: _formKey,
//         child: ListView(
//           padding: const EdgeInsets.all(14),
//           children: [
//             Card(
//               child: Padding(
//                 padding: const EdgeInsets.all(14),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     const Text(
//                       '1. Customer Details',
//                       style: TextStyle(
//                         fontSize: 15,
//                         fontWeight: FontWeight.w700,
//                         color: AppColors.emeraldDark,
//                       ),
//                     ),
//                     const SizedBox(height: 12),
//                     TextFormField(
//                       controller: _nameCtrl,
//                       decoration: const InputDecoration(
//                         labelText: 'Customer Name *',
//                         prefixIcon: Icon(Icons.person_outline),
//                       ),
//                       validator: (v) => (v == null || v.trim().isEmpty)
//                           ? 'Enter customer name'
//                           : null,
//                     ),
//                     const SizedBox(height: 12),
//                     TextFormField(
//                       controller: _phoneCtrl,
//                       keyboardType: TextInputType.phone,
//                       decoration: const InputDecoration(
//                         labelText: 'Mobile Number *',
//                         prefixIcon: Icon(Icons.phone_outlined),
//                       ),
//                       validator: (v) => (v == null || v.trim().length < 8)
//                           ? 'Enter valid mobile number'
//                           : null,
//                     ),
//                     const SizedBox(height: 12),
//                     TextFormField(
//                       controller: _addressCtrl,
//                       decoration: const InputDecoration(
//                         labelText: 'Address / Area (Optional)',
//                         prefixIcon: Icon(Icons.location_on_outlined),
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//             ),
//             const SizedBox(height: 12),
//             Card(
//               child: Padding(
//                 padding: const EdgeInsets.all(14),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     const Text(
//                       '2. Punch Requirement',
//                       style: TextStyle(
//                         fontSize: 15,
//                         fontWeight: FontWeight.w700,
//                         color: AppColors.emeraldDark,
//                       ),
//                     ),
//                     const SizedBox(height: 10),
//                     Wrap(
//                       spacing: 8,
//                       runSpacing: 8,
//                       children: {
//                         ..._presetReqs,
//                         ..._selectedReqs,
//                       }.map((req) {
//                         final selected = _selectedReqs.contains(req);
//                         return FilterChip(
//                           label: Text(req),
//                           selected: selected,
//                           selectedColor: AppColors.goldSoft,
//                           checkmarkColor: AppColors.goldDark,
//                           onSelected: (val) => setState(() {
//                             if (val) {
//                               _selectedReqs.add(req);
//                             } else {
//                               _selectedReqs.remove(req);
//                             }
//                           }),
//                         );
//                       }).toList(),
//                     ),
//                     const SizedBox(height: 10),
//                     Row(
//                       children: [
//                         Expanded(
//                           child: TextField(
//                             controller: _customReqCtrl,
//                             decoration: const InputDecoration(
//                               hintText: 'Add custom requirement...',
//                             ),
//                             onSubmitted: (_) => _addCustomRequirement(),
//                           ),
//                         ),
//                         const SizedBox(width: 8),
//                         FilledButton.tonal(
//                           onPressed: _addCustomRequirement,
//                           child: const Text('Add'),
//                         ),
//                       ],
//                     ),
//                   ],
//                 ),
//               ),
//             ),
//             const SizedBox(height: 12),
//             Card(
//               child: Padding(
//                 padding: const EdgeInsets.all(14),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     const Text(
//                       '3. Assign Team & Employees',
//                       style: TextStyle(
//                         fontSize: 15,
//                         fontWeight: FontWeight.w700,
//                         color: AppColors.emeraldDark,
//                       ),
//                     ),
//                     const SizedBox(height: 12),
//                     DropdownButtonFormField<String?>(
//                       initialValue: _teamId,
//                       decoration: const InputDecoration(
//                         labelText: 'Showroom Team',
//                         prefixIcon: Icon(Icons.groups_outlined),
//                       ),
//                       items: state.teams
//                           .map(
//                             (t) => DropdownMenuItem<String?>(
//                               value: t.id,
//                               child: Text(t.name),
//                             ),
//                           )
//                           .toList(),
//                       onChanged: (val) {
//                         final team = state.findTeam(val);
//                         setState(() {
//                           if (team != null) _applyTeamDefaults(team);
//                         });
//                       },
//                     ),
//                     const SizedBox(height: 12),
//                     staffDropdown(
//                       label: 'Incharge',
//                       value: _inchargeId,
//                       preferredRole: StaffRole.incharge,
//                       onChanged: (v) => setState(() => _inchargeId = v),
//                     ),
//                     const SizedBox(height: 10),
//                     staffDropdown(
//                       label: 'Consultant',
//                       value: _consultantId,
//                       preferredRole: StaffRole.consultant,
//                       onChanged: (v) => setState(() => _consultantId = v),
//                     ),
//                     const SizedBox(height: 10),
//                     staffDropdown(
//                       label: 'Salesman',
//                       value: _salesmanId,
//                       preferredRole: StaffRole.salesman,
//                       onChanged: (v) => setState(() => _salesmanId = v),
//                     ),
//                     const SizedBox(height: 10),
//                     staffDropdown(
//                       label: 'Helper',
//                       value: _helperId,
//                       preferredRole: StaffRole.helper,
//                       onChanged: (v) => setState(() => _helperId = v),
//                     ),
//                     const SizedBox(height: 10),
//                     staffDropdown(
//                       label: 'Assembler',
//                       value: _assemblerId,
//                       preferredRole: StaffRole.assembler,
//                       onChanged: (v) => setState(() => _assemblerId = v),
//                     ),
//                     const SizedBox(height: 10),
//                     staffDropdown(
//                       label: 'Receptionist (Optional)',
//                       value: _receptionistId,
//                       preferredRole: StaffRole.receptionist,
//                       onChanged: (v) => setState(() => _receptionistId = v),
//                     ),
//                   ],
//                 ),
//               ),
//             ),
//             const SizedBox(height: 12),
//             Card(
//               child: Padding(
//                 padding: const EdgeInsets.all(14),
//                 child: Column(
//                   crossAxisAlignment: CrossAxisAlignment.start,
//                   children: [
//                     const Text(
//                       '4. Status & Follow-up',
//                       style: TextStyle(
//                         fontSize: 15,
//                         fontWeight: FontWeight.w700,
//                         color: AppColors.emeraldDark,
//                       ),
//                     ),
//                     const SizedBox(height: 12),
//                     DropdownButtonFormField<LeadStatus>(
//                       initialValue: _status,
//                       decoration: const InputDecoration(labelText: 'Lead Status'),
//                       items: LeadStatus.values
//                           .map(
//                             (s) => DropdownMenuItem(
//                               value: s,
//                               child: Text(s.label),
//                             ),
//                           )
//                           .toList(),
//                       onChanged: (v) {
//                         if (v != null) setState(() => _status = v);
//                       },
//                     ),
//                     const SizedBox(height: 10),
//                     ListTile(
//                       contentPadding: EdgeInsets.zero,
//                       leading: const Icon(Icons.calendar_today_outlined),
//                       title: Text(
//                         _followUpDate == null
//                             ? 'Set Follow-up Date (Optional)'
//                             : 'Follow-up: ${AppFormat.date(_followUpDate!)}',
//                       ),
//                       trailing: _followUpDate != null
//                           ? IconButton(
//                               icon: const Icon(Icons.clear),
//                               onPressed: () =>
//                                   setState(() => _followUpDate = null),
//                             )
//                           : null,
//                       onTap: () async {
//                         final picked = await showDatePicker(
//                           context: context,
//                           firstDate: DateTime.now()
//                               .subtract(const Duration(days: 1)),
//                           lastDate:
//                               DateTime.now().add(const Duration(days: 180)),
//                           initialDate: _followUpDate ??
//                               DateTime.now().add(const Duration(days: 1)),
//                         );
//                         if (picked != null) {
//                           setState(() => _followUpDate = picked);
//                         }
//                       },
//                     ),
//                     if (!_isEdit) ...[
//                       const SizedBox(height: 6),
//                       TextField(
//                         controller: _noteCtrl,
//                         maxLines: 2,
//                         decoration: const InputDecoration(
//                           labelText: 'Initial Note / Preference',
//                           hintText: 'e.g. Wants lightweight daily wear payal',
//                         ),
//                       ),
//                     ],
//                   ],
//                 ),
//               ),
//             ),
//             const SizedBox(height: 18),
//             FilledButton.icon(
//               onPressed: _save,
//               icon: const Icon(Icons.check_circle_outline),
//               label: Text(_isEdit ? 'Save Changes' : 'Save Walk-in Lead'),
//             ),
//             const SizedBox(height: 24),
//           ],
//         ),
//       ),
//     );
//   }
// }
