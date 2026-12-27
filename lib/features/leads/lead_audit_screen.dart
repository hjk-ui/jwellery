import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:url_launcher/url_launcher.dart';
import 'package:supabase_flutter/supabase_flutter.dart';

import '../../core/services/supabase_service.dart';
import '../auth/auth_provider.dart';
import '../billing/billing_admin_screen.dart';
import 'lead_audit_repository.dart';
import 'leads_screen.dart';

class LeadAuditScreen extends ConsumerStatefulWidget {
  final LeadModel lead;
  const LeadAuditScreen({super.key, required this.lead});

  @override
  ConsumerState<LeadAuditScreen> createState() => _LeadAuditScreenState();
}

class _LeadAuditScreenState extends ConsumerState<LeadAuditScreen> {
  final _repository = const LeadAuditRepository();
  final _picker = ImagePicker();
  List<LeadAuditMedia> _media = const [];
  bool _loading = true;
  bool _uploading = false;
  String? _error;
  bool _databaseSetupRequired = false;

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  Future<void> _refresh() async {
    try {
      final result = await _repository.fetch(widget.lead.id);
      if (mounted) {
        setState(() {
          _media = result;
          _error = null;
          _databaseSetupRequired = false;
          _loading = false;
        });
      }
    } catch (error) {
      if (mounted) {
        setState(() {
          _databaseSetupRequired =
              error is PostgrestException &&
              (error.code == 'PGRST205' ||
                  (error.message.toLowerCase().contains('could not find') &&
                      error.message.toLowerCase().contains(
                        'lead_audit_media',
                      )));
          _error = _databaseSetupRequired
              ? 'Lead audit needs database setup. Ask an administrator to run the lead audit media migration in this Supabase project.'
              : SupabaseService.readableError(error);
          _loading = false;
        });
      }
    }
  }

  Future<void> _add(String role, String employeeId, String kind) async {
    if (_uploading) return;
    final file = kind == 'video'
        ? await _picker.pickVideo(
            source: ImageSource.camera,
            maxDuration: const Duration(minutes: 1),
          )
        : await _picker.pickImage(source: ImageSource.camera, imageQuality: 80);
    if (file == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      await _repository.upload(
        leadId: widget.lead.id,
        roleKey: role,
        employeeId: employeeId,
        kind: kind,
        file: file,
      );
      await _refresh();
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(SupabaseService.readableError(error))),
        );
      }
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  Future<void> _open(LeadAuditMedia media) async {
    try {
      final uri = Uri.parse(await _repository.signedUrl(media.storagePath));
      if (!await launchUrl(uri, mode: LaunchMode.externalApplication)) {
        throw StateError('Could not open media');
      }
    } catch (error) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(SupabaseService.readableError(error))),
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final lead = widget.lead;
    final user = ref.watch(adminAuthProvider).admin;
    final bills = ref.watch(billsListProvider).value ?? const [];
    final bill = bills.where((b) => b['lead_id'] == lead.id).firstOrNull;
    final roles = <(String, String, String?)>[
      ('RM', 'rm', lead.rmId),
      ('Reception', 'receptions', lead.receptionistId),
      ('Incharge', 'incharge', lead.teamLeaderId),
      ('Consultant', 'consultant', lead.consultantId),
      ('Salesman', 'saleman', lead.salesmanId),
      ('Helper', 'helper', lead.helperId),
      ('Assembler', 'asembler', lead.assemblerId),
      ('Biller', 'billar', bill?['biller_id'] as String? ?? lead.billerId),
      ('Cashier', 'cashier', lead.cashierId),
    ];
    return Scaffold(
      appBar: AppBar(title: Text('Audit • ${lead.leadNumber}')),
      body: _loading
          ? const Center(child: CircularProgressIndicator())
          : _error != null
          ? Center(
              child: Padding(
                padding: const EdgeInsets.all(24),
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    Icon(
                      _databaseSetupRequired
                          ? Icons.storage_outlined
                          : Icons.error_outline,
                      size: 40,
                    ),
                    const SizedBox(height: 12),
                    Text(_error!, textAlign: TextAlign.center),
                    const SizedBox(height: 12),
                    OutlinedButton.icon(
                      onPressed: () {
                        setState(() => _loading = true);
                        _refresh();
                      },
                      icon: const Icon(Icons.refresh),
                      label: const Text('Retry'),
                    ),
                  ],
                ),
              ),
            )
          : ListView(
              padding: const EdgeInsets.all(16),
              children: [
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(16),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          'Overall audit',
                          style: Theme.of(context).textTheme.titleLarge,
                        ),
                        const SizedBox(height: 6),
                        Text('${lead.customerName} • ${lead.requirement}'),
                        const SizedBox(height: 6),
                        const Text(
                          'AI summary will be available when AI analysis is connected.',
                        ),
                      ],
                    ),
                  ),
                ),
                for (final role in roles.where((r) => r.$3 != null))
                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(16),
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            role.$1,
                            style: Theme.of(context).textTheme.titleMedium,
                          ),
                          const SizedBox(height: 8),
                          Wrap(
                            spacing: 8,
                            runSpacing: 8,
                            children: [
                              for (final item in _media.where(
                                (m) => m.roleKey == role.$2,
                              ))
                                OutlinedButton.icon(
                                  onPressed: () => _open(item),
                                  icon: Icon(
                                    item.kind == 'video'
                                        ? Icons.videocam
                                        : Icons.photo,
                                  ),
                                  label: Text(
                                    item.kind == 'video'
                                        ? 'View video'
                                        : 'View photo',
                                  ),
                                ),
                            ],
                          ),
                          if (!_media.any((m) => m.roleKey == role.$2))
                            const Text('No media uploaded yet.'),
                          if (user?.isAdmin == true ||
                              user?.employeeId == role.$3) ...[
                            const SizedBox(height: 8),
                            Wrap(
                              spacing: 8,
                              children: [
                                OutlinedButton.icon(
                                  onPressed: _uploading
                                      ? null
                                      : () => _add(role.$2, role.$3!, 'video'),
                                  icon: const Icon(Icons.videocam_outlined),
                                  label: const Text('Record video'),
                                ),
                                OutlinedButton.icon(
                                  onPressed: _uploading
                                      ? null
                                      : () => _add(role.$2, role.$3!, 'photo'),
                                  icon: const Icon(Icons.add_a_photo_outlined),
                                  label: const Text('Take photo'),
                                ),
                              ],
                            ),
                          ],
                          const SizedBox(height: 6),
                          const Text('AI summary pending integration.'),
                        ],
                      ),
                    ),
                  ),
              ],
            ),
    );
  }
}
