// [LEGACY - COMMENTED OUT FOR PHASE 1 ADMIN PANEL]
// Kept for reference only; active Phase 1 Admin code lives in the new modular structure.
// import 'dart:typed_data';
//
// import 'package:pdf/pdf.dart';
// import 'package:pdf/widgets.dart' as pw;
// import 'package:printing/printing.dart';
// import 'package:url_launcher/url_launcher.dart';
//
// import '../../models/commerce_models.dart';
// import '../../models/core_models.dart';
// import '../../models/enums.dart';
// import '../utils/formatters.dart';
// import 'report_engine.dart';
//
// class PdfService {
//   PdfService._();
//
//   static const PdfColor _emerald = PdfColor.fromInt(0xFF064E3B);
//   static const PdfColor _gold = PdfColor.fromInt(0xFFC89B3C);
//   static const PdfColor _lightBg = PdfColor.fromInt(0xFFF6F7F4);
//   static const PdfColor _border = PdfColor.fromInt(0xFFD9DFD7);
//
//   static String _pdfInr(num v) => 'Rs. ${v.toStringAsFixed(v % 1 == 0 ? 0 : 2)}';
//
//   static Future<Uint8List> buildInvoicePdf({
//     required Bill bill,
//     required BusinessSettings settings,
//   }) async {
//     final doc = pw.Document();
//
//     doc.addPage(
//       pw.MultiPage(
//         pageFormat: PdfPageFormat.a4,
//         margin: const pw.EdgeInsets.all(28),
//         build: (context) => [
//           // Header banner
//           pw.Container(
//             padding: const pw.EdgeInsets.all(18),
//             decoration: const pw.BoxDecoration(
//               color: _emerald,
//               borderRadius: pw.BorderRadius.all(pw.Radius.circular(8)),
//             ),
//             child: pw.Row(
//               mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
//               crossAxisAlignment: pw.CrossAxisAlignment.start,
//               children: [
//                 pw.Column(
//                   crossAxisAlignment: pw.CrossAxisAlignment.start,
//                   children: [
//                     pw.Text(
//                       settings.businessName.toUpperCase(),
//                       style: pw.TextStyle(
//                         color: PdfColors.white,
//                         fontSize: 20,
//                         fontWeight: pw.FontWeight.bold,
//                       ),
//                     ),
//                     pw.SizedBox(height: 4),
//                     pw.Text(
//                       settings.fullAddress,
//                       style: const pw.TextStyle(
//                         color: PdfColors.white,
//                         fontSize: 10,
//                       ),
//                     ),
//                     pw.Text(
//                       'Phone: ${settings.phone}  |  GSTIN: ${settings.gstin}',
//                       style: const pw.TextStyle(
//                         color: PdfColors.white,
//                         fontSize: 9.5,
//                       ),
//                     ),
//                   ],
//                 ),
//                 pw.Column(
//                   crossAxisAlignment: pw.CrossAxisAlignment.end,
//                   children: [
//                     pw.Container(
//                       padding: const pw.EdgeInsets.symmetric(
//                         horizontal: 10,
//                         vertical: 4,
//                       ),
//                       decoration: const pw.BoxDecoration(
//                         color: _gold,
//                         borderRadius: pw.BorderRadius.all(pw.Radius.circular(4)),
//                       ),
//                       child: pw.Text(
//                         bill.status == BillStatus.confirmed
//                             ? 'TAX INVOICE'
//                             : bill.status.label.toUpperCase(),
//                         style: pw.TextStyle(
//                           color: PdfColors.black,
//                           fontSize: 10,
//                           fontWeight: pw.FontWeight.bold,
//                         ),
//                       ),
//                     ),
//                     pw.SizedBox(height: 6),
//                     pw.Text(
//                       bill.invoiceNo,
//                       style: pw.TextStyle(
//                         color: PdfColors.white,
//                         fontSize: 14,
//                         fontWeight: pw.FontWeight.bold,
//                       ),
//                     ),
//                     pw.Text(
//                       AppFormat.dateTime(bill.createdAt),
//                       style: const pw.TextStyle(
//                         color: PdfColors.white,
//                         fontSize: 9,
//                       ),
//                     ),
//                   ],
//                 ),
//               ],
//             ),
//           ),
//           pw.SizedBox(height: 16),
//
//           // Customer & Staff Assignment Boxes
//           pw.Row(
//             crossAxisAlignment: pw.CrossAxisAlignment.start,
//             children: [
//               pw.Expanded(
//                 child: pw.Container(
//                   padding: const pw.EdgeInsets.all(10),
//                   decoration: pw.BoxDecoration(
//                     color: _lightBg,
//                     border: pw.Border.all(color: _border),
//                     borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
//                   ),
//                   child: pw.Column(
//                     crossAxisAlignment: pw.CrossAxisAlignment.start,
//                     children: [
//                       pw.Text(
//                         'BILL TO',
//                         style: pw.TextStyle(
//                           fontSize: 8.5,
//                           fontWeight: pw.FontWeight.bold,
//                           color: _emerald,
//                         ),
//                       ),
//                       pw.SizedBox(height: 4),
//                       pw.Text(
//                         bill.customerName,
//                         style: pw.TextStyle(
//                           fontSize: 12,
//                           fontWeight: pw.FontWeight.bold,
//                         ),
//                       ),
//                       pw.Text(
//                         'Phone: ${bill.customerPhone}',
//                         style: const pw.TextStyle(fontSize: 9.5),
//                       ),
//                       if (bill.customerAddress.isNotEmpty)
//                         pw.Text(
//                           bill.customerAddress,
//                           style: const pw.TextStyle(fontSize: 9),
//                         ),
//                       if (bill.leadNo != null)
//                         pw.Text(
//                           'Lead Ref: ${bill.leadNo}',
//                           style: const pw.TextStyle(fontSize: 9),
//                         ),
//                     ],
//                   ),
//                 ),
//               ),
//               pw.SizedBox(width: 12),
//               pw.Expanded(
//                 child: pw.Container(
//                   padding: const pw.EdgeInsets.all(10),
//                   decoration: pw.BoxDecoration(
//                     color: _lightBg,
//                     border: pw.Border.all(color: _border),
//                     borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
//                   ),
//                   child: pw.Column(
//                     crossAxisAlignment: pw.CrossAxisAlignment.start,
//                     children: [
//                       pw.Text(
//                         'TEAM & STAFF (${bill.assignment.teamName ?? "-"})',
//                         style: pw.TextStyle(
//                           fontSize: 8.5,
//                           fontWeight: pw.FontWeight.bold,
//                           color: _emerald,
//                         ),
//                       ),
//                       pw.SizedBox(height: 4),
//                       pw.Wrap(
//                         spacing: 10,
//                         runSpacing: 2,
//                         children: bill.assignment.incentiveEntries
//                             .map(
//                               (e) => pw.Text(
//                                 '${e.role.label}: ${e.employeeName}',
//                                 style: const pw.TextStyle(fontSize: 8.8),
//                               ),
//                             )
//                             .toList(),
//                       ),
//                     ],
//                   ),
//                 ),
//               ),
//             ],
//           ),
//           pw.SizedBox(height: 16),
//
//           // Items Table
//           pw.TableHelper.fromTextArray(
//             headerDecoration: const pw.BoxDecoration(color: _emerald),
//             headerStyle: pw.TextStyle(
//               color: PdfColors.white,
//               fontSize: 9,
//               fontWeight: pw.FontWeight.bold,
//             ),
//             cellStyle: const pw.TextStyle(fontSize: 8.8),
//             border: pw.TableBorder.all(color: _border, width: 0.6),
//             headerAlignment: pw.Alignment.centerLeft,
//             columnWidths: {
//               0: const pw.FlexColumnWidth(2.6),
//               1: const pw.FlexColumnWidth(0.9),
//               2: const pw.FlexColumnWidth(0.7),
//               3: const pw.FlexColumnWidth(0.9),
//               4: const pw.FlexColumnWidth(1.1),
//               5: const pw.FlexColumnWidth(0.9),
//               6: const pw.FlexColumnWidth(1.2),
//             },
//             headers: [
//               'Item & Variant',
//               'HSN',
//               'Qty',
//               'Wt (g)',
//               'Rate',
//               'Disc',
//               'Amount',
//             ],
//             data: bill.items
//                 .map(
//                   (i) => [
//                     '${i.itemName} - ${i.variantName}\n(${i.categoryName}, GST ${i.gstRate.toStringAsFixed(0)}%)',
//                     i.hsnCode,
//                     '${i.qty} ${i.unit}',
//                     i.totalWeightGrams > 0
//                         ? i.totalWeightGrams.toStringAsFixed(1)
//                         : '-',
//                     _pdfInr(i.unitPrice + i.makingChargePerUnit),
//                     i.discountAmount > 0 ? _pdfInr(i.discountAmount) : '-',
//                     _pdfInr(i.lineTotal),
//                   ],
//                 )
//                 .toList(),
//           ),
//           pw.SizedBox(height: 14),
//
//           // Totals & Payments
//           pw.Row(
//             crossAxisAlignment: pw.CrossAxisAlignment.start,
//             children: [
//               pw.Expanded(
//                 child: pw.Column(
//                   crossAxisAlignment: pw.CrossAxisAlignment.start,
//                   children: [
//                     pw.Text(
//                       'PAYMENT DETAILS',
//                       style: pw.TextStyle(
//                         fontSize: 9,
//                         fontWeight: pw.FontWeight.bold,
//                         color: _emerald,
//                       ),
//                     ),
//                     pw.SizedBox(height: 4),
//                     if (bill.payments.isEmpty)
//                       pw.Text(
//                         'Pending / Unpaid',
//                         style: const pw.TextStyle(fontSize: 9),
//                       )
//                     else
//                       ...bill.payments.map(
//                         (p) => pw.Text(
//                           '${p.mode.label}: ${_pdfInr(p.amount)}${p.reference.isNotEmpty ? " (${p.reference})" : ""}',
//                           style: const pw.TextStyle(fontSize: 9),
//                         ),
//                       ),
//                     pw.SizedBox(height: 6),
//                     pw.Text(
//                       'Paid: ${_pdfInr(bill.amountPaid)}   |   Due: ${_pdfInr(bill.amountDue)}',
//                       style: pw.TextStyle(
//                         fontSize: 9.5,
//                         fontWeight: pw.FontWeight.bold,
//                       ),
//                     ),
//                   ],
//                 ),
//               ),
//               pw.Container(
//                 width: 220,
//                 padding: const pw.EdgeInsets.all(10),
//                 decoration: pw.BoxDecoration(
//                   border: pw.Border.all(color: _border),
//                   borderRadius: const pw.BorderRadius.all(pw.Radius.circular(6)),
//                 ),
//                 child: pw.Column(
//                   children: [
//                     _summaryLine('Subtotal', _pdfInr(bill.subtotal)),
//                     if (bill.billDiscount > 0)
//                       _summaryLine(
//                         'Bill Discount',
//                         '-${_pdfInr(bill.billDiscount)}',
//                       ),
//                     _summaryLine('Taxable Value', _pdfInr(bill.taxableTotal)),
//                     if (bill.splitCgstSgst) ...[
//                       _summaryLine('CGST', _pdfInr(bill.gstTotal / 2)),
//                       _summaryLine('SGST', _pdfInr(bill.gstTotal / 2)),
//                     ] else
//                       _summaryLine('GST', _pdfInr(bill.gstTotal)),
//                     pw.Divider(color: _border),
//                     _summaryLine(
//                       'GRAND TOTAL',
//                       _pdfInr(bill.grandTotal),
//                       bold: true,
//                     ),
//                   ],
//                 ),
//               ),
//             ],
//           ),
//           pw.SizedBox(height: 24),
//           pw.Center(
//             child: pw.Text(
//               settings.invoiceFooter,
//               style: pw.TextStyle(
//                 fontSize: 9.5,
//                 color: _emerald,
//                 fontStyle: pw.FontStyle.italic,
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//
//     return doc.save();
//   }
//
//   static Future<void> printOrShareInvoice({
//     required Bill bill,
//     required BusinessSettings settings,
//   }) async {
//     final bytes = await buildInvoicePdf(bill: bill, settings: settings);
//     await Printing.layoutPdf(
//       onLayout: (_) async => bytes,
//       name: '${bill.invoiceNo}_${bill.customerName}.pdf',
//     );
//   }
//
//   static Future<void> shareInvoicePdf({
//     required Bill bill,
//     required BusinessSettings settings,
//   }) async {
//     final bytes = await buildInvoicePdf(bill: bill, settings: settings);
//     await Printing.sharePdf(
//       bytes: bytes,
//       filename: '${bill.invoiceNo}.pdf',
//     );
//   }
//
//   static Future<bool> openWhatsAppSummary({
//     required Bill bill,
//     required BusinessSettings settings,
//   }) async {
//     final itemLines = bill.items
//         .map((i) => 'â€¢ ${i.itemName} (${i.qty} ${i.unit}): ${AppFormat.inr(i.lineTotal)}')
//         .join('\n');
//     final text = StringBuffer()
//       ..writeln('*${settings.businessName}*')
//       ..writeln(settings.fullAddress)
//       ..writeln('Invoice: *${bill.invoiceNo}* | ${AppFormat.date(bill.createdAt)}')
//       ..writeln('Customer: ${bill.customerName}')
//       ..writeln('--------------------')
//       ..writeln(itemLines)
//       ..writeln('--------------------')
//       ..writeln('Taxable: ${AppFormat.inr(bill.taxableTotal)}')
//       ..writeln('GST: ${AppFormat.inr(bill.gstTotal)}')
//       ..writeln('*Grand Total: ${AppFormat.inr(bill.grandTotal)}*')
//       ..writeln('Paid: ${AppFormat.inr(bill.amountPaid)} | Due: ${AppFormat.inr(bill.amountDue)}')
//       ..writeln(settings.invoiceFooter);
//
//     final digits = bill.customerPhone.replaceAll(RegExp(r'\D'), '');
//     final phone = digits.length == 10 ? '91$digits' : digits;
//     final uri = Uri.parse(
//       'https://wa.me/$phone?text=${Uri.encodeComponent(text.toString())}',
//     );
//     if (await canLaunchUrl(uri)) {
//       return launchUrl(uri, mode: LaunchMode.externalApplication);
//     }
//     return false;
//   }
//
//   static Future<void> exportReportPdf({
//     required ReportType reportType,
//     required List<IncentiveReportRow> rows,
//     required String dateLabel,
//     required BusinessSettings settings,
//   }) async {
//     final doc = pw.Document();
//     final totalIncentive = rows.fold(0.0, (s, r) => s + r.incentiveEarned);
//     final totalSales = rows.fold(0.0, (s, r) => s + r.salesAmount);
//
//     doc.addPage(
//       pw.MultiPage(
//         pageFormat: PdfPageFormat.a4.landscape,
//         margin: const pw.EdgeInsets.all(24),
//         build: (_) => [
//           pw.Container(
//             padding: const pw.EdgeInsets.all(14),
//             decoration: const pw.BoxDecoration(
//               color: _emerald,
//               borderRadius: pw.BorderRadius.all(pw.Radius.circular(6)),
//             ),
//             child: pw.Row(
//               mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
//               children: [
//                 pw.Column(
//                   crossAxisAlignment: pw.CrossAxisAlignment.start,
//                   children: [
//                     pw.Text(
//                       '${settings.businessName} â€” ${reportType.label} Incentive Report',
//                       style: pw.TextStyle(
//                         color: PdfColors.white,
//                         fontSize: 15,
//                         fontWeight: pw.FontWeight.bold,
//                       ),
//                     ),
//                     pw.Text(
//                       '${settings.fullAddress}  |  Period: $dateLabel',
//                       style: const pw.TextStyle(
//                         color: PdfColors.white,
//                         fontSize: 9.5,
//                       ),
//                     ),
//                   ],
//                 ),
//                 pw.Text(
//                   'Total Incentive: ${_pdfInr(totalIncentive)}',
//                   style: pw.TextStyle(
//                     color: _gold,
//                     fontSize: 13,
//                     fontWeight: pw.FontWeight.bold,
//                   ),
//                 ),
//               ],
//             ),
//           ),
//           pw.SizedBox(height: 14),
//           pw.TableHelper.fromTextArray(
//             headerDecoration: const pw.BoxDecoration(color: _emerald),
//             headerStyle: pw.TextStyle(
//               color: PdfColors.white,
//               fontSize: 9,
//               fontWeight: pw.FontWeight.bold,
//             ),
//             cellStyle: const pw.TextStyle(fontSize: 9),
//             border: pw.TableBorder.all(color: _border, width: 0.6),
//             headers: [
//               'Name',
//               'Role / Group',
//               'Bills',
//               'Qty Sold',
//               'Sales Value',
//               'Rate',
//               'Incentive Earned',
//             ],
//             data: rows
//                 .map(
//                   (r) => [
//                     r.title,
//                     r.subtitle,
//                     '${r.billCount}',
//                     '${r.qtySold}',
//                     _pdfInr(r.salesAmount),
//                     r.rateSummary,
//                     _pdfInr(r.incentiveEarned),
//                   ],
//                 )
//                 .toList(),
//           ),
//           pw.SizedBox(height: 10),
//           pw.Align(
//             alignment: pw.Alignment.centerRight,
//             child: pw.Text(
//               'Total Sales: ${_pdfInr(totalSales)}    |    Total Incentive: ${_pdfInr(totalIncentive)}',
//               style: pw.TextStyle(
//                 fontSize: 11,
//                 fontWeight: pw.FontWeight.bold,
//                 color: _emerald,
//               ),
//             ),
//           ),
//         ],
//       ),
//     );
//
//     final bytes = await doc.save();
//     await Printing.layoutPdf(
//       onLayout: (_) async => bytes,
//       name: 'Subhash_Jewellers_${reportType.label}_Report.pdf',
//     );
//   }
//
//   static pw.Widget _summaryLine(String label, String value, {bool bold = false}) {
//     return pw.Padding(
//       padding: const pw.EdgeInsets.symmetric(vertical: 2),
//       child: pw.Row(
//         mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
//         children: [
//           pw.Text(
//             label,
//             style: pw.TextStyle(
//               fontSize: bold ? 10.5 : 9,
//               fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
//               color: bold ? _emerald : PdfColors.black,
//             ),
//           ),
//           pw.Text(
//             value,
//             style: pw.TextStyle(
//               fontSize: bold ? 10.5 : 9,
//               fontWeight: bold ? pw.FontWeight.bold : pw.FontWeight.normal,
//               color: bold ? _emerald : PdfColors.black,
//             ),
//           ),
//         ],
//       ),
//     );
//   }
// }
