import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../core/theme/app_colors.dart';
import '../core/utils/currency.dart';
import '../core/utils/date_utils.dart';
import '../data/models/models.dart';
import '../providers/settings_provider.dart';
import 'brand_mark.dart';

const Color _ink = AppColors.paperInk;
const Color _muted = AppColors.paperMuted;
const Color _line = AppColors.paperLine;
const Color _lineSoft = AppColors.paperLineSoft;
const Color _green = AppColors.green;
const Color _greenDeep = AppColors.greenDeep;
const Color _tint = AppColors.paperTint;

/// Rendu « papier » d'une facture ou d'un devis, identique dans l'esprit
/// au PDF A4. Le papier reste blanc, même en thème sombre.
class DocumentPaper extends ConsumerWidget {
  const DocumentPaper({super.key, required this.document});

  final RentalDocument document;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final CompanySettings settings = ref.watch(settingsProvider);
    final bool invoice = document.isInvoice;

    return Container(
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(5),
        border: Border.all(color: const Color(0xFFE0DED5)),
        boxShadow: <BoxShadow>[
          BoxShadow(
            color: Colors.black.withOpacity(0.08),
            blurRadius: 24,
            offset: const Offset(0, 10),
          ),
        ],
      ),
      clipBehavior: Clip.antiAlias,
      child: Padding(
        padding:
            EdgeInsets.all(MediaQuery.sizeOf(context).width < 400 ? 14 : 20),
        child: DefaultTextStyle(
          style: const TextStyle(
            fontFamily: 'Manrope',
            fontSize: 9.5,
            height: 1.4,
            color: _ink,
            fontWeight: FontWeight.w500,
          ),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: <Widget>[
              _CompanyHeader(settings: settings),
              if (document.contractEnabled) ...<Widget>[
                const SizedBox(height: 10),
                _ContractBox(
                  text: (document.contractText ?? '').trim().isEmpty
                      ? settings.contractText
                      : document.contractText!,
                ),
              ],
              const SizedBox(height: 10),
              _Banner(
                title: document.type.documentTitle,
                number: document.numberDisplay,
              ),
              const SizedBox(height: 10),
              LayoutBuilder(
                builder: (BuildContext context, BoxConstraints constraints) {
                  final Widget client = _ClientBox(document: document);
                  final Widget dates = _DatesBox(document: document);
                  if (constraints.maxWidth >= 430) {
                    return Row(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: <Widget>[
                        Expanded(flex: 5, child: client),
                        const SizedBox(width: 8),
                        Expanded(flex: 6, child: dates),
                      ],
                    );
                  }
                  return Column(
                    children: <Widget>[
                      client,
                      const SizedBox(height: 8),
                      dates,
                    ],
                  );
                },
              ),
              const SizedBox(height: 10),
              _LinesTable(document: document),
              if (document.deposit > 0) ...<Widget>[
                const SizedBox(height: 8),
                _DepositBox(amount: document.deposit),
              ],
              const SizedBox(height: 8),
              _Totals(document: document),
              if (invoice && document.hasRentals) ...<Widget>[
                const SizedBox(height: 12),
                _ReturnsSection(document: document),
              ],
              if ((document.otherInfo ?? '').trim().isNotEmpty) ...<Widget>[
                const SizedBox(height: 10),
                _OtherInfo(text: document.otherInfo!.trim()),
              ],
              const SizedBox(height: 14),
              Text(
                'Fait le ${AppDate.format(document.createdAt)}',
                style: const TextStyle(fontSize: 9, color: _muted),
              ),
              const SizedBox(height: 10),
              const _Signatures(),
              const SizedBox(height: 14),
              _PaperFooter(settings: settings),
            ],
          ),
        ),
      ),
    );
  }
}

class _CompanyHeader extends StatelessWidget {
  const _CompanyHeader({required this.settings});

  final CompanySettings settings;

  @override
  Widget build(BuildContext context) {
    final List<String> contacts = <String>[
      if (settings.phone1.trim().isNotEmpty) settings.phone1.trim(),
      if (settings.phone2.trim().isNotEmpty) settings.phone2.trim(),
    ];

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: <Widget>[
            if (settings.hasLogo)
              Container(
                width: 48,
                height: 48,
                decoration: BoxDecoration(
                  border: Border.all(color: _lineSoft),
                  borderRadius: BorderRadius.circular(6),
                ),
                clipBehavior: Clip.antiAlias,
                child: Image.memory(settings.logoBytes!, fit: BoxFit.contain),
              )
            else
              const BrandMark(size: 46, withShadow: false),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: <Widget>[
                  Text(
                    settings.name.toUpperCase(),
                    style: const TextStyle(
                      fontSize: 15,
                      height: 1.1,
                      fontWeight: FontWeight.w800,
                      color: _greenDeep,
                      letterSpacing: 0.2,
                    ),
                  ),
                  const SizedBox(height: 3),
                  Text(
                    settings.activities,
                    style: const TextStyle(
                      fontSize: 8.8,
                      height: 1.3,
                      color: _muted,
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 8),
        Wrap(
          spacing: 12,
          runSpacing: 2,
          children: <Widget>[
            _IconLine(icon: Icons.place_outlined, text: settings.address),
            if (contacts.isNotEmpty)
              _IconLine(
                icon: Icons.phone_outlined,
                text: contacts.join(' · '),
              ),
            if (settings.email.trim().isNotEmpty)
              _IconLine(icon: Icons.mail_outline_rounded, text: settings.email),
          ],
        ),
        if (settings.legalLine.trim().isNotEmpty) ...<Widget>[
          const SizedBox(height: 3),
          Text(
            settings.legalLine,
            style: const TextStyle(fontSize: 8, color: _muted),
          ),
        ],
        const SizedBox(height: 8),
        Container(height: 2, color: _green),
      ],
    );
  }
}

class _IconLine extends StatelessWidget {
  const _IconLine({required this.icon, required this.text});

  final IconData icon;
  final String text;

  @override
  Widget build(BuildContext context) {
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: <Widget>[
        Icon(icon, size: 10, color: _greenDeep),
        const SizedBox(width: 3),
        Text(text, style: const TextStyle(fontSize: 8.2, color: _ink)),
      ],
    );
  }
}

class _ContractBox extends StatelessWidget {
  const _ContractBox({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: const Color(0xFFFBFBF8),
        border: Border.all(color: _lineSoft),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Row(
            children: <Widget>[
              Icon(Icons.gavel_rounded, size: 11, color: _greenDeep),
              SizedBox(width: 4),
              Text(
                'CONTRAT DE LOCATION',
                style: TextStyle(
                  fontSize: 8.5,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.5,
                  color: _greenDeep,
                ),
              ),
            ],
          ),
          const SizedBox(height: 3),
          Text(
            text,
            style: const TextStyle(fontSize: 8, height: 1.35, color: _muted),
          ),
        ],
      ),
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.title, required this.number});

  final String title;
  final String number;

  @override
  Widget build(BuildContext context) {
    return Container(
      color: _green,
      padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 7),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            title,
            style: const TextStyle(
              fontSize: 14,
              fontWeight: FontWeight.w800,
              color: Colors.white,
              letterSpacing: 0.6,
            ),
          ),
          Text(
            'N° $number',
            style: const TextStyle(
              fontSize: 11.5,
              fontWeight: FontWeight.w800,
              color: Colors.white,
            ),
          ),
        ],
      ),
    );
  }
}

class _ClientBox extends StatelessWidget {
  const _ClientBox({required this.document});

  final RentalDocument document;

  @override
  Widget build(BuildContext context) {
    final List<String> phones = <String>[
      if ((document.clientPhone ?? '').trim().isNotEmpty)
        'Tél : ${document.clientPhone!.trim()}',
      if ((document.clientWhatsapp ?? '').trim().isNotEmpty &&
          document.clientWhatsapp!.trim() !=
              (document.clientPhone ?? '').trim())
        'WhatsApp : ${document.clientWhatsapp!.trim()}',
    ];

    return _PaperBox(
      title: 'CLIENT',
      icon: Icons.person_outline_rounded,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Text(
            '${document.clientType.documentLabel} : ${document.clientDisplayName}',
            style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 9.8),
          ),
          if (document.clientType == ClientType.company &&
              (document.clientIfu ?? '').trim().isNotEmpty) ...<Widget>[
            const SizedBox(height: 2),
            Text('IFU : ${document.clientIfu!.trim()}'),
          ],
          if (phones.isNotEmpty) ...<Widget>[
            const SizedBox(height: 2),
            Text(phones.join(' · ')),
          ],
          const SizedBox(height: 2),
          Text('Chantier : ${document.siteDisplayName}'),
          for (final DocumentContact contact in document.contacts)
            if (contact.isNotEmpty) ...<Widget>[
              const SizedBox(height: 2),
              Text('${contact.role} : ${contact.display}'),
            ],
        ],
      ),
    );
  }
}

class _DatesBox extends StatelessWidget {
  const _DatesBox({required this.document});

  final RentalDocument document;

  @override
  Widget build(BuildContext context) {
    final String? day21 = document.twentyFirstDay == null
        ? null
        : AppDate.format(document.twentyFirstDay);

    return _PaperBox(
      title: 'DATES',
      icon: Icons.calendar_today_outlined,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          _DateRow(
            label: 'Durée du contrat',
            value: AppDate.durationLabel(document.durationDays),
            strong: true,
          ),
          _DateRow(
            label: 'Date de départ',
            value: AppDate.format(document.departureDate),
          ),
          _DateRow(
            label: 'Date de retour prévue',
            value: AppDate.format(document.plannedReturnDate),
            strong: true,
          ),
          if (document.isQuote)
            _DateRow(
              label: 'Valable jusqu\'au',
              value: AppDate.format(document.validUntil),
              strong: true,
            ),
          if ((document.transport ?? '').trim().isNotEmpty)
            _DateRow(label: 'Transport', value: document.transport!.trim()),
          if (document.slabDate != null) ...<Widget>[
            const Padding(
              padding: EdgeInsets.symmetric(vertical: 4),
              child: Divider(height: 1, color: _line),
            ),
            _DateRow(
              label: 'Date de réalisation de la dalle',
              value: AppDate.format(document.slabDate),
            ),
            if (day21 != null)
              Container(
                margin: const EdgeInsets.only(top: 3),
                padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 4),
                decoration: BoxDecoration(
                  color: _tint,
                  borderRadius: BorderRadius.circular(3),
                ),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: <Widget>[
                    const Text(
                      '21e jour',
                      style: TextStyle(
                        fontWeight: FontWeight.w800,
                        color: _greenDeep,
                        fontSize: 9,
                      ),
                    ),
                    Text(
                      day21,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        color: _greenDeep,
                        fontSize: 10,
                      ),
                    ),
                  ],
                ),
              ),
          ],
        ],
      ),
    );
  }
}

class _DateRow extends StatelessWidget {
  const _DateRow({
    required this.label,
    required this.value,
    this.strong = false,
  });

  final String label;
  final String value;
  final bool strong;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          Expanded(
            child: Text(
              label,
              style: const TextStyle(fontSize: 8.6, color: _muted),
            ),
          ),
          const SizedBox(width: 6),
          Text(
            value,
            style: TextStyle(
              fontSize: strong ? 9.8 : 9.2,
              fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
              color: strong ? _greenDeep : _ink,
            ),
          ),
        ],
      ),
    );
  }
}

class _PaperBox extends StatelessWidget {
  const _PaperBox({
    required this.title,
    required this.icon,
    required this.child,
  });

  final String title;
  final IconData icon;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(8),
      decoration: BoxDecoration(
        color: Colors.white,
        border: Border.all(color: _lineSoft),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: <Widget>[
          Row(
            children: <Widget>[
              Icon(icon, size: 11, color: _greenDeep),
              const SizedBox(width: 4),
              Text(
                title,
                style: const TextStyle(
                  fontSize: 8,
                  fontWeight: FontWeight.w800,
                  letterSpacing: 0.7,
                  color: _greenDeep,
                ),
              ),
            ],
          ),
          const SizedBox(height: 5),
          child,
        ],
      ),
    );
  }
}

class _LinesTable extends StatelessWidget {
  const _LinesTable({required this.document});

  final RentalDocument document;

  @override
  Widget build(BuildContext context) {
    return Table(
      columnWidths: const <int, TableColumnWidth>{
        0: FlexColumnWidth(3.4),
        1: FixedColumnWidth(30),
        2: FlexColumnWidth(1.5),
        3: FlexColumnWidth(1.9),
        4: FlexColumnWidth(2.1),
      },
      border: const TableBorder(
        horizontalInside: BorderSide(color: _lineSoft, width: 0.7),
        top: BorderSide(color: _line, width: 0.8),
        bottom: BorderSide(color: _line, width: 0.8),
      ),
      children: <TableRow>[
        const TableRow(
          decoration: BoxDecoration(color: _tint),
          children: <Widget>[
            _HeaderCell('Désignation', align: TextAlign.left),
            _HeaderCell('Qté', align: TextAlign.center),
            _HeaderCell('Période', align: TextAlign.center),
            _HeaderCell('Prix', align: TextAlign.right),
            _HeaderCell('Montant', align: TextAlign.right),
          ],
        ),
        for (final DocumentLine line in document.lines)
          TableRow(
            children: <Widget>[
              _Cell(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: <Widget>[
                    Text(
                      line.designation,
                      style: const TextStyle(
                        fontWeight: FontWeight.w800,
                        fontSize: 9.2,
                      ),
                    ),
                    if ((line.detail ?? '').trim().isNotEmpty)
                      Text(
                        line.detail!.trim(),
                        style: const TextStyle(fontSize: 7.8, color: _muted),
                      ),
                    if (line.sold)
                      const Text(
                        'vendue',
                        style: TextStyle(
                          fontSize: 7.6,
                          fontWeight: FontWeight.w700,
                          color: _green,
                        ),
                      ),
                  ],
                ),
              ),
              _Cell(
                  child: Text('${line.quantity}', textAlign: TextAlign.center)),
              _Cell(
                  child: Text(line.periodDisplay, textAlign: TextAlign.center)),
              _Cell(
                child: Text(
                  line.priceMode == PriceMode.fixed
                      ? 'Fixe'
                      : formatFcfa(line.unitPrice),
                  textAlign: TextAlign.right,
                  style: const TextStyle(fontSize: 8.6),
                ),
              ),
              _Cell(
                child: Text(
                  formatFcfa(line.amount),
                  textAlign: TextAlign.right,
                  style:
                      const TextStyle(fontWeight: FontWeight.w800, fontSize: 9),
                ),
              ),
            ],
          ),
      ],
    );
  }
}

class _HeaderCell extends StatelessWidget {
  const _HeaderCell(this.text, {required this.align});

  final String text;
  final TextAlign align;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      child: Text(
        text,
        textAlign: align,
        style: const TextStyle(
          fontSize: 7.8,
          fontWeight: FontWeight.w800,
          letterSpacing: 0.3,
          color: _greenDeep,
        ),
      ),
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.child});

  final Widget child;

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 5),
      child: child,
    );
  }
}

class _DepositBox extends StatelessWidget {
  const _DepositBox({required this.amount});

  final int amount;

  @override
  Widget build(BuildContext context) {
    return Align(
      alignment: Alignment.centerLeft,
      child: Container(
        padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 5),
        decoration: BoxDecoration(
          color: const Color(0xFFF4F8F5),
          borderRadius: BorderRadius.circular(3),
          border: Border.all(color: _tint),
        ),
        child: Row(
          mainAxisSize: MainAxisSize.min,
          children: <Widget>[
            const Icon(Icons.shield_outlined, size: 11, color: _greenDeep),
            const SizedBox(width: 4),
            const Text(
              'Caution : ',
              style: TextStyle(fontWeight: FontWeight.w700, fontSize: 8.6),
            ),
            Text(
              formatFcfa(amount),
              style:
                  const TextStyle(fontWeight: FontWeight.w800, fontSize: 9.2),
            ),
            const Text(
              ' (information)',
              style: TextStyle(fontSize: 7.6, color: _muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _Totals extends StatelessWidget {
  const _Totals({required this.document});

  final RentalDocument document;

  @override
  Widget build(BuildContext context) {
    return LayoutBuilder(
      builder: (BuildContext context, BoxConstraints constraints) {
        final double width = (constraints.maxWidth * 0.72).clamp(190.0, 290.0);
        return Align(
          alignment: Alignment.centerRight,
          child: SizedBox(
            width: width,
            child: Column(
              children: <Widget>[
                _TotalRow(label: 'Montant total', value: document.totalAmount),
                _TotalRow(
                  label: 'Remise',
                  value: -document.discount,
                  prefix: '− ',
                ),
                const Divider(height: 7, color: _lineSoft),
                _TotalRow(
                  label: 'Montant à payer',
                  value: document.payableAmount,
                  strong: true,
                ),
                if (document.isInvoice) ...<Widget>[
                  _TotalRow(label: 'Total payé', value: document.paidAmount),
                  Container(
                    margin: const EdgeInsets.only(top: 3),
                    padding:
                        const EdgeInsets.symmetric(horizontal: 7, vertical: 5),
                    decoration: BoxDecoration(
                      color: _tint,
                      borderRadius: BorderRadius.circular(3),
                    ),
                    child: Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: <Widget>[
                        const Text(
                          'Reste à payer',
                          style: TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _greenDeep,
                            fontSize: 9,
                          ),
                        ),
                        Text(
                          formatFcfa(document.balanceDue),
                          style: const TextStyle(
                            fontWeight: FontWeight.w800,
                            color: _greenDeep,
                            fontSize: 10,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ],
            ),
          ),
        );
      },
    );
  }
}

class _TotalRow extends StatelessWidget {
  const _TotalRow({
    required this.label,
    required this.value,
    this.strong = false,
    this.prefix = '',
  });

  final String label;
  final int value;
  final bool strong;
  final String prefix;

  @override
  Widget build(BuildContext context) {
    final String amount =
        value < 0 ? '$prefix${formatFcfa(value.abs())}' : formatFcfa(value);
    return Padding(
      padding: const EdgeInsets.symmetric(vertical: 1),
      child: Row(
        mainAxisAlignment: MainAxisAlignment.spaceBetween,
        children: <Widget>[
          Text(
            label,
            style: TextStyle(
              fontSize: 8.7,
              fontWeight: strong ? FontWeight.w800 : FontWeight.w500,
              color: strong ? _ink : _muted,
            ),
          ),
          Text(
            amount,
            style: TextStyle(
              fontSize: strong ? 9.6 : 8.9,
              fontWeight: strong ? FontWeight.w800 : FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }
}

class _ReturnsSection extends StatelessWidget {
  const _ReturnsSection({required this.document});

  final RentalDocument document;

  @override
  Widget build(BuildContext context) {
    final List<DocumentLine> withReturns = document.lines
        .where((DocumentLine line) => line.returnedQuantity > 0)
        .toList();

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: <Widget>[
        const Row(
          children: <Widget>[
            Icon(Icons.assignment_return_outlined, size: 12, color: _greenDeep),
            SizedBox(width: 4),
            Text(
              'RETOURS',
              style: TextStyle(
                fontSize: 9,
                fontWeight: FontWeight.w800,
                letterSpacing: 0.6,
                color: _greenDeep,
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        if (withReturns.isEmpty)
          const Text(
            'Aucun retour enregistré.',
            style: TextStyle(fontSize: 8.4, color: _muted),
          )
        else
          Table(
            columnWidths: const <int, TableColumnWidth>{
              0: FlexColumnWidth(1.5),
              1: FlexColumnWidth(3.3),
              2: FlexColumnWidth(1.5),
              3: FlexColumnWidth(1.5),
            },
            border: const TableBorder(
              horizontalInside: BorderSide(color: _lineSoft, width: 0.7),
              top: BorderSide(color: _line, width: 0.8),
              bottom: BorderSide(color: _line, width: 0.8),
            ),
            children: <TableRow>[
              const TableRow(
                decoration: BoxDecoration(color: Color(0xFFF4F8F5)),
                children: <Widget>[
                  _HeaderCell('Date', align: TextAlign.left),
                  _HeaderCell('Désignation', align: TextAlign.left),
                  _HeaderCell('Rendu', align: TextAlign.center),
                  _HeaderCell('Reste', align: TextAlign.center),
                ],
              ),
              for (final DocumentLine line in withReturns)
                TableRow(
                  children: <Widget>[
                    _Cell(
                      child: Text(
                        AppDate.format(
                          line.returns
                              .map((LineReturn item) => item.date)
                              .reduce((DateTime a, DateTime b) =>
                                  a.isAfter(b) ? a : b),
                        ),
                        style: const TextStyle(fontSize: 8.2),
                      ),
                    ),
                    _Cell(child: Text(line.designation)),
                    _Cell(
                      child: Text(
                        '${line.returnedQuantity}',
                        textAlign: TextAlign.center,
                      ),
                    ),
                    _Cell(
                      child: Text(
                        '${line.remainingQuantity}',
                        textAlign: TextAlign.center,
                        style: TextStyle(
                          fontWeight: FontWeight.w800,
                          color: line.remainingQuantity > 0 ? _greenDeep : _ink,
                        ),
                      ),
                    ),
                  ],
                ),
            ],
          ),
        const SizedBox(height: 5),
        Row(
          children: <Widget>[
            Icon(
              document.allReturned
                  ? Icons.check_box_rounded
                  : Icons.check_box_outline_blank_rounded,
              size: 12,
              color: document.allReturned ? _green : _muted,
            ),
            const SizedBox(width: 4),
            Text(
              'Tout ce qui est loué est ramené',
              style: TextStyle(
                fontSize: 8.4,
                color: document.allReturned ? _greenDeep : _muted,
                fontWeight: FontWeight.w700,
              ),
            ),
          ],
        ),
      ],
    );
  }
}

class _OtherInfo extends StatelessWidget {
  const _OtherInfo({required this.text});

  final String text;

  @override
  Widget build(BuildContext context) {
    return Container(
      padding: const EdgeInsets.all(7),
      decoration: BoxDecoration(
        color: const Color(0xFFFBFBF8),
        border: Border.all(color: _lineSoft),
        borderRadius: BorderRadius.circular(3),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: <Widget>[
          const Text(
            'AUTRES INFORMATIONS',
            style: TextStyle(
              fontSize: 7.8,
              fontWeight: FontWeight.w800,
              letterSpacing: 0.6,
              color: _greenDeep,
            ),
          ),
          const SizedBox(height: 3),
          Text(text, style: const TextStyle(fontSize: 8.6)),
        ],
      ),
    );
  }
}

class _Signatures extends StatelessWidget {
  const _Signatures();

  @override
  Widget build(BuildContext context) {
    return Row(
      children: <Widget>[
        Expanded(child: _SignatureBox(label: 'Le locataire')),
        const SizedBox(width: 10),
        Expanded(child: _SignatureBox(label: 'Le propriétaire')),
      ],
    );
  }
}

class _SignatureBox extends StatelessWidget {
  const _SignatureBox({required this.label});

  final String label;

  @override
  Widget build(BuildContext context) {
    return Container(
      height: 56,
      padding: const EdgeInsets.all(5),
      decoration: BoxDecoration(border: Border.all(color: _line)),
      child: Align(
        alignment: Alignment.topLeft,
        child: Text(
          label,
          style: const TextStyle(fontSize: 8, color: _muted),
        ),
      ),
    );
  }
}

class _PaperFooter extends StatelessWidget {
  const _PaperFooter({required this.settings});

  final CompanySettings settings;

  @override
  Widget build(BuildContext context) {
    return Column(
      children: <Widget>[
        Container(height: 1, color: _lineSoft),
        const SizedBox(height: 5),
        Text(
          settings.footerText,
          textAlign: TextAlign.center,
          style: const TextStyle(
            fontSize: 8,
            fontStyle: FontStyle.italic,
            color: _muted,
          ),
        ),
      ],
    );
  }
}
