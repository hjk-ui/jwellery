import 'dart:typed_data';

import 'package:flutter/material.dart';
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';
import 'package:url_launcher/url_launcher.dart';

import '../../core/constants/app_constants.dart';
import '../../core/theme/admin_theme.dart';
import '../../core/utils/formatters.dart';
import '../../shared/admin_shell.dart';

class BillCompleteIncentiveScreen extends StatefulWidget {
  final Map<String, dynamic> bill;
  final List<Map<String, dynamic>> incentiveShares;
  final int itemCount;
  final Future<Map<String, dynamic>>? saveFuture;

  const BillCompleteIncentiveScreen({
    super.key,
    required this.bill,
    required this.incentiveShares,
    required this.itemCount,
    this.saveFuture,
  });

  @override
  State<BillCompleteIncentiveScreen> createState() =>
      _BillCompleteIncentiveScreenState();
}

class _BillCompleteIncentiveScreenState
    extends State<BillCompleteIncentiveScreen> {
  bool _busy = false;
  late Map<String, dynamic> _bill;
  late List<Map<String, dynamic>> _shares;
  late bool _saving;
  String? _saveError;

  @override
  void initState() {
    super.initState();
    _bill = widget.bill;
    _shares = widget.incentiveShares;
    _saving = widget.saveFuture != null;
    if (widget.saveFuture != null) {
      widget.saveFuture!.then((saved) {
        if (!mounted) return;
        setState(() {
          _bill = saved;
          _shares = List<Map<String, dynamic>>.from(
            saved['incentive_shares'] as List? ?? const [],
          );
          _saving = false;
        });
      }).catchError((Object e) {
        if (!mounted) return;
        setState(() {
          _saving = false;
          _saveError = e.toString();
        });
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text('Failed to save bill: $e')),
        );
      });
    }
  }

  String get _billNo => _bill['bill_number'] as String? ?? 'BILL';
  String get _customerName =>
      (_bill['customer_name'] as String? ?? 'Walk-in').trim();
  double get _finalAmt => (_bill['final_amount'] as num?)?.toDouble() ?? 0;

  double get _totalIncentive => _shares.fold<double>(
    0,
    (s, r) => s + ((r['amount'] as num?)?.toDouble() ?? 0),
  );

  Future<Uint8List> _buildIncentivePdf() async {
    final doc = pw.Document();
    doc.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.all(28),
        build: (_) => [
          pw.Text(
            '${AppConstants.shopName.toUpperCase()} — INCENTIVE SLIP',
            style: pw.TextStyle(fontSize: 16, fontWeight: pw.FontWeight.bold),
          ),
          pw.SizedBox(height: 6),
          pw.Text(
            'Bill #: $_billNo   |   Customer: $_customerName   |   Bill Total: Rs. ${_finalAmt.toStringAsFixed(0)}',
            style: const pw.TextStyle(fontSize: 10.5),
          ),
          pw.Divider(),
          if (_shares.isEmpty)
            pw.Text('No staff incentives assigned on this bill.')
          else
            pw.TableHelper.fromTextArray(
              headers: ['Item', 'Employee', 'Role', '%', 'Incentive'],
              data: _shares
                  .map(
                    (r) => [
                      '${r['item_name'] ?? ''}',
                      '${r['employee_name'] ?? ''}',
                      '${r['role_name'] ?? ''}',
                      '${((r['percentage_applied'] as num?)?.toDouble() ?? 0).toStringAsFixed(1)}%',
                      'Rs. ${((r['amount'] as num?)?.toDouble() ?? 0).toStringAsFixed(2)}',
                    ],
                  )
                  .toList(),
            ),
          pw.SizedBox(height: 12),
          pw.Align(
            alignment: pw.Alignment.centerRight,
            child: pw.Text(
              'Total Incentive: Rs. ${_totalIncentive.toStringAsFixed(2)}',
              style: pw.TextStyle(fontSize: 13, fontWeight: pw.FontWeight.bold),
            ),
          ),
        ],
      ),
    );
    return doc.save();
  }

  String _buildWhatsAppText() {
    final buf = StringBuffer()
      ..writeln('*${AppConstants.shopName} — Bill & Incentive*')
      ..writeln('Bill #: $_billNo')
      ..writeln('Customer: $_customerName')
      ..writeln('Bill Total: ${AppFormat.inrExact(_finalAmt)}')
      ..writeln('Items: ${widget.itemCount}');
    if (_shares.isNotEmpty) {
      buf.writeln('\n*Incentives:*');
      for (final r in _shares) {
        final amt = (r['amount'] as num?)?.toDouble() ?? 0;
        buf.writeln(
          '• ${r['item_name']} — ${r['employee_name']} (${r['role_name']}): ${AppFormat.inrExact(amt)}',
        );
      }
    }
    buf.writeln('\n*Total Incentive: ${AppFormat.inrExact(_totalIncentive)}*');
    return buf.toString();
  }

  Future<void> _onShareAndPrint() async {
    setState(() => _busy = true);
    try {
      if (_saving && widget.saveFuture != null) {
        try {
          await widget.saveFuture;
        } catch (_) {}
      }
      final bytes = await _buildIncentivePdf();
      // 1. First print the incentive
      await Printing.layoutPdf(
        onLayout: (_) async => bytes,
        name: '${_billNo}_incentive.pdf',
      );
      if (!mounted) return;

      // 2. Then show the share popup sheet (WhatsApp & other apps)
      await showModalBottomSheet<void>(
        context: context,
        backgroundColor: AdminColors.surface,
        shape: const RoundedRectangleBorder(
          borderRadius: BorderRadius.vertical(top: Radius.circular(18)),
        ),
        builder: (sheetCtx) => SafeArea(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 14, 16, 16),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Share Incentive & Bill',
                  style: TextStyle(
                    fontSize: 16,
                    fontWeight: FontWeight.w800,
                    color: AdminColors.charcoal,
                  ),
                ),
                const SizedBox(height: 10),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AdminColors.successSoft,
                    child: Icon(Icons.share_rounded, color: AdminColors.success),
                  ),
                  title: const Text(
                    'Share PDF (WhatsApp & Other Apps)',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text(
                    'Opens WhatsApp, Gmail, Telegram & installed apps',
                  ),
                  onTap: () async {
                    Navigator.of(sheetCtx).pop();
                    await Printing.sharePdf(
                      bytes: bytes,
                      filename: '${_billNo}_incentive.pdf',
                    );
                  },
                ),
                ListTile(
                  leading: const CircleAvatar(
                    backgroundColor: AdminColors.goldSoft,
                    child: Icon(
                      Icons.chat_outlined,
                      color: AdminColors.goldDark,
                    ),
                  ),
                  title: const Text(
                    'Send Summary on WhatsApp',
                    style: TextStyle(fontWeight: FontWeight.w700),
                  ),
                  subtitle: const Text('Share text summary directly to WhatsApp'),
                  onTap: () async {
                    Navigator.of(sheetCtx).pop();
                    final uri = Uri.parse(
                      'https://wa.me/?text=${Uri.encodeComponent(_buildWhatsAppText())}',
                    );
                    await launchUrl(uri, mode: LaunchMode.externalApplication);
                  },
                ),
              ],
            ),
          ),
        ),
      );
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      drawer: const AdminDrawer(),
      appBar: AppBar(
        leading: const AdminDrawerMenuButton(),
        title: const Text('Bill Incentive'),
        actions: const [BackButton()],
      ),
      body: ListView(
        padding: const EdgeInsets.all(14),
        children: [
          Card(
            color: _saveError != null
                ? AdminColors.dangerSoft
                : AdminColors.successSoft,
            child: Padding(
              padding: const EdgeInsets.all(14),
              child: Row(
                children: [
                  CircleAvatar(
                    backgroundColor: _saveError != null
                        ? AdminColors.danger
                        : AdminColors.success,
                    child: _saving
                        ? const SizedBox(
                            width: 18,
                            height: 18,
                            child: CircularProgressIndicator(
                              strokeWidth: 2.2,
                              color: Colors.white,
                            ),
                          )
                        : Icon(
                            _saveError != null
                                ? Icons.error_outline_rounded
                                : Icons.check_rounded,
                            color: Colors.white,
                          ),
                  ),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(
                          _saveError != null
                              ? 'Bill Save Error'
                              : (_saving
                                    ? 'Completing & Saving Bill...'
                                    : 'Bill Completed Successfully'),
                          style: const TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AdminColors.charcoal,
                          ),
                        ),
                        const SizedBox(height: 2),
                        Text(
                          '$_billNo • $_customerName • ${AppFormat.inrExact(_finalAmt)}',
                          style: const TextStyle(
                            fontSize: 12.5,
                            fontWeight: FontWeight.w600,
                            color: AdminColors.charcoalSoft,
                          ),
                        ),
                      ],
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
                  Row(
                    children: [
                      const Expanded(
                        child: Text(
                          'Product Incentives',
                          style: TextStyle(
                            fontSize: 15,
                            fontWeight: FontWeight.w800,
                            color: AdminColors.charcoal,
                          ),
                        ),
                      ),
                      Text(
                        'Total: ${AppFormat.inrExact(_totalIncentive)}',
                        style: const TextStyle(
                          fontSize: 14,
                          fontWeight: FontWeight.w800,
                          color: AdminColors.goldDark,
                        ),
                      ),
                    ],
                  ),
                  const Divider(height: 16),
                  if (_shares.isEmpty)
                    const Padding(
                      padding: EdgeInsets.symmetric(vertical: 16),
                      child: Center(
                        child: Text(
                          'No staff incentives assigned for these products.',
                          style: TextStyle(color: AdminColors.muted),
                        ),
                      ),
                    )
                  else
                    for (final r in _shares)
                      Padding(
                        padding: const EdgeInsets.symmetric(vertical: 6),
                        child: Row(
                          children: [
                            Expanded(
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  Text(
                                    '${r['item_name'] ?? ''}',
                                    style: const TextStyle(
                                      fontSize: 13.5,
                                      fontWeight: FontWeight.w800,
                                      color: AdminColors.charcoal,
                                    ),
                                  ),
                                  Text(
                                    '${r['employee_name'] ?? ''} (${r['role_name'] ?? ''}) • ${((r['percentage_applied'] as num?)?.toDouble() ?? 0).toStringAsFixed(1)}%',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: AdminColors.muted,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            Text(
                              AppFormat.inrExact(
                                (r['amount'] as num?)?.toDouble() ?? 0,
                              ),
                              style: const TextStyle(
                                fontSize: 13.5,
                                fontWeight: FontWeight.w800,
                                color: AdminColors.success,
                              ),
                            ),
                          ],
                        ),
                      ),
                ],
              ),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Container(
          padding: const EdgeInsets.fromLTRB(12, 10, 12, 12),
          decoration: const BoxDecoration(
            color: AdminColors.surface,
            border: Border(top: BorderSide(color: AdminColors.border)),
          ),
          child: Row(
            children: [
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: 44,
                  child: FilledButton.icon(
                    style: FilledButton.styleFrom(
                      backgroundColor: AdminColors.goldDark,
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: _busy ? null : _onShareAndPrint,
                    icon: const Icon(Icons.print_rounded, size: 17),
                    label: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Share / Print',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 2,
                child: SizedBox(
                  height: 44,
                  child: OutlinedButton(
                    style: OutlinedButton.styleFrom(
                      side: const BorderSide(color: AdminColors.danger),
                    ),
                    onPressed: () => Navigator.of(context).pop(false),
                    child: const Text(
                      'Exit',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: AdminColors.danger,
                      ),
                    ),
                  ),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                flex: 3,
                child: SizedBox(
                  height: 44,
                  child: FilledButton(
                    style: FilledButton.styleFrom(
                      backgroundColor: const Color(0xFF3E6E58),
                      padding: const EdgeInsets.symmetric(horizontal: 8),
                    ),
                    onPressed: () => Navigator.of(context).pop(true),
                    child: const FittedBox(
                      fit: BoxFit.scaleDown,
                      child: Text(
                        'Another Bill',
                        style: TextStyle(fontWeight: FontWeight.w800),
                      ),
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
