import 'dart:typed_data';

import 'package:flutter/services.dart' show rootBundle;
import 'package:pdf/pdf.dart';
import 'package:pdf/widgets.dart' as pw;
import 'package:printing/printing.dart';

import '../../core/utils/currency.dart';
import '../../core/utils/date_utils.dart';
import '../models/models.dart';

/// Génère la facture / le devis A4, entièrement sur l'appareil.
class PdfService {
  pw.Font? _regular;
  pw.Font? _medium;
  pw.Font? _semiBold;
  pw.Font? _bold;
  pw.Font? _extraBold;
  Uint8List? _brandLogo;

  static final PdfColor _green = PdfColor.fromInt(0xFF1F7A4D);
  static final PdfColor _greenDeep = PdfColor.fromInt(0xFF145A38);
  static final PdfColor _ink = PdfColor.fromInt(0xFF1A1A17);
  static final PdfColor _muted = PdfColor.fromInt(0xFF6B6A62);
  static final PdfColor _line = PdfColor.fromInt(0xFFCFCDC3);
  static final PdfColor _lineSoft = PdfColor.fromInt(0xFFE4E2DA);
  static final PdfColor _tint = PdfColor.fromInt(0xFFE3F1E9);
  static final PdfColor _paperGrey = PdfColor.fromInt(0xFFFBFBF8);

  static const pw.EdgeInsets _cellPadding =
      pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4);

  Future<void> _loadFonts() async {
    if (_regular != null) return;
    final List<ByteData> data = await Future.wait<ByteData>(<Future<ByteData>>[
      rootBundle.load('assets/fonts/Manrope-Regular.ttf'),
      rootBundle.load('assets/fonts/Manrope-Medium.ttf'),
      rootBundle.load('assets/fonts/Manrope-SemiBold.ttf'),
      rootBundle.load('assets/fonts/Manrope-Bold.ttf'),
      rootBundle.load('assets/fonts/Manrope-ExtraBold.ttf'),
    ]);
    _regular = pw.Font.ttf(data[0]);
    _medium = pw.Font.ttf(data[1]);
    _semiBold = pw.Font.ttf(data[2]);
    _bold = pw.Font.ttf(data[3]);
    _extraBold = pw.Font.ttf(data[4]);
    try {
      final ByteData logo = await rootBundle.load('assets/icon/app_icon.png');
      _brandLogo = logo.buffer.asUint8List();
    } catch (_) {
      _brandLogo = null;
    }
  }

  pw.Font _fontFor(int weight) {
    if (weight >= 800) return _extraBold!;
    if (weight >= 700) return _bold!;
    if (weight >= 600) return _semiBold!;
    if (weight >= 500) return _medium!;
    return _regular!;
  }

  pw.TextStyle _style(
    double size, {
    int weight = 500,
    PdfColor? color,
    double height = 1.35,
    double letterSpacing = 0,
  }) {
    return pw.TextStyle(
      font: _fontFor(weight),
      fontSize: size,
      color: color ?? _ink,
      height: height,
      letterSpacing: letterSpacing,
    );
  }

  Future<Uint8List> buildDocument(
    RentalDocument document,
    CompanySettings settings,
  ) async {
    await _loadFonts();

    final pw.ThemeData theme = pw.ThemeData.withFont(
      base: _regular!,
      bold: _bold!,
      fontFallback: <pw.Font>[pw.Font.helvetica()],
    );

    final pw.Document pdf = pw.Document(
      title: '${document.type.label} ${document.number}'.trim(),
      author: settings.name,
      subject: '${document.type.label} — ${document.clientDisplayName}',
      creator: 'Poteau Teck',
    );

    pdf.addPage(
      pw.MultiPage(
        pageFormat: PdfPageFormat.a4,
        margin: const pw.EdgeInsets.fromLTRB(28, 26, 28, 38),
        theme: theme,
        header: (pw.Context context) => context.pageNumber == 1
            ? pw.SizedBox()
            : _compactHeader(document, settings),
        footer: (pw.Context context) => _footer(settings, context),
        build: (pw.Context context) => <pw.Widget>[
          _companyHeader(settings),
          if (document.contractEnabled) ...<pw.Widget>[
            pw.SizedBox(height: 8),
            _contractBox(
              (document.contractText ?? '').trim().isEmpty
                  ? settings.contractText
                  : document.contractText!,
            ),
          ],
          pw.SizedBox(height: 8),
          _banner(document),
          pw.SizedBox(height: 8),
          _clientAndDates(document),
          pw.SizedBox(height: 8),
          _linesTable(document),
          if (document.deposit > 0) ...<pw.Widget>[
            pw.SizedBox(height: 6),
            _deposit(document.deposit),
          ],
          pw.SizedBox(height: 6),
          _totals(document),
          if (document.isInvoice && document.hasRentals) ...<pw.Widget>[
            pw.SizedBox(height: 12),
            _returns(document),
          ],
          if ((document.otherInfo ?? '').trim().isNotEmpty) ...<pw.Widget>[
            pw.SizedBox(height: 10),
            _otherInfo(document.otherInfo!.trim()),
          ],
          pw.SizedBox(height: 12),
          pw.Text(
            'Fait le ${AppDate.format(document.createdAt)}',
            style: _style(8.5, color: _muted),
          ),
          pw.SizedBox(height: 8),
          _signatures(),
        ],
      ),
    );

    return pdf.save();
  }

  Future<void> printDocument(
    RentalDocument document,
    CompanySettings settings,
  ) async {
    await Printing.layoutPdf(
      name: filenameFor(document),
      onLayout: (PdfPageFormat format) => buildDocument(document, settings),
    );
  }

  Future<void> shareDocument(
    RentalDocument document,
    CompanySettings settings,
  ) async {
    final Uint8List bytes = await buildDocument(document, settings);
    await Printing.sharePdf(bytes: bytes, filename: filenameFor(document));
  }

  String filenameFor(RentalDocument document) {
    final String number =
        document.number.trim().isEmpty ? 'apercu' : document.number.trim();
    final String safe = number.replaceAll(RegExp(r'[^A-Za-z0-9_-]+'), '_');
    return '$safe.pdf';
  }

  pw.Widget _compactHeader(
    RentalDocument document,
    CompanySettings settings,
  ) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(bottom: 5),
      margin: const pw.EdgeInsets.only(bottom: 8),
      decoration: pw.BoxDecoration(
        border: pw.Border(bottom: pw.BorderSide(color: _lineSoft, width: 0.6)),
      ),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: <pw.Widget>[
          pw.Text(
            settings.name.toUpperCase(),
            style: _style(7.5, weight: 800, color: _greenDeep),
          ),
          pw.Text(
            '${document.type.documentTitle} N° ${document.numberDisplay}',
            style: _style(7.5, color: _muted),
          ),
        ],
      ),
    );
  }

  pw.Widget _footer(CompanySettings settings, pw.Context context) {
    return pw.Container(
      padding: const pw.EdgeInsets.only(top: 5),
      margin: const pw.EdgeInsets.only(top: 8),
      decoration: pw.BoxDecoration(
        border: pw.Border(top: pw.BorderSide(color: _lineSoft, width: 0.6)),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.stretch,
        children: <pw.Widget>[
          if (settings.footerText.trim().isNotEmpty)
            pw.Text(
              settings.footerText,
              textAlign: pw.TextAlign.center,
              style: _style(7, color: _muted),
            ),
          pw.SizedBox(height: 2),
          pw.Row(
            mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
            children: <pw.Widget>[
              pw.Text(
                settings.contactLine,
                style: _style(6.6, color: _muted),
              ),
              pw.Text(
                'Page ${context.pageNumber} / ${context.pagesCount}',
                style: _style(6.6, color: _muted),
              ),
            ],
          ),
        ],
      ),
    );
  }

  pw.Widget _companyHeader(CompanySettings settings) {
    final List<String> phones = <String>[
      if (settings.phone1.trim().isNotEmpty) settings.phone1.trim(),
      if (settings.phone2.trim().isNotEmpty) settings.phone2.trim(),
    ];

    final pw.Widget logo = settings.hasLogo
        ? pw.Container(
            width: 46,
            height: 46,
            padding: const pw.EdgeInsets.all(2),
            decoration: pw.BoxDecoration(
              border: pw.Border.all(color: _line, width: 0.5),
              borderRadius: pw.BorderRadius.circular(5),
            ),
            child: pw.Image(
              pw.MemoryImage(settings.logoBytes!),
              fit: pw.BoxFit.contain,
            ),
          )
        : _brandLogo != null
            ? pw.ClipRRect(
                horizontalRadius: 7,
                verticalRadius: 7,
                child: pw.Image(
                  pw.MemoryImage(_brandLogo!),
                  width: 46,
                  height: 46,
                  fit: pw.BoxFit.cover,
                ),
              )
            : pw.Container(
                width: 46,
                height: 46,
                alignment: pw.Alignment.center,
                decoration: pw.BoxDecoration(
                  color: _green,
                  borderRadius: pw.BorderRadius.circular(7),
                ),
                child: pw.Text(
                  'PT',
                  style: _style(15, weight: 800, color: PdfColors.white),
                ),
              );

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: <pw.Widget>[
        pw.Row(
          crossAxisAlignment: pw.CrossAxisAlignment.start,
          children: <pw.Widget>[
            logo,
            pw.SizedBox(width: 9),
            pw.Expanded(
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.start,
                children: <pw.Widget>[
                  pw.Text(
                    settings.name.toUpperCase(),
                    style: _style(
                      15,
                      weight: 800,
                      color: _greenDeep,
                      height: 1.1,
                      letterSpacing: 0.2,
                    ),
                  ),
                  pw.SizedBox(height: 3),
                  pw.Text(
                    settings.activities,
                    style: _style(8.2, color: _muted, height: 1.3),
                  ),
                ],
              ),
            ),
            pw.SizedBox(width: 8),
            pw.SizedBox(
              width: 130,
              child: pw.Column(
                crossAxisAlignment: pw.CrossAxisAlignment.end,
                children: <pw.Widget>[
                  if (phones.isNotEmpty)
                    pw.Text(
                      phones.join('\n'),
                      textAlign: pw.TextAlign.right,
                      style: _style(7.8, height: 1.35),
                    ),
                  if (settings.email.trim().isNotEmpty)
                    pw.Text(
                      settings.email.trim(),
                      textAlign: pw.TextAlign.right,
                      style: _style(7.5, color: _muted),
                    ),
                ],
              ),
            ),
          ],
        ),
        pw.SizedBox(height: 5),
        pw.Text(settings.address, style: _style(7.8, color: _muted)),
        if (settings.legalLine.trim().isNotEmpty)
          pw.Text(settings.legalLine, style: _style(7.3, color: _muted)),
        pw.SizedBox(height: 6),
        pw.Container(height: 2, color: _green),
      ],
    );
  }

  pw.Widget _contractBox(String text) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(7),
      decoration: pw.BoxDecoration(
        color: _paperGrey,
        border: pw.Border.all(color: _lineSoft, width: 0.6),
        borderRadius: pw.BorderRadius.circular(2),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          pw.Text(
            'CONTRAT DE LOCATION',
            style: _style(
              8,
              weight: 800,
              color: _greenDeep,
              letterSpacing: 0.6,
            ),
          ),
          pw.SizedBox(height: 3),
          pw.Text(text, style: _style(7.6, color: _muted, height: 1.35)),
        ],
      ),
    );
  }

  pw.Widget _banner(RentalDocument document) {
    return pw.Container(
      color: _green,
      padding: const pw.EdgeInsets.symmetric(horizontal: 9, vertical: 6),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: <pw.Widget>[
          pw.Text(
            document.type.documentTitle,
            style: _style(
              13.5,
              weight: 800,
              color: PdfColors.white,
              letterSpacing: 0.5,
            ),
          ),
          pw.Text(
            'N° ${document.numberDisplay}',
            style: _style(11, weight: 800, color: PdfColors.white),
          ),
        ],
      ),
    );
  }

  pw.Widget _clientAndDates(RentalDocument document) {
    return pw.Row(
      crossAxisAlignment: pw.CrossAxisAlignment.start,
      children: <pw.Widget>[
        pw.Expanded(flex: 5, child: _clientBox(document)),
        pw.SizedBox(width: 7),
        pw.Expanded(flex: 6, child: _datesBox(document)),
      ],
    );
  }

  pw.Widget _clientBox(RentalDocument document) {
    final List<String> phones = <String>[
      if ((document.clientPhone ?? '').trim().isNotEmpty)
        'Tél : ${document.clientPhone!.trim()}',
      if ((document.clientWhatsapp ?? '').trim().isNotEmpty &&
          document.clientWhatsapp!.trim() !=
              (document.clientPhone ?? '').trim())
        'WhatsApp : ${document.clientWhatsapp!.trim()}',
    ];

    return _paperBox(
      title: 'CLIENT',
      children: <pw.Widget>[
        pw.Text(
          '${document.clientType.documentLabel} : ${document.clientDisplayName}',
          style: _style(8.8, weight: 800),
        ),
        if (document.clientType == ClientType.company &&
            (document.clientIfu ?? '').trim().isNotEmpty)
          _smallLine('IFU : ${document.clientIfu!.trim()}'),
        if (phones.isNotEmpty) _smallLine(phones.join(' · ')),
        _smallLine('Chantier : ${document.siteDisplayName}'),
        for (final DocumentContact contact in document.contacts)
          if (contact.isNotEmpty)
            _smallLine('${contact.role} : ${contact.display}'),
      ],
    );
  }

  pw.Widget _datesBox(RentalDocument document) {
    final String? day21 = document.twentyFirstDay == null
        ? null
        : AppDate.format(document.twentyFirstDay);

    return _paperBox(
      title: 'DATES',
      children: <pw.Widget>[
        _kvRow(
          'Durée du contrat',
          AppDate.durationLabel(document.durationDays),
          strong: true,
        ),
        _kvRow('Date de départ', AppDate.format(document.departureDate)),
        _kvRow(
          'Date de retour prévue',
          AppDate.format(document.plannedReturnDate),
          strong: true,
        ),
        if (document.isQuote)
          _kvRow(
            'Valable jusqu\'au',
            AppDate.format(document.validUntil),
            strong: true,
          ),
        if ((document.transport ?? '').trim().isNotEmpty)
          _kvRow('Transport', document.transport!.trim()),
        if (document.slabDate != null) ...<pw.Widget>[
          pw.Padding(
            padding: const pw.EdgeInsets.symmetric(vertical: 3),
            child: pw.Divider(height: 0.6, color: _lineSoft),
          ),
          _kvRow(
            'Date de réalisation de la dalle',
            AppDate.format(document.slabDate),
          ),
          if (day21 != null)
            pw.Container(
              margin: const pw.EdgeInsets.only(top: 2),
              padding:
                  const pw.EdgeInsets.symmetric(horizontal: 5, vertical: 3),
              decoration: pw.BoxDecoration(
                color: _tint,
                borderRadius: pw.BorderRadius.circular(2),
              ),
              child: pw.Row(
                mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                children: <pw.Widget>[
                  pw.Text(
                    '21e jour',
                    style: _style(7.8, weight: 800, color: _greenDeep),
                  ),
                  pw.Text(
                    day21,
                    style: _style(8.6, weight: 800, color: _greenDeep),
                  ),
                ],
              ),
            ),
        ],
      ],
    );
  }

  pw.Widget _paperBox({
    required String title,
    required List<pw.Widget> children,
  }) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(7),
      decoration: pw.BoxDecoration(
        border: pw.Border.all(color: _lineSoft, width: 0.6),
        borderRadius: pw.BorderRadius.circular(2),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          pw.Text(
            title,
            style: _style(
              7.2,
              weight: 800,
              color: _greenDeep,
              letterSpacing: 0.7,
            ),
          ),
          pw.SizedBox(height: 4),
          ...children,
        ],
      ),
    );
  }

  pw.Widget _smallLine(String text) {
    return pw.Padding(
      padding: const pw.EdgeInsets.only(top: 1.5),
      child: pw.Text(text, style: _style(7.8)),
    );
  }

  pw.Widget _kvRow(String label, String value, {bool strong = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          pw.Expanded(
            child: pw.Text(label, style: _style(7.4, color: _muted)),
          ),
          pw.SizedBox(width: 4),
          pw.Text(
            value,
            style: _style(
              strong ? 8.4 : 8,
              weight: strong ? 800 : 600,
              color: strong ? _greenDeep : _ink,
            ),
          ),
        ],
      ),
    );
  }

  pw.Widget _linesTable(RentalDocument document) {
    return pw.Table(
      border: pw.TableBorder(
        horizontalInside: pw.BorderSide(color: _lineSoft, width: 0.5),
        top: pw.BorderSide(color: _line, width: 0.7),
        bottom: pw.BorderSide(color: _line, width: 0.7),
      ),
      columnWidths: <int, pw.TableColumnWidth>{
        0: const pw.FlexColumnWidth(3.4),
        1: const pw.FixedColumnWidth(28),
        2: const pw.FlexColumnWidth(1.5),
        3: const pw.FlexColumnWidth(1.9),
        4: const pw.FlexColumnWidth(2.1),
      },
      children: <pw.TableRow>[
        pw.TableRow(
          repeat: true,
          decoration: pw.BoxDecoration(color: _tint),
          children: <pw.Widget>[
            _th('Désignation', align: pw.TextAlign.left),
            _th('Qté', align: pw.TextAlign.center),
            _th('Période', align: pw.TextAlign.center),
            _th('Prix', align: pw.TextAlign.right),
            _th('Montant', align: pw.TextAlign.right),
          ],
        ),
        for (final DocumentLine line in document.lines)
          pw.TableRow(
            children: <pw.Widget>[
              pw.Padding(
                padding: _cellPadding,
                child: pw.Column(
                  crossAxisAlignment: pw.CrossAxisAlignment.start,
                  children: <pw.Widget>[
                    pw.Text(
                      line.designation,
                      style: _style(8.3, weight: 800),
                    ),
                    if ((line.detail ?? '').trim().isNotEmpty)
                      pw.Text(
                        line.detail!.trim(),
                        style: _style(7, color: _muted),
                      ),
                    if (line.sold)
                      pw.Text(
                        'vendue',
                        style: _style(6.8, weight: 700, color: _green),
                      ),
                  ],
                ),
              ),
              pw.Padding(
                padding: _cellPadding,
                child: pw.Text(
                  '${line.quantity}',
                  textAlign: pw.TextAlign.center,
                  style: _style(8),
                ),
              ),
              pw.Padding(
                padding: _cellPadding,
                child: pw.Text(
                  line.periodDisplay,
                  textAlign: pw.TextAlign.center,
                  style: _style(8),
                ),
              ),
              pw.Padding(
                padding: _cellPadding,
                child: pw.Text(
                  line.priceMode == PriceMode.fixed
                      ? 'Fixe'
                      : formatFcfa(line.unitPrice),
                  textAlign: pw.TextAlign.right,
                  style: _style(7.7),
                ),
              ),
              pw.Padding(
                padding: _cellPadding,
                child: pw.Text(
                  formatFcfa(line.amount),
                  textAlign: pw.TextAlign.right,
                  style: _style(8.1, weight: 800),
                ),
              ),
            ],
          ),
      ],
    );
  }

  pw.Widget _th(String text, {required pw.TextAlign align}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      child: pw.Text(
        text,
        textAlign: align,
        style: _style(
          7.2,
          weight: 800,
          color: _greenDeep,
          letterSpacing: 0.3,
        ),
      ),
    );
  }

  pw.Widget _deposit(int amount) {
    return pw.Align(
      alignment: pw.Alignment.centerLeft,
      child: pw.Container(
        padding: const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
        decoration: pw.BoxDecoration(
          color: _paperGrey,
          border: pw.Border.all(color: _tint, width: 0.8),
          borderRadius: pw.BorderRadius.circular(2),
        ),
        child: pw.Row(
          mainAxisSize: pw.MainAxisSize.min,
          children: <pw.Widget>[
            pw.Text(
              'Caution : ',
              style: _style(7.8, weight: 700),
            ),
            pw.Text(
              formatFcfa(amount),
              style: _style(8.2, weight: 800),
            ),
            pw.Text(
              ' (information)',
              style: _style(7, color: _muted),
            ),
          ],
        ),
      ),
    );
  }

  pw.Widget _totals(RentalDocument document) {
    return pw.Align(
      alignment: pw.Alignment.centerRight,
      child: pw.SizedBox(
        width: 230,
        child: pw.Column(
          crossAxisAlignment: pw.CrossAxisAlignment.stretch,
          children: <pw.Widget>[
            _totalRow('Montant total', formatFcfa(document.totalAmount)),
            _totalRow(
              'Remise',
              '− ${formatFcfa(document.discount)}',
            ),
            pw.Padding(
              padding: const pw.EdgeInsets.symmetric(vertical: 3),
              child: pw.Divider(height: 0.6, color: _lineSoft),
            ),
            _totalRow(
              'Montant à payer',
              formatFcfa(document.payableAmount),
              strong: true,
            ),
            if (document.isInvoice) ...<pw.Widget>[
              _totalRow('Total payé', formatFcfa(document.paidAmount)),
              pw.Container(
                margin: const pw.EdgeInsets.only(top: 2),
                padding:
                    const pw.EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: pw.BoxDecoration(
                  color: _tint,
                  borderRadius: pw.BorderRadius.circular(2),
                ),
                child: pw.Row(
                  mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
                  children: <pw.Widget>[
                    pw.Text(
                      'Reste à payer',
                      style: _style(8, weight: 800, color: _greenDeep),
                    ),
                    pw.Text(
                      formatFcfa(document.balanceDue),
                      style: _style(9, weight: 800, color: _greenDeep),
                    ),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
    );
  }

  pw.Widget _totalRow(String label, String value, {bool strong = false}) {
    return pw.Padding(
      padding: const pw.EdgeInsets.symmetric(vertical: 1),
      child: pw.Row(
        mainAxisAlignment: pw.MainAxisAlignment.spaceBetween,
        children: <pw.Widget>[
          pw.Text(
            label,
            style: _style(
              7.8,
              weight: strong ? 800 : 500,
              color: strong ? _ink : _muted,
            ),
          ),
          pw.Text(
            value,
            style: _style(strong ? 8.6 : 8, weight: strong ? 800 : 600),
          ),
        ],
      ),
    );
  }

  pw.Widget _returns(RentalDocument document) {
    final List<DocumentLine> lines = document.lines
        .where((DocumentLine line) => line.returnedQuantity > 0)
        .toList();

    final pw.Widget checkbox = pw.Container(
      width: 8,
      height: 8,
      alignment: pw.Alignment.center,
      decoration: pw.BoxDecoration(
        border: pw.Border.all(
            color: document.allReturned ? _green : _muted, width: 0.7),
        color: document.allReturned ? _green : null,
      ),
      child: document.allReturned
          ? pw.Text(
              'X',
              style: _style(5.5, weight: 800, color: PdfColors.white),
            )
          : null,
    );

    return pw.Column(
      crossAxisAlignment: pw.CrossAxisAlignment.stretch,
      children: <pw.Widget>[
        pw.Text(
          'RETOURS',
          style: _style(
            8.2,
            weight: 800,
            color: _greenDeep,
            letterSpacing: 0.6,
          ),
        ),
        pw.SizedBox(height: 3),
        if (lines.isEmpty)
          pw.Text(
            'Aucun retour enregistré.',
            style: _style(7.6, color: _muted),
          )
        else
          pw.Table(
            border: pw.TableBorder(
              horizontalInside: pw.BorderSide(color: _lineSoft, width: 0.5),
              top: pw.BorderSide(color: _line, width: 0.7),
              bottom: pw.BorderSide(color: _line, width: 0.7),
            ),
            columnWidths: <int, pw.TableColumnWidth>{
              0: const pw.FlexColumnWidth(1.5),
              1: const pw.FlexColumnWidth(3.3),
              2: const pw.FlexColumnWidth(1.5),
              3: const pw.FlexColumnWidth(1.5),
            },
            children: <pw.TableRow>[
              pw.TableRow(
                repeat: true,
                decoration: pw.BoxDecoration(color: _paperGrey),
                children: <pw.Widget>[
                  _th('Date', align: pw.TextAlign.left),
                  _th('Désignation', align: pw.TextAlign.left),
                  _th('Rendu', align: pw.TextAlign.center),
                  _th('Reste', align: pw.TextAlign.center),
                ],
              ),
              for (final DocumentLine line in lines)
                pw.TableRow(
                  children: <pw.Widget>[
                    pw.Padding(
                      padding: _cellPadding,
                      child: pw.Text(
                        AppDate.format(
                          line.returns
                              .map((LineReturn item) => item.date)
                              .reduce((DateTime a, DateTime b) =>
                                  a.isAfter(b) ? a : b),
                        ),
                        style: _style(7.4),
                      ),
                    ),
                    pw.Padding(
                      padding: _cellPadding,
                      child: pw.Text(line.designation, style: _style(7.8)),
                    ),
                    pw.Padding(
                      padding: _cellPadding,
                      child: pw.Text(
                        '${line.returnedQuantity}',
                        textAlign: pw.TextAlign.center,
                        style: _style(7.8),
                      ),
                    ),
                    pw.Padding(
                      padding: _cellPadding,
                      child: pw.Text(
                        '${line.remainingQuantity}',
                        textAlign: pw.TextAlign.center,
                        style: _style(
                          7.8,
                          weight: 800,
                          color: line.remainingQuantity > 0 ? _greenDeep : _ink,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        pw.SizedBox(height: 4),
        pw.Row(
          children: <pw.Widget>[
            checkbox,
            pw.SizedBox(width: 4),
            pw.Text(
              'Tout ce qui est loué est ramené',
              style: _style(
                7.6,
                weight: 700,
                color: document.allReturned ? _greenDeep : _muted,
              ),
            ),
          ],
        ),
      ],
    );
  }

  pw.Widget _otherInfo(String text) {
    return pw.Container(
      padding: const pw.EdgeInsets.all(6),
      decoration: pw.BoxDecoration(
        color: _paperGrey,
        border: pw.Border.all(color: _lineSoft, width: 0.6),
        borderRadius: pw.BorderRadius.circular(2),
      ),
      child: pw.Column(
        crossAxisAlignment: pw.CrossAxisAlignment.start,
        children: <pw.Widget>[
          pw.Text(
            'AUTRES INFORMATIONS',
            style: _style(
              7.2,
              weight: 800,
              color: _greenDeep,
              letterSpacing: 0.5,
            ),
          ),
          pw.SizedBox(height: 2),
          pw.Text(text, style: _style(7.8)),
        ],
      ),
    );
  }

  pw.Widget _signatures() {
    pw.Widget box(String label) {
      return pw.Container(
        height: 52,
        padding: const pw.EdgeInsets.all(4),
        decoration: pw.BoxDecoration(
          border: pw.Border.all(color: _line, width: 0.6),
        ),
        child: pw.Align(
          alignment: pw.Alignment.topLeft,
          child: pw.Text(
            label,
            style: _style(7.2, color: _muted),
          ),
        ),
      );
    }

    return pw.Row(
      children: <pw.Widget>[
        pw.Expanded(child: box('Le locataire')),
        pw.SizedBox(width: 9),
        pw.Expanded(child: box('Le propriétaire')),
      ],
    );
  }
}
