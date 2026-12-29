import 'package:flutter/material.dart';

import '../services/supabase_service.dart';
import '../theme/admin_theme.dart';
import '../utils/responsive.dart';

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
    final isSmall = Responsive.isSmallPhone(context);

    return Card(
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: AdminColors.border),
      ),
      child: InkWell(
        onTap: onTap,
        borderRadius: BorderRadius.circular(12),
        child: Padding(
          padding: EdgeInsets.symmetric(
            horizontal: isSmall ? 8 : 10,
            vertical: isSmall ? 6 : 8,
          ),
          child: Row(
            children: [
              Container(
                width: isSmall ? 30 : 34,
                height: isSmall ? 30 : 34,
                decoration: BoxDecoration(
                  color: bg,
                  borderRadius: BorderRadius.circular(9),
                ),
                child: Icon(icon, size: isSmall ? 16 : 18, color: fg),
              ),
              SizedBox(width: isSmall ? 7 : 9),
              Expanded(
                child: Column(
                  mainAxisAlignment: MainAxisAlignment.center,
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      label,
                      style: TextStyle(
                        fontSize: isSmall ? 10.5 : 11,
                        fontWeight: FontWeight.w600,
                        color: AdminColors.muted,
                        height: 1.1,
                      ),
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                    ),
                    const SizedBox(height: 2),
                    FittedBox(
                      fit: BoxFit.scaleDown,
                      alignment: Alignment.centerLeft,
                      child: Text(
                        value,
                        style: TextStyle(
                          fontSize: isSmall ? 16 : 17.5,
                          fontWeight: FontWeight.w800,
                          color: AdminColors.charcoal,
                          height: 1.1,
                        ),
                      ),
                    ),
                    if (subtitle != null)
                      Text(
                        subtitle!,
                        style: const TextStyle(
                          fontSize: 9.5,
                          color: AdminColors.muted,
                          height: 1.1,
                        ),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                      ),
                  ],
                ),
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

/// Smooth sweeping shimmer wrapper (zero external dependencies).
class AdminShimmer extends StatefulWidget {
  final Widget child;
  const AdminShimmer({super.key, required this.child});

  @override
  State<AdminShimmer> createState() => _AdminShimmerState();
}

class _AdminShimmerState extends State<AdminShimmer>
    with SingleTickerProviderStateMixin {
  late final AnimationController _ctrl;

  @override
  void initState() {
    super.initState();
    _ctrl = AnimationController(
      vsync: this,
      duration: const Duration(milliseconds: 1250),
    )..repeat();
  }

  @override
  void dispose() {
    _ctrl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return AnimatedBuilder(
      animation: _ctrl,
      child: widget.child,
      builder: (_, child) {
        final slide = -1.5 + (_ctrl.value * 3.0);
        return ShaderMask(
          blendMode: BlendMode.srcATop,
          shaderCallback: (bounds) => LinearGradient(
            begin: Alignment(slide - 0.6, -0.2),
            end: Alignment(slide + 0.6, 0.2),
            colors: const [
              Color(0xFFE7E2D8),
              Color(0xFFFBF9F4),
              Color(0xFFE7E2D8),
            ],
            stops: const [0.1, 0.5, 0.9],
          ).createShader(bounds),
          child: child,
        );
      },
    );
  }
}

class AdminSkeletonBox extends StatelessWidget {
  final double? width;
  final double height;
  final double radius;

  const AdminSkeletonBox({
    super.key,
    this.width,
    required this.height,
    this.radius = 8,
  });

  @override
  Widget build(BuildContext context) {
    return Container(
      width: width,
      height: height,
      decoration: BoxDecoration(
        color: const Color(0xFFE7E2D8),
        borderRadius: BorderRadius.circular(radius),
      ),
    );
  }
}

/// Default shimmer skeleton used across all list screens (Leads, Employees,
/// Roles, Billing, Inventory, Categories, Items, Teams, Payments, Incentives, Reports).
class AdminLoadingView extends StatelessWidget {
  final String message;
  final int itemCount;
  const AdminLoadingView({
    super.key,
    this.message = 'Loading...',
    this.itemCount = 6,
  });

  @override
  Widget build(BuildContext context) {
    return AdminShimmer(
      child: ListView.separated(
        shrinkWrap: true,
        physics: const NeverScrollableScrollPhysics(),
        padding: const EdgeInsets.fromLTRB(14, 14, 14, 24),
        itemCount: itemCount,
        separatorBuilder: (_, _) => const SizedBox(height: 10),
        itemBuilder: (_, _) => Card(
          child: Padding(
            padding: const EdgeInsets.all(14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    const AdminSkeletonBox(width: 40, height: 40, radius: 12),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AdminSkeletonBox(width: 150, height: 14),
                          SizedBox(height: 7),
                          AdminSkeletonBox(width: 210, height: 11),
                        ],
                      ),
                    ),
                    const SizedBox(width: 8),
                    const AdminSkeletonBox(width: 58, height: 22, radius: 8),
                  ],
                ),
                const SizedBox(height: 10),
                const Row(
                  children: [
                    Expanded(child: AdminSkeletonBox(height: 10)),
                    SizedBox(width: 10),
                    Expanded(child: AdminSkeletonBox(height: 10)),
                    SizedBox(width: 10),
                    Expanded(child: AdminSkeletonBox(height: 10)),
                  ],
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Home / Dashboard shimmer skeleton matching the hero card + KPI grid + list.
class AdminDashboardSkeleton extends StatelessWidget {
  const AdminDashboardSkeleton({super.key});

  @override
  Widget build(BuildContext context) {
    final pad = Responsive.pagePadding(context);
    final kpiCols = Responsive.kpiColumns(context);
    final kpiHeight = Responsive.kpiTileHeight(context);
    return AdminShimmer(
      child: ListView(
        physics: const NeverScrollableScrollPhysics(),
        padding: EdgeInsets.all(pad),
        children: [
          // Hero summary card placeholder
          Container(
            height: 138,
            padding: const EdgeInsets.all(18),
            decoration: BoxDecoration(
              color: const Color(0xFFE7E2D8),
              borderRadius: BorderRadius.circular(18),
            ),
            child: const Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              mainAxisAlignment: MainAxisAlignment.spaceBetween,
              children: [
                Row(
                  children: [
                    AdminSkeletonBox(width: 34, height: 34, radius: 10),
                    SizedBox(width: 10),
                    AdminSkeletonBox(width: 160, height: 16),
                  ],
                ),
                AdminSkeletonBox(width: 200, height: 28, radius: 10),
                Row(
                  children: [
                    AdminSkeletonBox(width: 90, height: 12),
                    SizedBox(width: 16),
                    AdminSkeletonBox(width: 90, height: 12),
                  ],
                ),
              ],
            ),
          ),
          const SizedBox(height: 14),

          // Adaptive compact KPI grid placeholders
          GridView(
            gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
              crossAxisCount: kpiCols,
              mainAxisSpacing: 8,
              crossAxisSpacing: 8,
              mainAxisExtent: kpiHeight,
            ),
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            children: List.generate(
              4,
              (_) => const Card(
                child: Padding(
                  padding: EdgeInsets.symmetric(horizontal: 10, vertical: 8),
                  child: Row(
                    children: [
                      AdminSkeletonBox(width: 32, height: 32, radius: 9),
                      SizedBox(width: 9),
                      Expanded(
                        child: Column(
                          mainAxisAlignment: MainAxisAlignment.center,
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            AdminSkeletonBox(width: 64, height: 10),
                            SizedBox(height: 5),
                            AdminSkeletonBox(width: 44, height: 16),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
          const SizedBox(height: 16),

          // Section header + quick action pills
          const AdminSkeletonBox(width: 130, height: 15),
          const SizedBox(height: 10),
          const Row(
            children: [
              Expanded(child: AdminSkeletonBox(height: 44, radius: 12)),
              SizedBox(width: 10),
              Expanded(child: AdminSkeletonBox(height: 44, radius: 12)),
            ],
          ),
          const SizedBox(height: 16),

          // Recent items list placeholders
          const AdminSkeletonBox(width: 150, height: 15),
          const SizedBox(height: 10),
          for (var i = 0; i < 3; i++) ...[
            const Card(
              child: Padding(
                padding: EdgeInsets.all(14),
                child: Row(
                  children: [
                    AdminSkeletonBox(width: 38, height: 38, radius: 10),
                    SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          AdminSkeletonBox(width: 140, height: 13),
                          SizedBox(height: 6),
                          AdminSkeletonBox(width: 190, height: 10),
                        ],
                      ),
                    ),
                    AdminSkeletonBox(width: 56, height: 18, radius: 6),
                  ],
                ),
              ),
            ),
            const SizedBox(height: 8),
          ],
        ],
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
    final isOffline = SupabaseService.isNetworkErrorMessage(error);
    final friendlyError = SupabaseService.formatErrorString(error);

    return Center(
      child: SingleChildScrollView(
        padding: const EdgeInsets.all(24),
        child: Card(
          child: Padding(
            padding: const EdgeInsets.all(20),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                Icon(
                  isOffline
                      ? Icons.wifi_off_rounded
                      : Icons.error_outline_rounded,
                  size: 40,
                  color: AdminColors.danger,
                ),
                const SizedBox(height: 10),
                Text(
                  isOffline ? 'No Internet Connection' : 'Unable to load data',
                  style: const TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  friendlyError,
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
      child: SingleChildScrollView(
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

void confirmEditWithSnackBar(
  BuildContext context, {
  required String label,
  required VoidCallback onConfirm,
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  messenger.showSnackBar(
    SnackBar(
      duration: const Duration(seconds: 5),
      content: Row(
        children: [
          Expanded(
            child: Text(
              'Edit "$label"?',
              maxLines: 1,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(
            onPressed: () => messenger.hideCurrentSnackBar(),
            child: const Text('No', style: TextStyle(color: Colors.white70)),
          ),
          TextButton(
            onPressed: () {
              messenger.hideCurrentSnackBar();
              onConfirm();
            },
            child: const Text(
              'Yes',
              style: TextStyle(
                color: Color(0xFFFFEA00),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}

void confirmDeleteWithSnackBar(
  BuildContext context, {
  required String label,
  required VoidCallback onConfirm,
}) {
  final messenger = ScaffoldMessenger.of(context);
  messenger.hideCurrentSnackBar();
  // Step 1 of 2
  messenger.showSnackBar(
    SnackBar(
      backgroundColor: AdminColors.charcoal,
      duration: const Duration(seconds: 6),
      content: Row(
        children: [
          const Icon(
            Icons.warning_amber_rounded,
            color: Color(0xFFFF8A80),
            size: 18,
          ),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              '1/2: Delete "$label"?',
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
            ),
          ),
          TextButton(
            onPressed: () => messenger.hideCurrentSnackBar(),
            child: const Text(
              'Cancel',
              style: TextStyle(color: Colors.white70),
            ),
          ),
          TextButton(
            onPressed: () {
              messenger.hideCurrentSnackBar();
              // Step 2 of 2
              messenger.showSnackBar(
                SnackBar(
                  backgroundColor: AdminColors.danger,
                  duration: const Duration(seconds: 6),
                  content: Row(
                    children: [
                      const Icon(
                        Icons.delete_forever_rounded,
                        color: Colors.white,
                        size: 18,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          '2/2: Final alert! Delete "$label"?',
                          maxLines: 2,
                          overflow: TextOverflow.ellipsis,
                        ),
                      ),
                      TextButton(
                        onPressed: () => messenger.hideCurrentSnackBar(),
                        child: const Text(
                          'No',
                          style: TextStyle(color: Colors.white70),
                        ),
                      ),
                      TextButton(
                        onPressed: () {
                          messenger.hideCurrentSnackBar();
                          onConfirm();
                        },
                        child: const Text(
                          'DELETE',
                          style: TextStyle(
                            color: Colors.white,
                            fontWeight: FontWeight.w900,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
              );
            },
            child: const Text(
              'Next',
              style: TextStyle(
                color: Color(0xFFFF8A80),
                fontWeight: FontWeight.w800,
              ),
            ),
          ),
        ],
      ),
    ),
  );
}
