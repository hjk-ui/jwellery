import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../../core/theme/admin_theme.dart';
import '../billing/billing_admin_screen.dart';

/// Compact bill details shown on a lead card in the index.
class LeadBillIndexSummary extends StatelessWidget {
  final Map<String, dynamic> bill;
  final Map<String, String> employeeNames;
  final VoidCallback? onVersionsTap;
  final Widget? versionsTrailing;
  final bool timeOnly;
  final bool isEstimate;

  const LeadBillIndexSummary({
    super.key,
    required this.bill,
    required this.employeeNames,
    this.onVersionsTap,
    this.versionsTrailing,
    this.timeOnly = false,
    this.isEstimate = false,
  });

  @override
  Widget build(BuildContext context) {
    final items = (bill['bill_items'] as List? ?? const []);
    final totalQty = items.fold<double>(0, (sum, raw) {
      final item = raw as Map;
      final pieces = (item['piece_count'] as num?)?.toDouble() ?? 0;
      if (pieces > 0) return sum + pieces;
      final unit = (item['unit'] as String? ?? 'pc').trim().toLowerCase();
      if (unit == 'gr' || unit == 'gm') return sum + 1;
      final quantity = (item['quantity'] as num?)?.toDouble() ?? 0;
      return sum + quantity;
    });
    final billerFromBill = (bill['biller_name'] as String? ?? '').trim();
    final cashierFromBill = (bill['cashier_name'] as String? ?? '').trim();
    final biller = billerFromBill.isNotEmpty
        ? billerFromBill
        : employeeNames[bill['biller_id'] as String? ?? ''] ?? '';
    final cashier = cashierFromBill.isNotEmpty
        ? cashierFromBill
        : employeeNames[bill['cashier_id'] as String? ?? ''] ?? '';
    final versions = BillVersionStore.versionsFor(
      bill,
      fallbackBiller: biller,
      fallbackCashier: cashier,
      fallbackQty: totalQty,
    );
    final latest = versions.last;
    final date = DateTime.tryParse(
      bill['bill_date'] as String? ?? bill['created_at'] as String? ?? '',
    );
    final amount = (bill['final_amount'] as num?)?.toDouble() ?? 0;
    final quantity = totalQty > 0 ? totalQty : latest.qty;
    final values = [
      '${_number(quantity)} pc',
      _number(amount),
      biller.isNotEmpty
          ? biller
          : (latest.billerName.isNotEmpty ? latest.billerName : '-'),
      cashier.isNotEmpty
          ? cashier
          : (latest.cashierName.isNotEmpty ? latest.cashierName : '-'),
      latest.userName.isNotEmpty ? latest.userName : '-',
    ];

    return Container(
      margin: const EdgeInsets.only(top: 8),
      decoration: BoxDecoration(
        color: AdminColors.surface,
        border: Border.all(color: AdminColors.border),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Container(
            padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
            decoration: const BoxDecoration(
              border: Border(
                bottom: BorderSide(color: AdminColors.border),
              ),
            ),
            child: Builder(
              builder: (_) {
                final custName = (bill['customer_name'] as String? ?? '').trim();
                final displayName = custName.isNotEmpty ? custName : 'Walk-in';
                final dtStr = date == null
                    ? ''
                    : timeOnly
                    ? ' · ${DateFormat('hh:mm a').format(date.toLocal())}'
                    : ' Dt.${DateFormat('dd/MM/yy hh:mm a').format(date.toLocal())}';
                return Text.rich(
                  TextSpan(
                    children: [
                      TextSpan(
                        text: displayName,
                        style: const TextStyle(
                          fontSize: 15,
                          fontWeight: FontWeight.w800,
                          color: AdminColors.charcoal,
                        ),
                      ),
                      TextSpan(
                        text: isEstimate
                            ? ' · Estimate$dtStr'
                            : ' · Bill no ${bill['bill_number'] ?? '-'}$dtStr',
                        style: const TextStyle(
                          fontSize: 12,
                          fontWeight: FontWeight.w600,
                          color: AdminColors.charcoalSoft,
                        ),
                      ),
                    ],
                  ),
                );
              },
            ),
          ),
          _columns(const ['qty', 'amt', 'biller', 'cashier', 'user'], true),
          _columns(values, false),
          const Divider(height: 1.5, thickness: 1.5, color: AdminColors.charcoal),
          InkWell(
            onTap: onVersionsTap,
            child: Padding(
              padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 6),
              child: Row(
                children: [
                  Text(
                    'versions ${versions.length}',
                    style: const TextStyle(
                      fontSize: 12,
                      fontWeight: FontWeight.w600,
                      color: AdminColors.charcoal,
                    ),
                  ),
                  if (onVersionsTap != null)
                    const Icon(
                      Icons.chevron_right_rounded,
                      size: 16,
                      color: AdminColors.muted,
                    ),
                  if (versionsTrailing != null) ...[
                    const Spacer(),
                    versionsTrailing!,
                  ] else if (onVersionsTap != null)
                    const Spacer(),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }

  Widget _columns(List<String> cells, bool header) {
    return Container(
      color: header ? AdminColors.surfaceAlt : AdminColors.surface,
      child: IntrinsicHeight(
        child: Row(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            for (var i = 0; i < cells.length; i++)
              Expanded(
                child: Container(
                  padding: const EdgeInsets.symmetric(
                    horizontal: 6,
                    vertical: 5,
                  ),
                  decoration: BoxDecoration(
                    border: i == cells.length - 1
                        ? null
                        : const Border(
                            right: BorderSide(color: AdminColors.border),
                          ),
                  ),
                  child: Text(
                    cells[i],
                    maxLines: 1,
                    overflow: TextOverflow.ellipsis,
                    style: TextStyle(
                      fontSize: 11.5,
                      fontWeight: header ? FontWeight.w700 : FontWeight.w500,
                      color: AdminColors.charcoal,
                    ),
                  ),
                ),
              ),
          ],
        ),
      ),
    );
  }

  static String _number(double value) => value == value.roundToDouble()
      ? value.round().toString()
      : value.toStringAsFixed(2);
}
