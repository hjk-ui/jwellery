import 'package:image_picker/image_picker.dart';
import 'package:supabase_flutter/supabase_flutter.dart';
import 'package:uuid/uuid.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/supabase_service.dart';

class LeadAuditMedia {
  final String id;
  final String leadId;
  final String roleKey;
  final String employeeId;
  final String kind;
  final String storagePath;

  const LeadAuditMedia({
    required this.id,
    required this.leadId,
    required this.roleKey,
    required this.employeeId,
    required this.kind,
    required this.storagePath,
  });

  factory LeadAuditMedia.fromJson(Map<String, dynamic> json) => LeadAuditMedia(
    id: json['id'] as String,
    leadId: json['lead_id'] as String,
    roleKey: json['role_key'] as String,
    employeeId: json['employee_id'] as String,
    kind: json['kind'] as String,
    storagePath: json['storage_path'] as String,
  );
}

class LeadAuditRepository {
  const LeadAuditRepository();

  Future<List<LeadAuditMedia>> fetch(String leadId) async {
    final rows = await SupabaseService.client
        .from('lead_audit_media')
        .select('id, lead_id, role_key, employee_id, kind, storage_path')
        .eq('lead_id', leadId)
        .order('created_at');
    return (rows as List)
        .map(
          (row) =>
              LeadAuditMedia.fromJson(Map<String, dynamic>.from(row as Map)),
        )
        .toList();
  }

  Future<LeadAuditMedia> upload({
    required String leadId,
    required String roleKey,
    required String employeeId,
    required String kind,
    required XFile file,
  }) async {
    final bytes = await file.readAsBytes();
    if (bytes.isEmpty || bytes.lengthInBytes > 30 * 1024 * 1024) {
      throw StateError('Choose a file smaller than 30 MB.');
    }
    final extension = file.name.split('.').last.toLowerCase();
    final valid = kind == 'video'
        ? {'mp4': 'video/mp4', 'mov': 'video/quicktime'}
        : {
            'jpg': 'image/jpeg',
            'jpeg': 'image/jpeg',
            'png': 'image/png',
            'heic': 'image/heic',
          };
    final contentType = valid[extension];
    if (contentType == null) throw StateError('Unsupported media format.');
    final path = 'lead-audit/$leadId/$roleKey/${const Uuid().v4()}.$extension';
    final bucket = SupabaseService.client.storage.from(
      AppConstants.mediaBucket,
    );
    await bucket.uploadBinary(
      path,
      bytes,
      fileOptions: FileOptions(contentType: contentType, upsert: false),
    );
    try {
      final row = await SupabaseService.client
          .from('lead_audit_media')
          .insert({
            'lead_id': leadId,
            'role_key': roleKey,
            'employee_id': employeeId,
            'kind': kind,
            'storage_path': path,
          })
          .select('id, lead_id, role_key, employee_id, kind, storage_path')
          .single();
      return LeadAuditMedia.fromJson(row);
    } catch (_) {
      await bucket.remove([path]);
      rethrow;
    }
  }

  Future<String> signedUrl(String path) => SupabaseService.client.storage
      .from(AppConstants.mediaBucket)
      .createSignedUrl(path, 3600);
}
