import 'package:flutter/material.dart';

import '../theme/admin_theme.dart';

class AdminKpiCard extends StatelessWidget {
  final String label;
  final String value;
  final IconData icon;
  final Color? accent;
  final Color? accentBg;
  final String? subtitle;
  final VoidCallback? onTap;

  const AdminKpiCard({
    super.key,
    required this.label,
    required this.value,
    required this.icon,
    this.accent,
    this.accentBg,
    this.subtitle,
    this.onTap,
  });

  @override
  Widget build(BuildContext context) {
    final fg = accent ?? AdminColors.goldDark;
    final bg = accentBg ?? AdminColors.goldSoft;

    return Card(
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(16),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            mainAxisAlignment: MainAxisAlignment.spaceBetween,
            children: [
              Row(
                children: [
                  Expanded(
                    child: Text(
                      label,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AdminColors.muted,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                  ),
                  const SizedBox(width: 6),
                  Container(
                    width: 32,
                    height: 32,
                    decoration: BoxDecoration(
                      color: bg,
                      borderRadius: BorderRadius.circular(10),
                    ),
                    child: Icon(icon, size: 17, color: fg),
                  ),
                ],
              ),
              FittedBox(
                fit: BoxFit.scaleDown,
                alignment: Alignment.centerLeft,
                child: Text(
                  value,
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.w800,
                    color: AdminColors.charcoal,
                  ),
                ),
              ),
              if (subtitle != null)
                Text(
                  subtitle!,
                  style: const TextStyle(
                    fontSize: 11,
                    color: AdminColors.muted,
                  ),
                  maxLines: 1,
                  overflow: TextOverflow.ellipsis,
                ),
            ],
          ),
        ),
      ),
    );
  }
}

class AdminStatusBadge extends StatelessWidget {
  final String label;
  final Color color;
  final Color bgColor;

  const AdminStatusBadge({
    super.key,
    required this.label,
    required this.color,
    required this.bgColor,
  });

  factory AdminStatusBadge.active(bool active) => active
      ? const AdminStatusBadge(
          label: 'Active',
          color: AdminColors.success,
          bgColor: AdminColors.successSoft,
        )
      : const AdminStatusBadge(
          label: 'Inactive',
          color: AdminColors.muted,
          bgColor: AdminColors.surfaceAlt,
        );

  factory AdminStatusBadge.lead(String status) => switch (status) {
        'new' => const AdminStatusBadge(
            label: 'New',
            color: AdminColors.info,
            bgColor: AdminColors.infoSoft,
          ),
        'in_progress' => const AdminStatusBadge(
            label: 'In Progress',
            color: AdminColors.goldDark,
            bgColor: AdminColors.goldSoft,
          ),
        'won' => const AdminStatusBadge(
            label: 'Won',
            color: AdminColors.success,
            bgColor: AdminColors.successSoft,
          ),
        'lost' => const AdminStatusBadge(
            label: 'Lost',
            color: AdminColors.danger,
            bgColor: AdminColors.dangerSoft,
          ),
        _ => AdminStatusBadge(
            label: status,
            color: AdminColors.muted,
            bgColor: AdminColors.surfaceAlt,
          ),
      };

  factory AdminStatusBadge.payment(String status) => switch (status) {
        'paid' => const AdminStatusBadge(
            label: 'Paid',
            color: AdminColors.success,
            bgColor: AdminColors.successSoft,
          ),
        'partial' => const AdminStatusBadge(
            label: 'Partial',
            color: AdminColors.warning,
            bgColor: AdminColors.warningSoft,
          ),
        _ => const AdminStatusBadge(
            label: 'Unpaid',
            color: AdminColors.danger,
            bgColor: AdminColors.dangerSoft,
          ),
      };

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 4),
      decoration: BoxDecoration(
        color: bgColor,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Text(
        label,
        style: TextStyle(
          color: color,
          fontSize: 11,
          fontWeight: FontWeight.w700,
        ),
      ),
    );
  }
}

class AdminLoadingView extends StatelessWidget {
  final String message;
  const AdminLoadingView({super.key, this.message = 'Loading from Supabase...'});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(color: AdminColors.goldDark),
            const SizedBox(height: 12),
            Text(
              message,
              style: const TextStyle(color: AdminColors.muted, fontSize: 13),
            ),
          ],
        ),
      ),
    );
  }
}

class AdminErrorView extends StatelessWidget {
  final String error;
  final VoidCallback? onRetry;
  const AdminErrorView({super.key, required this.error, this.onRetry});

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const Icon(
                  Icons.error_outline_rounded,
                  size: 40,
                  color: AdminColors.danger,
                ),
                const SizedBox(height: 10),
                const Text(
                  'Unable to load data',
                  style: TextStyle(fontSize: 16, fontWeight: FontWeight.w700),
                ),
                const SizedBox(height: 6),
                Text(
                  error,
                  textAlign: TextAlign.center,
                  style: const TextStyle(
                    fontSize: 12.5,
                    color: AdminColors.muted,
                  ),
                ),
                if (onRetry != null) ...[
                  const SizedBox(height: 14),
                  FilledButton.icon(
                    onPressed: onRetry,
                    icon: const Icon(Icons.refresh, size: 18),
                    label: const Text('Retry'),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AdminEmptyView extends StatelessWidget {
  final IconData icon;
  final String title;
  final String subtitle;
  final String? actionLabel;
  final VoidCallback? onAction;

  const AdminEmptyView({
    super.key,
    required this.icon,
    required this.title,
    required this.subtitle,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Center(
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.symmetric(horizontal: 24, vertical: 30),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Container(
                  width: 56,
                  height: 56,
                  decoration: BoxDecoration(
                    color: AdminColors.goldSoft,
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: Icon(icon, size: 28, color: AdminColors.goldDark),
                ),
                const SizedBox(height: 12),
                Text(
                  title,
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                    color: AdminColors.charcoal,
                  ),
                  textAlign: TextAlign.center,
                ),
                const SizedBox(height: 4),
                Text(
                  subtitle,
                  style: const TextStyle(
                    fontSize: 13,
                    color: AdminColors.muted,
                  ),
                  textAlign: TextAlign.center,
                ),
                if (actionLabel != null && onAction != null) ...[
                  const SizedBox(height: 16),
                  FilledButton.icon(
                    onPressed: onAction,
                    icon: const Icon(Icons.add, size: 18),
                    label: Text(actionLabel!),
                  ),
                ],
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class AdminSectionHeader extends StatelessWidget {
  final String title;
  final String? actionLabel;
  final VoidCallback? onAction;

  const AdminSectionHeader({
    super.key,
    required this.title,
    this.actionLabel,
    this.onAction,
  });

  @override
  Widget build(BuildContext context) {
    return Row(
      children: [
        Expanded(
          child: Text(
            title,
            style: const TextStyle(
              fontSize: 15.5,
              fontWeight: FontWeight.w800,
              color: AdminColors.charcoal,
            ),
            maxLines: 1,
            overflow: TextOverflow.ellipsis,
          ),
        ),
        if (actionLabel != null && onAction != null)
          TextButton(
            onPressed: onAction,
            child: Text(
              actionLabel!,
              style: const TextStyle(
                color: AdminColors.goldDark,
                fontWeight: FontWeight.w700,
              ),
            ),
          ),
      ],
    );
  }
}
