import 'dart:typed_data';

import 'package:supabase_flutter/supabase_flutter.dart';

import '../constants/app_constants.dart';
import 'supabase_service.dart';

/// Uploads employee photos and KYC documents (Aadhaar, PAN) to Supabase Storage.
class StorageUploadService {
  const StorageUploadService();

  Future<String> uploadEmployeeFile({
    required String folder, // 'photos', 'aadhaar', 'pan'
    required String fileName,
    required Uint8List bytes,
    String contentType = 'image/jpeg',
  }) async {
    final sanitized = fileName.replaceAll(RegExp(r'[^a-zA-Z0-9._-]'), '_');
    final path =
        '$folder/${DateTime.now().millisecondsSinceEpoch}_$sanitized';
    await SupabaseService.client.storage.from(AppConstants.mediaBucket).uploadBinary(
          path,
          bytes,
          fileOptions: FileOptions(contentType: contentType, upsert: true),
        );
    // Bucket is private (Admin-only RLS): return signed URL valid for 1 year
    // and store path cleanly for future re-signing.
    return path;
  }

  Future<String?> getSignedUrl(String? path) async {
    if (path == null || path.isEmpty) return null;
    if (path.startsWith('http')) return path;
    try {
      return await SupabaseService.client.storage
          .from(AppConstants.mediaBucket)
          .createSignedUrl(path, 3600);
    } catch (_) {
      return null;
    }
  }
}
