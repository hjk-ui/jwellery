import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/constants/app_constants.dart';
import '../../core/services/supabase_service.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/validators.dart';
import '../users/employee_form_screen.dart';
import 'auth_provider.dart';

class AdminLoginScreen extends ConsumerStatefulWidget {
  const AdminLoginScreen({super.key});

  @override
  ConsumerState<AdminLoginScreen> createState() => _AdminLoginScreenState();
}

class _AdminLoginScreenState extends ConsumerState<AdminLoginScreen> {
  final _formKey = GlobalKey<FormState>();
  final _emailCtrl = TextEditingController();
  final _passwordCtrl = TextEditingController();
  bool _obscure = true;

  @override
  void dispose() {
    _emailCtrl.dispose();
    _passwordCtrl.dispose();
    super.dispose();
  }

  Future<void> _submit() async {
    if (!_formKey.currentState!.validate()) return;
    await ref
        .read(adminAuthProvider.notifier)
        .signIn(_emailCtrl.text, _passwordCtrl.text);
  }

  void _showForgotPasswordDialog() {
    final resetCtrl = TextEditingController(text: _emailCtrl.text.trim());
    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Reset Admin Password'),
        content: TextField(
          controller: resetCtrl,
          keyboardType: TextInputType.emailAddress,
          decoration: const InputDecoration(
            labelText: 'Authorised Admin Email',
            prefixIcon: Icon(Icons.email_outlined),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          FilledButton(
            onPressed: () async {
              final email = resetCtrl.text.trim();
              if (email.isEmpty) return;
              final err = await ref
                  .read(adminAuthProvider.notifier)
                  .forgotPassword(email);
              if (ctx.mounted) Navigator.of(ctx).pop();
              if (mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  SnackBar(
                    content: Text(
                      err ?? 'Password reset link sent to $email.',
                    ),
                  ),
                );
              }
            },
            child: const Text('Send Link'),
          ),
        ],
      ),
    );
  }

  void _showSupabaseSetupDialog() {
    final urlCtrl = TextEditingController(text: SupabaseService.config.url);
    final keyCtrl = TextEditingController(text: SupabaseService.config.anonKey);
    final formKey = GlobalKey<FormState>();

    showDialog(
      context: context,
      builder: (ctx) => AlertDialog(
        title: const Text('Connect Supabase Backend'),
        content: Form(
          key: formKey,
          child: SingleChildScrollView(
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Enter your Supabase Project URL and Anon Key (run supabase/phase1_admin_schema.sql first).',
                  style: TextStyle(fontSize: 12.5, color: AdminColors.muted),
                ),
                const SizedBox(height: 12),
                TextFormField(
                  controller: urlCtrl,
                  decoration: const InputDecoration(
                    labelText: 'Supabase Project URL',
                    hintText: 'https://xxxx.supabase.co',
                  ),
                  validator: AppValidators.url,
                ),
                const SizedBox(height: 10),
                TextFormField(
                  controller: keyCtrl,
                  maxLines: 3,
                  decoration: const InputDecoration(
                    labelText: 'Supabase Anon Key',
                  ),
                  validator: (v) =>
                      AppValidators.requiredField(v, 'Anon Key'),
                ),
              ],
            ),
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.of(ctx).pop(),
            child: const Text('Cancel'),
          ),
          ElevatedButton(
            onPressed: () async {
              if (!formKey.currentState!.validate()) return;
              Navigator.of(ctx).pop();
              await ref
                  .read(adminAuthProvider.notifier)
                  .configureSupabase(urlCtrl.text, keyCtrl.text);
            },
            child: const Text('Connect'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final auth = ref.watch(adminAuthProvider);
    final needsConfig = auth.status == AuthStatus.needsSupabaseConfig;

    return Scaffold(
      backgroundColor: AdminColors.background,
      body: SafeArea(
        child: Center(
          child: SingleChildScrollView(
            padding: const EdgeInsets.all(20),
            child: ConstrainedBox(
              constraints: const BoxConstraints(maxWidth: 440),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  // Luxury Emblem
                  Center(
                    child: Container(
                      width: 72,
                      height: 72,
                      decoration: BoxDecoration(
                        color: AdminColors.charcoal,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(color: AdminColors.gold, width: 2),
                      ),
                      child: const Icon(
                        Icons.diamond_rounded,
                        color: AdminColors.goldLight,
                        size: 38,
                      ),
                    ),
                  ),
                  const SizedBox(height: 16),
                  const Text(
                    AppConstants.shopName,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 24,
                      fontWeight: FontWeight.w800,
                      color: AdminColors.charcoal,
                      letterSpacing: 0.4,
                    ),
                  ),
                  const SizedBox(height: 4),
                  const Text(
                    AppConstants.shopAddress,
                    textAlign: TextAlign.center,
                    style: TextStyle(
                      fontSize: 13,
                      color: AdminColors.muted,
                    ),
                  ),
                  const SizedBox(height: 8),
                  Center(
                    child: Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 12,
                        vertical: 4,
                      ),
                      decoration: BoxDecoration(
                        color: AdminColors.goldSoft,
                        borderRadius: BorderRadius.circular(20),
                        border: Border.all(
                          color: AdminColors.gold.withValues(alpha: 0.6),
                        ),
                      ),
                      child: const Text(
                        'ADMIN PANEL  •  AUTHORISED ACCESS ONLY',
                        style: TextStyle(
                          fontSize: 10.5,
                          fontWeight: FontWeight.w800,
                          letterSpacing: 0.8,
                          color: AdminColors.goldDark,
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 24),

                  if (needsConfig) ...[
                    Card(
                      color: AdminColors.goldSoft,
                      child: Padding(
                        padding: const EdgeInsets.all(14),
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Row(
                              children: [
                                Icon(
                                  Icons.cloud_off_rounded,
                                  color: AdminColors.goldDark,
                                ),
                                SizedBox(width: 8),
                                Expanded(
                                  child: Text(
                                    'Supabase backend not connected yet',
                                    style: TextStyle(
                                      fontWeight: FontWeight.w700,
                                      color: AdminColors.charcoal,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                            const SizedBox(height: 6),
                            const Text(
                              'Connect your Supabase project URL & Anon Key (or pass via --dart-define). No fake data is used.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AdminColors.muted,
                              ),
                            ),
                            const SizedBox(height: 10),
                            ElevatedButton.icon(
                              onPressed: auth.loading
                                  ? null
                                  : _showSupabaseSetupDialog,
                              icon: const Icon(Icons.settings_outlined),
                              label: const Text('Configure Supabase'),
                            ),
                          ],
                        ),
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],

                  Card(
                    child: Padding(
                      padding: const EdgeInsets.all(22),
                      child: Form(
                        key: _formKey,
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.stretch,
                          children: [
                            const Text(
                              'Sign In',
                              style: TextStyle(
                                fontSize: 19,
                                fontWeight: FontWeight.w800,
                                color: AdminColors.charcoal,
                              ),
                            ),
                            const SizedBox(height: 4),
                            const Text(
                              'Staff: use your 10-digit phone number & password.\nAdmin: use your authorised email & password.',
                              style: TextStyle(
                                fontSize: 12.5,
                                color: AdminColors.muted,
                              ),
                            ),
                            const SizedBox(height: 18),
                            TextFormField(
                              controller: _emailCtrl,
                              keyboardType: TextInputType.emailAddress,
                              enabled: !needsConfig && !auth.loading,
                              decoration: const InputDecoration(
                                labelText: 'Phone Number or Admin Email',
                                hintText: '10-digit phone or admin@email.com',
                                prefixIcon: Icon(Icons.person_outline_rounded),
                              ),
                              validator: (v) {
                                final s = (v ?? '').trim();
                                if (s.isEmpty) {
                                  return 'Enter phone number or email';
                                }
                                if (s.contains('@')) {
                                  return AppValidators.email(s);
                                }
                                return AppValidators.phone(s);
                              },
                            ),
                            const SizedBox(height: 12),
                            TextFormField(
                              controller: _passwordCtrl,
                              obscureText: _obscure,
                              enabled: !needsConfig && !auth.loading,
                              decoration: InputDecoration(
                                labelText: 'Password',
                                prefixIcon:
                                    const Icon(Icons.lock_outline_rounded),
                                suffixIcon: IconButton(
                                  icon: Icon(
                                    _obscure
                                        ? Icons.visibility_outlined
                                        : Icons.visibility_off_outlined,
                                  ),
                                  onPressed: () =>
                                      setState(() => _obscure = !_obscure),
                                ),
                              ),
                              validator: (v) =>
                                  AppValidators.requiredField(v, 'Password'),
                              onFieldSubmitted: (_) => _submit(),
                            ),
                            Align(
                              alignment: Alignment.centerRight,
                              child: TextButton(
                                onPressed:
                                    needsConfig ? null : _showForgotPasswordDialog,
                                child: const Text(
                                  'Forgot password?',
                                  style: TextStyle(color: AdminColors.goldDark),
                                ),
                              ),
                            ),
                            if (auth.error != null) ...[
                              Container(
                                padding: const EdgeInsets.all(10),
                                decoration: BoxDecoration(
                                  color: AdminColors.dangerSoft,
                                  borderRadius: BorderRadius.circular(10),
                                ),
                                child: Text(
                                  auth.error!,
                                  style: const TextStyle(
                                    color: AdminColors.danger,
                                    fontSize: 12.5,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 12),
                            ],
                            FilledButton(
                              onPressed: (needsConfig || auth.loading)
                                  ? null
                                  : _submit,
                              child: auth.loading
                                  ? const SizedBox(
                                      height: 20,
                                      width: 20,
                                      child: CircularProgressIndicator(
                                        strokeWidth: 2,
                                        color: Colors.white,
                                      ),
                                    )
                                  : const Text('Sign In to Admin Panel'),
                            ),
                            const SizedBox(height: 10),
                            OutlinedButton.icon(
                              onPressed: () {
                                Navigator.of(context).push(
                                  MaterialPageRoute(
                                    builder: (_) => const EmployeeFormScreen(
                                      isSelfSignup: true,
                                    ),
                                  ),
                                );
                              },
                              icon: const Icon(
                                Icons.person_add_alt_1_outlined,
                                size: 18,
                              ),
                              label: const Text('Create Account'),
                            ),
                          ],
                        ),
                      ),
                    ),
                  ),
                  const SizedBox(height: 12),
                  if (!needsConfig)
                    TextButton.icon(
                      onPressed: _showSupabaseSetupDialog,
                      icon: const Icon(Icons.cloud_done_outlined, size: 16),
                      label: const Text(
                        'Change Supabase Project',
                        style: TextStyle(fontSize: 12),
                      ),
                    ),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }
}
