import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/storage_upload_service.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/responsive.dart';
import '../../shared/admin_shell.dart';
import '../auth/auth_provider.dart';
import '../auth/auth_repository.dart';
import '../roles/roles_screen.dart';
import 'employee_model.dart';
import 'employees_repository.dart';

/// Create / Edit Employee Account form with all optional fields:
/// Name, Phone, Gender, Access Type, Role, Password & Re-enter Password,
/// Present Address + State, Permanent Address + State ("Same as above"),
/// Aadhaar & PAN numbers + Front/Back image uploads, Photo upload,
/// Gender-based Wife/Husband phone, Father/Mother/Brother/Sister phones,
/// Left side & Right side phone numbers.
class EmployeeFormScreen extends ConsumerStatefulWidget {
  final EmployeeModel? existing;
  final bool isSelfSignup;
  const EmployeeFormScreen({
    super.key,
    this.existing,
    this.isSelfSignup = false,
  });

  @override
  ConsumerState<EmployeeFormScreen> createState() => _EmployeeFormScreenState();
}

class _EmployeeFormScreenState extends ConsumerState<EmployeeFormScreen> {
  static const List<String> _genders = ['Male', 'Female', 'Other'];
  static const List<String> _accessTypes = [
    'admin',
    'management',
    'front_desk',
    'sales',
    'support',
    'billing',
    'staff',
  ];

  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  final _uploader = const StorageUploadService();

  // Basic & Account
  late final TextEditingController _nameCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _futureUserCtrl;
  late final TextEditingController _passwordCtrl;
  late final TextEditingController _rePasswordCtrl;

  // Address
  late final TextEditingController _presentAddrCtrl;
  late final TextEditingController _permAddrCtrl;

  // KYC
  late final TextEditingController _aadhaarCtrl;
  late final TextEditingController _panCtrl;

  // Family & Neighbour Phones
  late final TextEditingController _wifePhoneCtrl;
  late final TextEditingController _husbandPhoneCtrl;
  late final TextEditingController _fatherPhoneCtrl;
  late final TextEditingController _motherPhoneCtrl;
  late final TextEditingController _brotherPhoneCtrl;
  late final TextEditingController _sisterPhoneCtrl;
  late final TextEditingController _leftPhoneCtrl;
  late final TextEditingController _rightPhoneCtrl;
  late final TextEditingController _villageLeftPhoneCtrl;
  late final TextEditingController _villageRightPhoneCtrl;

  String? _roleId;
  String _accessType = 'staff';
  String _gender = 'Male';
  String _presentState = 'Chandigarh';
  String _presentCity = 'Chandigarh';
  String _permState = 'Chandigarh';
  String _permCity = 'Chandigarh';
  bool _sameAsPresent = false;
  bool _obscurePass = true;
  bool _obscureRePass = true;

  // Uploads
  String? _photoPath;
  String? _aadhaarFrontPath;
  String? _aadhaarBackPath;
  String? _panFrontPath;
  String? _panBackPath;

  bool _isActive = true;
  bool _saving = false;
  String? _uploadingLabel;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    final extra = _decodeExtra(e?.emergencyContactRelation);

    _nameCtrl = TextEditingController(text: e?.fullName ?? '');
    _codeCtrl = TextEditingController(text: e?.employeeCode ?? '');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _futureUserCtrl = TextEditingController(text: e?.futureUsername ?? '');
    _passwordCtrl = TextEditingController(text: e?.futurePasswordNote ?? '');
    _rePasswordCtrl = TextEditingController(text: e?.futurePasswordNote ?? '');

    _presentAddrCtrl = TextEditingController(text: e?.presentAddress ?? '');
    _permAddrCtrl = TextEditingController(text: e?.permanentAddress ?? '');

    _aadhaarCtrl = TextEditingController(text: e?.aadhaarNumber ?? '');
    _panCtrl = TextEditingController(text: e?.panNumber ?? '');

    _wifePhoneCtrl = TextEditingController(
      text: extra['wife_phone'] as String? ?? '',
    );
    _husbandPhoneCtrl = TextEditingController(
      text: extra['husband_phone'] as String? ?? '',
    );
    _fatherPhoneCtrl = TextEditingController(
      text: extra['father_phone'] as String? ?? '',
    );
    _motherPhoneCtrl = TextEditingController(
      text: extra['mother_phone'] as String? ?? '',
    );
    _brotherPhoneCtrl = TextEditingController(
      text: extra['brother_phone'] as String? ?? '',
    );
    _sisterPhoneCtrl = TextEditingController(
      text: extra['sister_phone'] as String? ?? '',
    );
    _leftPhoneCtrl = TextEditingController(
      text: extra['left_phone'] as String? ?? '',
    );
    _rightPhoneCtrl = TextEditingController(
      text: extra['right_phone'] as String? ?? '',
    );
    _villageLeftPhoneCtrl = TextEditingController(
      text: extra['village_left_phone'] as String? ?? '',
    );
    _villageRightPhoneCtrl = TextEditingController(
      text: extra['village_right_phone'] as String? ?? '',
    );

    _roleId = e?.roleId;
    _accessType = (extra['access_type'] as String?) ?? 'staff';
    _gender = (extra['gender'] as String?) ?? 'Male';
    _presentState = AppConstants.indianStates.contains(e?.presentState)
        ? e!.presentState
        : 'Chandigarh';
    final savedPresentCity = extra['present_city'] as String?;
    final presentCities = AppConstants.citiesForState(_presentState);
    _presentCity =
        (savedPresentCity != null && presentCities.contains(savedPresentCity))
        ? savedPresentCity
        : presentCities.first;

    final savedPermState = extra['perm_state'] as String?;
    _permState =
        (savedPermState != null &&
            AppConstants.indianStates.contains(savedPermState))
        ? savedPermState
        : _presentState;
    final savedPermCity = extra['perm_city'] as String?;
    final permCities = AppConstants.citiesForState(_permState);
    _permCity = (savedPermCity != null && permCities.contains(savedPermCity))
        ? savedPermCity
        : permCities.first;

    _sameAsPresent = extra['same_as_present'] as bool? ?? false;

    _photoPath = e?.photoUrl;
    _aadhaarFrontPath = e?.aadhaarDocUrl;
    _aadhaarBackPath = extra['aadhaar_back'] as String?;
    _panFrontPath = e?.panDocUrl;
    _panBackPath = extra['pan_back'] as String?;
    _isActive = e?.isActive ?? true;
  }

  Map<String, dynamic> _decodeExtra(String? raw) {
    if (raw == null || raw.trim().isEmpty) return {};
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) return decoded;
    } catch (_) {}
    return {};
  }

  @override
  void dispose() {
    for (final c in [
      _nameCtrl,
      _codeCtrl,
      _phoneCtrl,
      _futureUserCtrl,
      _passwordCtrl,
      _rePasswordCtrl,
      _presentAddrCtrl,
      _permAddrCtrl,
      _aadhaarCtrl,
      _panCtrl,
      _wifePhoneCtrl,
      _husbandPhoneCtrl,
      _fatherPhoneCtrl,
      _motherPhoneCtrl,
      _brotherPhoneCtrl,
      _sisterPhoneCtrl,
      _leftPhoneCtrl,
      _rightPhoneCtrl,
      _villageLeftPhoneCtrl,
      _villageRightPhoneCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickAndUpload({
    required String folder,
    required String target,
    required String label,
  }) async {
    final source = await showModalBottomSheet<ImageSource>(
      context: context,
      backgroundColor: AdminColors.surface,
      shape: const RoundedRectangleBorder(
        borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
      ),
      builder: (ctx) => SafeArea(
        child: Padding(
          padding: const EdgeInsets.symmetric(vertical: 10),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    label,
                    style: const TextStyle(
                      fontSize: 15,
                      fontWeight: FontWeight.w800,
                      color: AdminColors.charcoal,
                    ),
                  ),
                ),
              ),
              ListTile(
                leading: const Icon(
                  Icons.camera_alt_outlined,
                  color: AdminColors.goldDark,
                ),
                title: const Text('Camera'),
                onTap: () => Navigator.of(ctx).pop(ImageSource.camera),
              ),
              ListTile(
                leading: const Icon(
                  Icons.photo_library_outlined,
                  color: AdminColors.goldDark,
                ),
                title: const Text('Gallery'),
                onTap: () => Navigator.of(ctx).pop(ImageSource.gallery),
              ),
            ],
          ),
        ),
      ),
    );
    if (source == null) return;
    final file = await _picker.pickImage(source: source, imageQuality: 78);
    if (file == null) return;
    setState(() => _uploadingLabel = label);
    try {
      final bytes = await file.readAsBytes();
      final path = await _uploader.uploadEmployeeFile(
        folder: folder,
        fileName: file.name,
        bytes: bytes,
      );
      setState(() {
        switch (target) {
          case 'photo':
            _photoPath = path;
          case 'aadhaar_front':
            _aadhaarFrontPath = path;
          case 'aadhaar_back':
            _aadhaarBackPath = path;
          case 'pan_front':
            _panFrontPath = path;
          case 'pan_back':
            _panBackPath = path;
        }
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('$label uploaded to Supabase Storage.')),
        );
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(SupabaseService.readableError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _uploadingLabel = null);
    }
  }

  Future<void> _save() async {
    if (!_formKey.currentState!.validate()) return;

    // Only validate password mismatch if user typed passwords
    if (_passwordCtrl.text.isNotEmpty || _rePasswordCtrl.text.isNotEmpty) {
      if (_passwordCtrl.text != _rePasswordCtrl.text) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text('Password and Re-enter Password do not match.'),
          ),
        );
        return;
      }
    }

    if (_sameAsPresent) {
      _permAddrCtrl.text = _presentAddrCtrl.text;
      _permState = _presentState;
      _permCity = _presentCity;
    }

    // Store extended optional fields cleanly as JSON without altering DB schema
    final extraJson = jsonEncode({
      'access_type': _accessType,
      'gender': _gender,
      'present_city': _presentCity,
      'perm_state': _permState,
      'perm_city': _permCity,
      'same_as_present': _sameAsPresent,
      'wife_phone': _gender == 'Male' ? _wifePhoneCtrl.text.trim() : '',
      'husband_phone': _gender == 'Female' ? _husbandPhoneCtrl.text.trim() : '',
      'father_phone': _fatherPhoneCtrl.text.trim(),
      'mother_phone': _motherPhoneCtrl.text.trim(),
      'brother_phone': _brotherPhoneCtrl.text.trim(),
      'sister_phone': _sisterPhoneCtrl.text.trim(),
      'left_phone': _leftPhoneCtrl.text.trim(),
      'right_phone': _rightPhoneCtrl.text.trim(),
      'village_left_phone': _villageLeftPhoneCtrl.text.trim(),
      'village_right_phone': _villageRightPhoneCtrl.text.trim(),
      'aadhaar_back': _aadhaarBackPath,
      'pan_back': _panBackPath,
    });

    final fallbackEmergPhone = _fatherPhoneCtrl.text.trim().isNotEmpty
        ? _fatherPhoneCtrl.text.trim()
        : (_wifePhoneCtrl.text.trim().isNotEmpty
              ? _wifePhoneCtrl.text.trim()
              : _husbandPhoneCtrl.text.trim());

    setState(() => _saving = true);
    try {
      final cleanPhone = _phoneCtrl.text.replaceAll(RegExp(r'\D'), '');
      final pass = _passwordCtrl.text.trim();
      final enteredName = _nameCtrl.text.trim();

      if (enteredName.isNotEmpty) {
        final cached = ref.read(employeesListProvider).value ?? const [];
        final localDup = cached.any(
          (e) =>
              e.id != widget.existing?.id &&
              e.fullName.trim().toLowerCase() == enteredName.toLowerCase(),
        );
        bool dbDup = false;
        if (!localDup) {
          try {
            final rows = await SupabaseService.client
                .from('employees')
                .select('id')
                .ilike('full_name', enteredName)
                .limit(2);
            dbDup = (rows as List).any(
              (r) => (r as Map)['id'] != widget.existing?.id,
            );
          } catch (_) {}
        }
        if (localDup || dbDup) {
          throw Exception(
            'Name "$enteredName" already exists. Please use another name.',
          );
        }
      }

      if (widget.isSelfSignup) {
        if (cleanPhone.length != 10) {
          throw Exception('Please enter a 10-digit phone number.');
        }
        if (pass.length < 6) {
          throw Exception('Password must be at least 6 characters.');
        }
        await SupabaseService.client.rpc(
          'submit_staff_signup',
          params: {
            'p_full_name': _nameCtrl.text.trim(),
            'p_phone': cleanPhone,
            'p_password': pass,
            'p_username': _futureUserCtrl.text.trim(),
            'p_present_address': _presentAddrCtrl.text.trim(),
            'p_present_state': _presentState,
            'p_permanent_address': _permAddrCtrl.text.trim(),
            'p_aadhaar_number': _aadhaarCtrl.text.trim(),
            'p_pan_number': _panCtrl.text.trim().toUpperCase(),
            'p_extra_json': extraJson,
          },
        );
        if (mounted) {
          await showDialog<void>(
            context: context,
            builder: (ctx) => AlertDialog(
              title: const Text('Account Submitted'),
              content: const Text(
                'Your account has been sent to the Admin for review. Once approved and assigned an Access Type, you can sign in with your 10-digit phone number and password.',
              ),
              actions: [
                FilledButton(
                  onPressed: () => Navigator.of(ctx).pop(),
                  child: const Text('OK'),
                ),
              ],
            ),
          );
          if (mounted) Navigator.of(context).pop();
        }
        return;
      }

      final savedId = await ref
          .read(employeesRepositoryProvider)
          .save(
            id: widget.existing?.id,
            employee: EmployeeModel(
              id: widget.existing?.id ?? '',
              employeeCode: _codeCtrl.text,
              fullName: _nameCtrl.text.trim().isEmpty
                  ? 'Unnamed Staff'
                  : _nameCtrl.text.trim(),
              photoUrl: _photoPath,
              futureUsername: _futureUserCtrl.text,
              futurePasswordNote: _passwordCtrl.text,
              roleId: _roleId,
              phone: _phoneCtrl.text.trim(),
              presentAddress: _presentAddrCtrl.text,
              presentState: _presentState,
              permanentAddress: _permAddrCtrl.text,
              aadhaarNumber: _aadhaarCtrl.text,
              aadhaarDocUrl: _aadhaarFrontPath,
              panNumber: _panCtrl.text,
              panDocUrl: _panFrontPath,
              emergencyContactName: widget.existing?.emergencyContactName ?? '',
              emergencyContactPhone: fallbackEmergPhone,
              emergencyContactRelation: extraJson,
              isActive: _isActive,
            ),
          );

      // Provision Staff login when >=6 char password is provided (with 10-digit phone OR without phone)
      if (pass.length >= 6) {
        final staffName = _nameCtrl.text.trim().isEmpty
            ? 'Unnamed Staff'
            : _nameCtrl.text.trim();
        if (cleanPhone.length == 10) {
          await SupabaseService.client.rpc(
            'sync_staff_auth_login',
            params: {
              'p_employee_id': savedId,
              'p_phone': cleanPhone,
              'p_password': pass,
            },
          );
          await StaffLoginDirectory.put(
            staffName,
            AuthRepository.staffEmailFromPhone(cleanPhone),
          );
        } else if (cleanPhone.isEmpty) {
          final authKey = savedId.hashCode
              .abs()
              .toString()
              .padLeft(10, '9')
              .substring(0, 10);
          final authEmail = AuthRepository.staffEmailFromPhone(authKey);
          await SupabaseService.client.rpc(
            'sync_staff_auth_login',
            params: {
              'p_employee_id': savedId,
              'p_phone': authKey,
              'p_password': pass,
            },
          );
          await SupabaseService.client
              .from('employees')
              .update({
                'phone': '',
                'future_username': authEmail,
              })
              .eq('id', savedId);
          await StaffLoginDirectory.put(staffName, authEmail);
        }
      }

      ref.invalidate(employeesListProvider);
      if (mounted) Navigator.of(context).pop();
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(SupabaseService.readableError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  Widget _phoneField(TextEditingController ctrl, String label) {
    return TextFormField(
      controller: ctrl,
      keyboardType: TextInputType.phone,
      autovalidateMode: AutovalidateMode.onUserInteraction,
      inputFormatters: [
        FilteringTextInputFormatter.digitsOnly,
        LengthLimitingTextInputFormatter(10),
      ],
      decoration: InputDecoration(
        labelText: label,
        hintText: '10-digit (Optional)',
      ),
      validator: (value) {
        final digits = (value ?? '').trim();
        if (digits.isEmpty) return null; // Optional
        if (digits.length != 10) {
          return 'Enter exactly 10 digits';
        }
        return null;
      },
    );
  }

  Widget _uploadButton({
    required String label,
    required String? path,
    required String folder,
    required String target,
    IconData icon = Icons.upload_file_outlined,
  }) {
    final uploaded = path != null && path.isNotEmpty;
    return OutlinedButton.icon(
      onPressed: () =>
          _pickAndUpload(folder: folder, target: target, label: label),
      icon: Icon(
        uploaded ? Icons.check_circle_outline_rounded : icon,
        size: 18,
        color: uploaded ? AdminColors.success : AdminColors.charcoal,
      ),
      label: Text(
        uploaded ? '$label ✓' : label,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
        style: TextStyle(
          fontSize: 12.5,
          color: uploaded ? AdminColors.success : AdminColors.charcoal,
        ),
      ),
    );
  }

  Future<void> _deleteEmployee() async {
    final existing = widget.existing;
    if (existing == null) return;
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Delete Staff User?'),
        content: Text(
          'Are you sure you want to permanently delete "${existing.fullName}"?',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(false),
            child: const Text('Cancel'),
          ),
          FilledButton(
            style: FilledButton.styleFrom(backgroundColor: AdminColors.danger),
            onPressed: () => Navigator.of(ctx).pop(true),
            child: const Text('Delete'),
          ),
        ],
      ),
    );
    if (ok != true) return;
    setState(() => _saving = true);
    try {
      await ref.read(employeesRepositoryProvider).deleteEmployee(existing.id);
      ref.invalidate(employeesListProvider);
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('${existing.fullName} deleted.')),
        );
        Navigator.of(context).pop();
      }
    } catch (e) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(SupabaseService.readableError(e))),
        );
      }
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final adminRoles = ref.watch(rolesListProvider).value ?? [];
    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: Text(
          widget.existing == null ? 'Create Account' : 'Edit Account',
        ),
        actions: const [BackButton()],
      ),
      body: ResponsiveContainer(
        maxWidth: 780,
        child: Form(
          key: _formKey,
          child: ListView(
            padding: EdgeInsets.all(Responsive.pagePadding(context)),
          children: [
            if (_uploadingLabel != null)
              const Padding(
                padding: EdgeInsets.only(bottom: 10),
                child: LinearProgressIndicator(
                  color: AdminColors.goldDark,
                  backgroundColor: AdminColors.goldSoft,
                ),
              ),

            // 1. Account & Basic Details
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Access Name (All Optional)',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(labelText: 'Name'),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: _phoneField(_phoneCtrl, 'Phone Number'),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: DropdownButtonFormField<String>(
                            initialValue: _genders.contains(_gender)
                                ? _gender
                                : 'Male',
                            decoration: const InputDecoration(
                              labelText: 'Gender',
                            ),
                            items: _genders
                                .map(
                                  (g) => DropdownMenuItem(
                                    value: g,
                                    child: Text(g),
                                  ),
                                )
                                .toList(),
                            onChanged: (v) {
                              if (v != null) setState(() => _gender = v);
                            },
                          ),
                        ),
                      ],
                    ),
                    if (!widget.isSelfSignup) ...[
                      const SizedBox(height: 10),
                      if (adminRoles.isNotEmpty)
                        DropdownButtonFormField<String?>(
                        initialValue: adminRoles.any((r) => r.id == _roleId)
                            ? _roleId
                            : null,
                        isExpanded: true,
                        decoration: const InputDecoration(
                          labelText: 'Access Type',
                          helperText:
                              'Permissions are assigned by Admin per Access Type',
                        ),
                        items: [
                          const DropdownMenuItem<String?>(
                            value: null,
                            child: Text('Select Access Type'),
                          ),
                          ...adminRoles.map(
                            (r) => DropdownMenuItem<String?>(
                              value: r.id,
                              child: Text(
                                r.name,
                                overflow: TextOverflow.ellipsis,
                              ),
                            ),
                          ),
                        ],
                        onChanged: (v) {
                          final picked =
                              adminRoles.where((r) => r.id == v).firstOrNull;
                          setState(() {
                            _roleId = v;
                            if (picked != null) _accessType = picked.accessType;
                          });
                        },
                      )
                    else
                      DropdownButtonFormField<String>(
                        initialValue: _accessTypes.contains(_accessType)
                            ? _accessType
                            : 'staff',
                        decoration: const InputDecoration(
                          labelText: 'Access Type',
                          helperText:
                              'Permissions are assigned by Admin per Access Type',
                        ),
                        items: _accessTypes
                            .map(
                              (t) => DropdownMenuItem(
                                value: t,
                                child: Text(
                                  t.replaceAll('_', ' ').toUpperCase(),
                                  overflow: TextOverflow.ellipsis,
                                  style: const TextStyle(fontSize: 12.5),
                                ),
                              ),
                            )
                            .toList(),
                        onChanged: (v) {
                          if (v != null) setState(() => _accessType = v);
                        },
                      ),
                    ],
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _passwordCtrl,
                      obscureText: _obscurePass,
                      decoration: InputDecoration(
                        labelText: 'Password',
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscurePass
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 18,
                          ),
                          onPressed: () =>
                              setState(() => _obscurePass = !_obscurePass),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _rePasswordCtrl,
                      obscureText: _obscureRePass,
                      decoration: InputDecoration(
                        labelText: 'Re-enter Password',
                        suffixIcon: IconButton(
                          icon: Icon(
                            _obscureRePass
                                ? Icons.visibility_outlined
                                : Icons.visibility_off_outlined,
                            size: 18,
                          ),
                          onPressed: () =>
                              setState(() => _obscureRePass = !_obscureRePass),
                        ),
                      ),
                    ),
                    const SizedBox(height: 10),
                    SizedBox(
                      width: double.infinity,
                      child: _uploadButton(
                        label: 'Upload Photo',
                        path: _photoPath,
                        folder: 'photos',
                        target: 'photo',
                        icon: Icons.photo_camera_outlined,
                      ),
                    ),
                    if (!widget.isSelfSignup)
                      SwitchListTile(
                        contentPadding: EdgeInsets.zero,
                        title: const Text('Account Active'),
                        value: _isActive,
                        onChanged: (v) => setState(() => _isActive = v),
                      ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // 2. Present & Permanent Address
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Present Address',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _presentAddrCtrl,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Overall Address',
                      ),
                      onChanged: (val) {
                        if (_sameAsPresent) _permAddrCtrl.text = val;
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue:
                          AppConstants.indianStates.contains(_presentState)
                          ? _presentState
                          : 'Chandigarh',
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'State'),
                      items: AppConstants.indianStates
                          .map(
                            (s) => DropdownMenuItem(
                              value: s,
                              child: Text(s, overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          final cities = AppConstants.citiesForState(v);
                          setState(() {
                            _presentState = v;
                            _presentCity = cities.first;
                            if (_sameAsPresent) {
                              _permState = v;
                              _permCity = _presentCity;
                            }
                          });
                        }
                      },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      key: ValueKey('present_city_$_presentState'),
                      initialValue:
                          AppConstants.citiesForState(
                            _presentState,
                          ).contains(_presentCity)
                          ? _presentCity
                          : AppConstants.citiesForState(_presentState).first,
                      isExpanded: true,
                      decoration: const InputDecoration(labelText: 'City'),
                      items: AppConstants.citiesForState(_presentState)
                          .map(
                            (c) => DropdownMenuItem(
                              value: c,
                              child: Text(c, overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: (v) {
                        if (v != null) {
                          setState(() {
                            _presentCity = v;
                            if (_sameAsPresent) _permCity = v;
                          });
                        }
                      },
                    ),
                    const Divider(height: 22),
                    Row(
                      children: [
                        const Text(
                          'Permanent Address',
                          style: TextStyle(fontWeight: FontWeight.w800),
                        ),
                        const Spacer(),
                        Row(
                          mainAxisSize: MainAxisSize.min,
                          children: [
                            Checkbox(
                              value: _sameAsPresent,
                              materialTapTargetSize:
                                  MaterialTapTargetSize.shrinkWrap,
                              visualDensity: VisualDensity.compact,
                              onChanged: (v) {
                                final same = v ?? false;
                                setState(() {
                                  _sameAsPresent = same;
                                  if (same) {
                                    _permAddrCtrl.text = _presentAddrCtrl.text;
                                    _permState = _presentState;
                                    _permCity = _presentCity;
                                  }
                                });
                              },
                            ),
                            const Text(
                              'Same as above',
                              style: TextStyle(
                                fontSize: 12,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          ],
                        ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    TextFormField(
                      controller: _permAddrCtrl,
                      enabled: !_sameAsPresent,
                      maxLines: 2,
                      decoration: const InputDecoration(
                        labelText: 'Permanent Address',
                      ),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue:
                          AppConstants.indianStates.contains(_permState)
                          ? _permState
                          : 'Chandigarh',
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Permanent State',
                      ),
                      items: AppConstants.indianStates
                          .map(
                            (s) => DropdownMenuItem(
                              value: s,
                              child: Text(s, overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: _sameAsPresent
                          ? null
                          : (v) {
                              if (v != null) {
                                setState(() {
                                  _permState = v;
                                  _permCity = AppConstants.citiesForState(
                                    v,
                                  ).first;
                                });
                              }
                            },
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      key: ValueKey('perm_city_$_permState$_sameAsPresent'),
                      initialValue:
                          AppConstants.citiesForState(
                            _permState,
                          ).contains(_permCity)
                          ? _permCity
                          : AppConstants.citiesForState(_permState).first,
                      isExpanded: true,
                      decoration: const InputDecoration(
                        labelText: 'Permanent City',
                      ),
                      items: AppConstants.citiesForState(_permState)
                          .map(
                            (c) => DropdownMenuItem(
                              value: c,
                              child: Text(c, overflow: TextOverflow.ellipsis),
                            ),
                          )
                          .toList(),
                      onChanged: _sameAsPresent
                          ? null
                          : (v) {
                              if (v != null) setState(() => _permCity = v);
                            },
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // 3. KYC Documents (Aadhaar & PAN — Front & Back)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'KYC Documents (Aadhaar & PAN)',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _aadhaarCtrl,
                      keyboardType: TextInputType.number,
                      inputFormatters: [
                        FilteringTextInputFormatter.digitsOnly,
                        LengthLimitingTextInputFormatter(12),
                      ],
                      decoration: const InputDecoration(
                        labelText: 'Aadhaar Card Number',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _uploadButton(
                            label: 'Aadhaar Front',
                            path: _aadhaarFrontPath,
                            folder: 'aadhaar',
                            target: 'aadhaar_front',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _uploadButton(
                            label: 'Aadhaar Back',
                            path: _aadhaarBackPath,
                            folder: 'aadhaar',
                            target: 'aadhaar_back',
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _panCtrl,
                      textCapitalization: TextCapitalization.characters,
                      inputFormatters: [LengthLimitingTextInputFormatter(10)],
                      decoration: const InputDecoration(
                        labelText: 'PAN Card Number',
                      ),
                    ),
                    const SizedBox(height: 8),
                    Row(
                      children: [
                        Expanded(
                          child: _uploadButton(
                            label: 'PAN Front',
                            path: _panFrontPath,
                            folder: 'pan',
                            target: 'pan_front',
                          ),
                        ),
                        const SizedBox(width: 8),
                        Expanded(
                          child: _uploadButton(
                            label: 'PAN Back',
                            path: _panBackPath,
                            folder: 'pan',
                            target: 'pan_back',
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),

            // 4. Family & Neighbour Phone Numbers (gender-based Wife/Husband)
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Family & Neighbour Phone Numbers',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),

                    // Gender-based Spouse field
                    if (_gender == 'Male') ...[
                      _phoneField(_wifePhoneCtrl, 'Wife Phone Number'),
                      const SizedBox(height: 10),
                    ] else if (_gender == 'Female') ...[
                      _phoneField(_husbandPhoneCtrl, 'Husband Phone Number'),
                      const SizedBox(height: 10),
                    ],

                    _phoneField(_fatherPhoneCtrl, 'Father Phone No.'),
                    const SizedBox(height: 10),
                    _phoneField(_motherPhoneCtrl, 'Mother Phone No.'),
                    const SizedBox(height: 10),
                    _phoneField(_brotherPhoneCtrl, 'Brother Phone No.'),
                    const SizedBox(height: 10),
                    _phoneField(_sisterPhoneCtrl, 'Sister Phone No.'),
                    const SizedBox(height: 10),
                    _phoneField(_leftPhoneCtrl, 'Left Side Current Neighbour'),
                    const SizedBox(height: 10),
                    _phoneField(
                      _rightPhoneCtrl,
                      'Right Side Current Neighbour',
                    ),
                    const SizedBox(height: 10),
                    _phoneField(
                      _villageLeftPhoneCtrl,
                      "Left Side Permanent Neighbour's Phone .no",
                    ),
                    const SizedBox(height: 10),
                    _phoneField(
                      _villageRightPhoneCtrl,
                      "Right Side Permanent Neighbour's Phone .no",
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            Builder(
              builder: (_) {
                final admin = ref.watch(adminAuthProvider).admin;
                final canDelete =
                    admin == null ||
                    admin.isAdmin ||
                    admin.permissions.canDelete('users');
                final showAdminDelete =
                    !widget.isSelfSignup &&
                    widget.existing != null &&
                    canDelete &&
                    admin?.employeeId != widget.existing!.id;
                if (!showAdminDelete) {
                  return SizedBox(
                    height: 52,
                    child: FilledButton.icon(
                      onPressed: _saving ? null : _save,
                      icon: const Icon(Icons.save_outlined),
                      label: Text(_saving ? 'Saving...' : 'Save Account'),
                    ),
                  );
                }
                return Row(
                  children: [
                    Expanded(
                      child: SizedBox(
                        height: 52,
                        child: OutlinedButton.icon(
                          style: OutlinedButton.styleFrom(
                            foregroundColor: AdminColors.danger,
                            side: const BorderSide(color: AdminColors.danger),
                          ),
                          onPressed: _saving ? null : _deleteEmployee,
                          icon: const Icon(Icons.delete_outline_rounded),
                          label: const Text('Delete'),
                        ),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      flex: 2,
                      child: SizedBox(
                        height: 52,
                        child: FilledButton.icon(
                          onPressed: _saving ? null : _save,
                          icon: const Icon(Icons.save_outlined),
                          label: Text(_saving ? 'Saving...' : 'Save Account'),
                        ),
                      ),
                    ),
                  ],
                );
              },
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
      ),
    );
  }
}
