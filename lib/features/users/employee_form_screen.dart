import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/storage_upload_service.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/validators.dart';
import '../roles/roles_screen.dart';
import 'employee_model.dart';
import 'employees_repository.dart';

class EmployeeFormScreen extends ConsumerStatefulWidget {
  final EmployeeModel? existing;
  const EmployeeFormScreen({super.key, this.existing});

  @override
  ConsumerState<EmployeeFormScreen> createState() => _EmployeeFormScreenState();
}

class _EmployeeFormScreenState extends ConsumerState<EmployeeFormScreen> {
  final _formKey = GlobalKey<FormState>();
  final _picker = ImagePicker();
  final _uploader = const StorageUploadService();

  late final TextEditingController _nameCtrl;
  late final TextEditingController _codeCtrl;
  late final TextEditingController _phoneCtrl;
  late final TextEditingController _futureUserCtrl;
  late final TextEditingController _futurePassCtrl;
  late final TextEditingController _presentAddrCtrl;
  late final TextEditingController _permAddrCtrl;
  late final TextEditingController _aadhaarCtrl;
  late final TextEditingController _panCtrl;
  late final TextEditingController _emergNameCtrl;
  late final TextEditingController _emergPhoneCtrl;
  late final TextEditingController _emergRelCtrl;

  String? _roleId;
  String _presentState = 'Chandigarh';
  String? _photoPath;
  String? _aadhaarDocPath;
  String? _panDocPath;
  bool _isActive = true;
  bool _saving = false;
  String? _uploadingLabel;

  @override
  void initState() {
    super.initState();
    final e = widget.existing;
    _nameCtrl = TextEditingController(text: e?.fullName ?? '');
    _codeCtrl = TextEditingController(text: e?.employeeCode ?? '');
    _phoneCtrl = TextEditingController(text: e?.phone ?? '');
    _futureUserCtrl = TextEditingController(text: e?.futureUsername ?? '');
    _futurePassCtrl = TextEditingController(text: e?.futurePasswordNote ?? '');
    _presentAddrCtrl = TextEditingController(text: e?.presentAddress ?? '');
    _permAddrCtrl = TextEditingController(text: e?.permanentAddress ?? '');
    _aadhaarCtrl = TextEditingController(text: e?.aadhaarNumber ?? '');
    _panCtrl = TextEditingController(text: e?.panNumber ?? '');
    _emergNameCtrl = TextEditingController(text: e?.emergencyContactName ?? '');
    _emergPhoneCtrl =
        TextEditingController(text: e?.emergencyContactPhone ?? '');
    _emergRelCtrl =
        TextEditingController(text: e?.emergencyContactRelation ?? '');
    _roleId = e?.roleId;
    _presentState = e?.presentState ?? 'Chandigarh';
    _photoPath = e?.photoUrl;
    _aadhaarDocPath = e?.aadhaarDocUrl;
    _panDocPath = e?.panDocUrl;
    _isActive = e?.isActive ?? true;
  }

  @override
  void dispose() {
    for (final c in [
      _nameCtrl,
      _codeCtrl,
      _phoneCtrl,
      _futureUserCtrl,
      _futurePassCtrl,
      _presentAddrCtrl,
      _permAddrCtrl,
      _aadhaarCtrl,
      _panCtrl,
      _emergNameCtrl,
      _emergPhoneCtrl,
      _emergRelCtrl,
    ]) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _pickAndUpload(String folder, String label) async {
    final file = await _picker.pickImage(
      source: ImageSource.gallery,
      imageQuality: 78,
    );
    if (file == null) return;
    setState(() => _uploadingLabel = label);
    try {
      String path;
      if (SupabaseService.isReady) {
        final bytes = await file.readAsBytes();
        path = await _uploader.uploadEmployeeFile(
          folder: folder,
          fileName: file.name,
          bytes: bytes,
        );
      } else {
        // Static preview mode: retain selected local filename/path
        path = '$folder/${file.name}';
      }
      setState(() {
        if (folder == 'photos') _photoPath = path;
        if (folder == 'aadhaar') _aadhaarDocPath = path;
        if (folder == 'pan') _panDocPath = path;
      });
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(
            content: Text(
              SupabaseService.isReady
                  ? '$label uploaded to Supabase Storage.'
                  : '$label attached (static preview mode).',
            ),
          ),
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
    setState(() => _saving = true);
    try {
      await ref.read(employeesRepositoryProvider).save(
            id: widget.existing?.id,
            employee: EmployeeModel(
              id: widget.existing?.id ?? '',
              employeeCode: _codeCtrl.text,
              fullName: _nameCtrl.text,
              photoUrl: _photoPath,
              futureUsername: _futureUserCtrl.text,
              futurePasswordNote: _futurePassCtrl.text,
              roleId: _roleId,
              phone: _phoneCtrl.text,
              presentAddress: _presentAddrCtrl.text,
              presentState: _presentState,
              permanentAddress: _permAddrCtrl.text,
              aadhaarNumber: _aadhaarCtrl.text,
              aadhaarDocUrl: _aadhaarDocPath,
              panNumber: _panCtrl.text,
              panDocUrl: _panDocPath,
              emergencyContactName: _emergNameCtrl.text,
              emergencyContactPhone: _emergPhoneCtrl.text,
              emergencyContactRelation: _emergRelCtrl.text,
              isActive: _isActive,
            ),
          );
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

  @override
  Widget build(BuildContext context) {
    final roles = ref.watch(rolesListProvider).value ?? [];

    return Scaffold(
      appBar: AppBar(
        title: Text(
          widget.existing == null ? 'Add Employee' : 'Edit Employee',
        ),
      ),
      body: Form(
        key: _formKey,
        child: ListView(
          padding: const EdgeInsets.all(14),
          children: [
            if (_uploadingLabel != null)
              Padding(
                padding: const EdgeInsets.only(bottom: 10),
                child: LinearProgressIndicator(
                  color: AdminColors.goldDark,
                  backgroundColor: AdminColors.goldSoft,
                ),
              ),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Basic Details',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _nameCtrl,
                      decoration: const InputDecoration(
                        labelText: 'Employee Name *',
                      ),
                      validator: (v) => AppValidators.requiredField(v, 'Name'),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _codeCtrl,
                            decoration: const InputDecoration(
                              labelText: 'Code (Optional)',
                            ),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _phoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration:
                                const InputDecoration(labelText: 'Phone *'),
                            validator: AppValidators.phone,
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String?>(
                      initialValue:
                          roles.any((r) => r.id == _roleId) ? _roleId : null,
                      decoration: const InputDecoration(labelText: 'Role'),
                      items: [
                        const DropdownMenuItem<String?>(
                          value: null,
                          child: Text('Select Role'),
                        ),
                        ...roles.map(
                          (r) => DropdownMenuItem<String?>(
                            value: r.id,
                            child: Text(r.name),
                          ),
                        ),
                      ],
                      onChanged: (v) => setState(() => _roleId = v),
                    ),
                    const SizedBox(height: 10),
                    OutlinedButton.icon(
                      onPressed: () =>
                          _pickAndUpload('photos', 'Employee Photo'),
                      icon: const Icon(Icons.photo_camera_outlined),
                      label: Text(
                        _photoPath == null
                            ? 'Upload Employee Photo'
                            : 'Photo Uploaded ✓ (Tap to replace)',
                      ),
                    ),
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
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Future Staff Login Credentials (Phase 2)',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 4),
                    const Text(
                      'Stored by Admin only. Staff login is disabled in Phase 1.',
                      style: TextStyle(fontSize: 11.5, color: AdminColors.muted),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _futureUserCtrl,
                      decoration:
                          const InputDecoration(labelText: 'Planned Username'),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _futurePassCtrl,
                      obscureText: true,
                      decoration: const InputDecoration(
                        labelText: 'Password / Credential Reference',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Address Details',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _presentAddrCtrl,
                      maxLines: 2,
                      decoration:
                          const InputDecoration(labelText: 'Present Address'),
                    ),
                    const SizedBox(height: 10),
                    DropdownButtonFormField<String>(
                      initialValue:
                          AppConstants.indianStates.contains(_presentState)
                              ? _presentState
                              : 'Chandigarh',
                      decoration:
                          const InputDecoration(labelText: 'Present State'),
                      items: AppConstants.indianStates
                          .map((s) =>
                              DropdownMenuItem(value: s, child: Text(s)))
                          .toList(),
                      onChanged: (v) {
                        if (v != null) setState(() => _presentState = v);
                      },
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _permAddrCtrl,
                      maxLines: 2,
                      decoration:
                          const InputDecoration(labelText: 'Permanent Address'),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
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
                      decoration:
                          const InputDecoration(labelText: 'Aadhaar Number'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () =>
                          _pickAndUpload('aadhaar', 'Aadhaar Document'),
                      icon: const Icon(Icons.upload_file_outlined),
                      label: Text(
                        _aadhaarDocPath == null
                            ? 'Upload Aadhaar Document'
                            : 'Aadhaar Uploaded ✓ (Replace)',
                      ),
                    ),
                    const SizedBox(height: 12),
                    TextFormField(
                      controller: _panCtrl,
                      textCapitalization: TextCapitalization.characters,
                      decoration: const InputDecoration(labelText: 'PAN Number'),
                    ),
                    const SizedBox(height: 8),
                    OutlinedButton.icon(
                      onPressed: () => _pickAndUpload('pan', 'PAN Document'),
                      icon: const Icon(Icons.upload_file_outlined),
                      label: Text(
                        _panDocPath == null
                            ? 'Upload PAN Document'
                            : 'PAN Uploaded ✓ (Replace)',
                      ),
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 12),
            Card(
              child: Padding(
                padding: const EdgeInsets.all(14),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text(
                      'Emergency Contact',
                      style: TextStyle(fontWeight: FontWeight.w800),
                    ),
                    const SizedBox(height: 10),
                    TextFormField(
                      controller: _emergNameCtrl,
                      decoration:
                          const InputDecoration(labelText: 'Contact Name'),
                    ),
                    const SizedBox(height: 10),
                    Row(
                      children: [
                        Expanded(
                          child: TextFormField(
                            controller: _emergPhoneCtrl,
                            keyboardType: TextInputType.phone,
                            decoration:
                                const InputDecoration(labelText: 'Phone'),
                          ),
                        ),
                        const SizedBox(width: 10),
                        Expanded(
                          child: TextFormField(
                            controller: _emergRelCtrl,
                            decoration:
                                const InputDecoration(labelText: 'Relation'),
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 18),
            FilledButton.icon(
              onPressed: _saving ? null : _save,
              icon: const Icon(Icons.save_outlined),
              label: Text(_saving ? 'Saving...' : 'Save Employee'),
            ),
            const SizedBox(height: 24),
          ],
        ),
      ),
    );
  }
}
