import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:image_picker/image_picker.dart';
import 'package:speech_to_text/speech_to_text.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/services/app_sync_store.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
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
  static const String _voiceNotesPrefsKey = 'lead_audit_voice_notes_v1';

  final _repository = const LeadAuditRepository();
  final _picker = ImagePicker();
  final _speech = SpeechToText();
  final Map<String, TextEditingController> _noteCtrls = {};
  Map<String, String> _allVoiceNotes = {};

  List<LeadAuditMedia> _media = const [];
  bool _loading = true;
  bool _uploading = false;
  bool _speechReady = false;
  String? _listeningRoleKey;
  String _baseTextBeforeListen = '';
  String? _error;
  bool _databaseSetupRequired = false;

  String _noteStorageKey(String roleKey) => '${widget.lead.id}::$roleKey';

  TextEditingController _ctrlForRole(String roleKey) {
    return _noteCtrls.putIfAbsent(
      roleKey,
      () => TextEditingController(
        text: _allVoiceNotes[_noteStorageKey(roleKey)] ?? '',
      ),
    );
  }

  @override
  void initState() {
    super.initState();
    _refresh();
  }

  @override
  void dispose() {
    _speech.stop();
    for (final c in _noteCtrls.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _loadVoiceNotes() async {
    try {
      final raw = await AppSyncStore.getString(_voiceNotesPrefsKey);
      if (raw != null && raw.isNotEmpty) {
        final decoded = jsonDecode(raw);
        if (decoded is Map) {
          _allVoiceNotes = decoded.map(
            (k, v) => MapEntry(k.toString(), v.toString()),
          );
          for (final entry in _noteCtrls.entries) {
            final saved = _allVoiceNotes[_noteStorageKey(entry.key)] ?? '';
            if (_listeningRoleKey != entry.key && entry.value.text != saved) {
              entry.value.text = saved;
            }
          }
        }
      }
    } catch (_) {}
  }

  Future<void> _saveVoiceNote(String roleKey, String text) async {
    final clean = text.trim();
    final key = _noteStorageKey(roleKey);
    if (clean.isEmpty) {
      _allVoiceNotes.remove(key);
    } else {
      _allVoiceNotes[key] = clean;
    }
    try {
      await AppSyncStore.setString(
        _voiceNotesPrefsKey,
        jsonEncode(_allVoiceNotes),
      );
    } catch (_) {}
  }

  Future<void> _refresh() async {
    await _loadVoiceNotes();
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

  Future<void> _toggleVoice(String roleKey) async {
    if (_listeningRoleKey == roleKey) {
      await _speech.stop();
      final text = _ctrlForRole(roleKey).text;
      await _saveVoiceNote(roleKey, text);
      if (mounted) setState(() => _listeningRoleKey = null);
      return;
    }

    if (_listeningRoleKey != null) {
      final prevKey = _listeningRoleKey!;
      await _speech.stop();
      await _saveVoiceNote(prevKey, _ctrlForRole(prevKey).text);
    }

    if (!_speechReady) {
      final available = await _speech.initialize(
        onStatus: (status) {
          if ((status == 'done' || status == 'notListening') &&
              _listeningRoleKey != null &&
              mounted) {
            final finishedKey = _listeningRoleKey!;
            _saveVoiceNote(finishedKey, _ctrlForRole(finishedKey).text);
            setState(() => _listeningRoleKey = null);
          }
        },
        onError: (err) {
          if (!mounted) return;
          if (_listeningRoleKey != null) {
            final finishedKey = _listeningRoleKey!;
            _saveVoiceNote(finishedKey, _ctrlForRole(finishedKey).text);
          }
          setState(() => _listeningRoleKey = null);
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text('Voice error: ${err.errorMsg}')),
          );
        },
      );
      if (!available) {
        if (mounted) {
          ScaffoldMessenger.of(context).showSnackBar(
            const SnackBar(
              content: Text(
                'Voice recognition is not available. Please allow microphone permission.',
              ),
            ),
          );
        }
        return;
      }
      _speechReady = true;
    }

    final ctrl = _ctrlForRole(roleKey);
    _baseTextBeforeListen = ctrl.text.trim();
    setState(() => _listeningRoleKey = roleKey);

    await _speech.listen(
      listenOptions: SpeechListenOptions(
        partialResults: true,
        listenMode: ListenMode.dictation,
        listenFor: const Duration(minutes: 2),
        pauseFor: const Duration(seconds: 4),
      ),
      onResult: (result) {
        if (!mounted || _listeningRoleKey != roleKey) return;
        final spoken = result.recognizedWords.trim();
        final combined = _baseTextBeforeListen.isEmpty
            ? spoken
            : (spoken.isEmpty
                  ? _baseTextBeforeListen
                  : '$_baseTextBeforeListen $spoken');
        ctrl.value = TextEditingValue(
          text: combined,
          selection: TextSelection.collapsed(offset: combined.length),
        );
        if (result.finalResult) {
          _saveVoiceNote(roleKey, combined);
        }
        setState(() {});
      },
    );
  }

  Future<void> _addPhoto(String role, String employeeId) async {
    if (_uploading) return;
    final file = await _picker.pickImage(
      source: ImageSource.camera,
      imageQuality: 80,
    );
    if (file == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      await _repository.upload(
        leadId: widget.lead.id,
        roleKey: role,
        employeeId: employeeId,
        kind: 'photo',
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
                  Builder(
                    builder: (_) {
                      final roleKey = role.$2;
                      final canEdit =
                          user?.isAdmin == true || user?.employeeId == role.$3;
                      final isListening = _listeningRoleKey == roleKey;
                      final ctrl = _ctrlForRole(roleKey);
                      final photos = _media
                          .where((m) => m.roleKey == roleKey && m.kind != 'video')
                          .toList();

                      return Card(
                        child: Padding(
                          padding: const EdgeInsets.all(16),
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Row(
                                children: [
                                  Expanded(
                                    child: Text(
                                      role.$1,
                                      style: Theme.of(
                                        context,
                                      ).textTheme.titleMedium,
                                    ),
                                  ),
                                  if (canEdit)
                                    IconButton(
                                      tooltip: isListening
                                          ? 'Stop voice'
                                          : 'Speak note',
                                      style: IconButton.styleFrom(
                                        backgroundColor: isListening
                                            ? AdminColors.dangerSoft
                                            : AdminColors.goldSoft,
                                      ),
                                      onPressed: () => _toggleVoice(roleKey),
                                      icon: Icon(
                                        isListening
                                            ? Icons.mic_rounded
                                            : Icons.mic_none_rounded,
                                        color: isListening
                                            ? AdminColors.danger
                                            : AdminColors.goldDark,
                                      ),
                                    ),
                                ],
                              ),
                              if (isListening)
                                const Padding(
                                  padding: EdgeInsets.only(bottom: 6),
                                  child: Text(
                                    'Listening... speak now',
                                    style: TextStyle(
                                      fontSize: 12,
                                      fontWeight: FontWeight.w700,
                                      color: AdminColors.danger,
                                    ),
                                  ),
                                ),
                              if (canEdit || ctrl.text.trim().isNotEmpty) ...[
                                const SizedBox(height: 6),
                                TextField(
                                  controller: ctrl,
                                  readOnly: !canEdit,
                                  minLines: 2,
                                  maxLines: 5,
                                  onChanged: (v) => _saveVoiceNote(roleKey, v),
                                  decoration: InputDecoration(
                                    isDense: true,
                                    hintText:
                                        'Tap the mic icon to speak and convert voice to text...',
                                    filled: true,
                                    fillColor: isListening
                                        ? AdminColors.dangerSoft.withValues(
                                            alpha: 0.25,
                                          )
                                        : AdminColors.surfaceAlt,
                                    contentPadding: const EdgeInsets.all(10),
                                    border: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: BorderSide(
                                        color: isListening
                                            ? AdminColors.danger
                                            : AdminColors.border,
                                      ),
                                    ),
                                    enabledBorder: OutlineInputBorder(
                                      borderRadius: BorderRadius.circular(8),
                                      borderSide: BorderSide(
                                        color: isListening
                                            ? AdminColors.danger
                                            : AdminColors.border,
                                      ),
                                    ),
                                    suffixIcon:
                                        canEdit && ctrl.text.trim().isNotEmpty
                                        ? IconButton(
                                            tooltip: 'Clear text',
                                            icon: const Icon(
                                              Icons.close_rounded,
                                              size: 18,
                                            ),
                                            onPressed: () {
                                              ctrl.clear();
                                              _saveVoiceNote(roleKey, '');
                                              setState(() {});
                                            },
                                          )
                                        : null,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 8),
                              Wrap(
                                spacing: 8,
                                runSpacing: 8,
                                children: [
                                  for (final item in photos)
                                    OutlinedButton.icon(
                                      onPressed: () => _open(item),
                                      icon: const Icon(Icons.photo),
                                      label: const Text('View photo'),
                                    ),
                                ],
                              ),
                              if (photos.isEmpty && ctrl.text.trim().isEmpty)
                                const Text('No photo or voice note yet.'),
                              if (canEdit) ...[
                                const SizedBox(height: 8),
                                Wrap(
                                  spacing: 8,
                                  runSpacing: 8,
                                  children: [
                                    OutlinedButton.icon(
                                      style: isListening
                                          ? OutlinedButton.styleFrom(
                                              foregroundColor:
                                                  AdminColors.danger,
                                              side: const BorderSide(
                                                color: AdminColors.danger,
                                              ),
                                            )
                                          : null,
                                      onPressed: () => _toggleVoice(roleKey),
                                      icon: Icon(
                                        isListening
                                            ? Icons.stop_circle_outlined
                                            : Icons.mic_rounded,
                                      ),
                                      label: Text(
                                        isListening ? 'Stop' : 'Voice',
                                      ),
                                    ),
                                    OutlinedButton.icon(
                                      onPressed: _uploading
                                          ? null
                                          : () => _addPhoto(roleKey, role.$3!),
                                      icon: const Icon(
                                        Icons.add_a_photo_outlined,
                                      ),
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
                      );
                    },
                  ),
              ],
            ),
    );
  }
}
