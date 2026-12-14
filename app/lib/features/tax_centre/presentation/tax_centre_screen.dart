import 'package:flutter/material.dart' hide Text;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:hisaab/app/di/analytics_providers.dart';
import 'package:hisaab/app/di/backup_providers.dart';
import 'package:hisaab/app/di/share_providers.dart';
import 'package:hisaab/features/localization/domain/language.dart';
import 'package:hisaab/features/tax_centre/domain/tax_calculator.dart';
import 'package:hisaab/features/tax_centre/domain/tax_plan.dart';
import 'package:hisaab/features/tax_centre/domain/tax_report_builder.dart';
import 'package:hisaab/features/tax_centre/domain/tax_rules.dart';
import 'package:hisaab/features/tax_centre/presentation/tax_what_if_sheet.dart';
import 'package:hisaab/shared/providers/amount_masking.dart';
import 'package:hisaab/shared/report/pdf_report_renderer.dart';
import 'package:hisaab/shared/ui/capture_png.dart';
import 'package:hisaab/shared/widgets/app_card.dart';
import 'package:hisaab/shared/widgets/tr_text.dart';

final GlobalKey _shotKey = GlobalKey(debugLabel: 'tax-share-shot');

/// Tax Centre: old vs new regime estimate (F-19, FR-19-01).
class TaxCentreScreen extends ConsumerWidget {
  /// Creates the screen.
  const TaxCentreScreen({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final period = ref.watch(taxPeriodChoiceProvider);
    final base = ref.watch(taxBaselineProvider).value;
    final whatIf = ref.watch(taxWhatIfStateProvider);
    final masked = ref.watch(hideAmountsProvider).value ?? true;
    String money(int m) => formatAmount(m, masked: masked, paise: false);
    final plan = base?.plan(whatIf);
    return Scaffold(
      appBar: AppBar(
        title: Text(t('Tax Centre')),
        actions: [
          PopupMenuButton<String>(
            key: const Key('tax-share'),
            tooltip: t('Share'),
            icon: const Icon(Icons.share_outlined),
            enabled: plan != null && plan.hasIncome,
            onSelected: (v) => _share(context, ref, plan!, v, masked: masked),
            itemBuilder: (_) => [
              PopupMenuItem(value: 'image', child: Text(t('Share as image'))),
              PopupMenuItem(value: 'pdf', child: Text(t('Share as PDF'))),
            ],
          ),
          IconButton(
            key: const Key('tax-export'),
            tooltip: t('Export PDF'),
            icon: const Icon(Icons.picture_as_pdf_outlined),
            onPressed: plan == null || !plan.hasIncome
                ? null
                : () => _export(context, ref, plan, masked: masked),
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.all(16),
        children: [
          SegmentedButton<TaxPeriod>(
            key: const Key('tax-period'),
            showSelectedIcon: false,
            segments: [
              ButtonSegment(value: TaxPeriod.thisFy, label: Text(t('This FY'))),
              ButtonSegment(value: TaxPeriod.lastFy, label: Text(t('Last FY'))),
              ButtonSegment(
                value: TaxPeriod.last12,
                label: Text(t('12 months')),
              ),
            ],
            selected: {period},
            onSelectionChanged: (s) =>
                ref.read(taxPeriodChoiceProvider.notifier).select(s.first),
          ),
          const SizedBox(height: 12),
          if (plan == null)
            const Center(child: CircularProgressIndicator())
          else
            RepaintBoundary(
              key: _shotKey,
              child: ColoredBox(
                color: Theme.of(context).scaffoldBackgroundColor,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: _body(context, ref, plan, money),
                ),
              ),
            ),
        ],
      ),
    );
  }

  Future<bool> _confirmAmounts(
    BuildContext context, {
    String verb = 'Export',
  }) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (c) => AlertDialog(
        title: Text('$verb with amounts?'),
        content: Text(t('The file shows real figures.')),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(c, false),
            child: Text(t('Cancel')),
          ),
          TextButton(
            key: const Key('tax-export-confirm'),
            onPressed: () => Navigator.pop(c, true),
            child: Text(verb),
          ),
        ],
      ),
    );
    return ok ?? false;
  }

  // FR-19-10: HD image (scale 3) or PDF through the system share sheet.
  Future<void> _share(
    BuildContext context,
    WidgetRef ref,
    TaxPlan plan,
    String kind, {
    required bool masked,
  }) async {
    if (masked && !await _confirmAmounts(context, verb: 'Share')) return;
    final stem = FinancialYear.fileStem(plan.fyStartYear);
    final gateway = ref.read(shareGatewayProvider);
    final bool ok;
    if (kind == 'pdf') {
      final bytes = await renderReportPdf(TaxReportBuilder.build(plan));
      ok = await gateway.shareFile(
        bytes: bytes,
        fileName: '$stem.pdf',
        mimeType: 'application/pdf',
      );
    } else {
      final png = await captureBoundaryPng(_shotKey);
      ok = png != null &&
          await gateway.shareFile(
            bytes: png,
            fileName: '$stem.png',
            mimeType: 'image/png',
          );
    }
    if (!ok && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text(t('Could not share'))));
    }
  }

  // FR-19-09..11: needs income; asks first while amounts are hidden.
  Future<void> _export(
    BuildContext context,
    WidgetRef ref,
    TaxPlan plan, {
    required bool masked,
  }) async {
    if (masked && !await _confirmAmounts(context)) return;
    final saved = await ref.read(reportServiceProvider).save(
          ref.read(blobGatewayProvider),
          TaxReportBuilder.build(plan),
        );
    if (saved != null && context.mounted) {
      ScaffoldMessenger.of(context)
          .showSnackBar(SnackBar(content: Text('Saved $saved')));
    }
  }

  List<Widget> _body(
    BuildContext context,
    WidgetRef ref,
    TaxPlan plan,
    String Function(int) money,
  ) {
    final tt = Theme.of(context).textTheme;
    final scheme = Theme.of(context).colorScheme;
    Widget row(String l, String v, {TextStyle? style}) => Padding(
          padding: const EdgeInsets.symmetric(vertical: 3),
          child: Row(
            children: [
              Expanded(child: Text(l, style: style ?? tt.bodyMedium)),
              Text(v, style: style ?? tt.bodyMedium),
            ],
          ),
        );
    Widget card(String title, List<Widget> kids, {Key? key}) => Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: AppCard(
            key: key,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: tt.titleSmall),
                const SizedBox(height: 8),
                ...kids,
              ],
            ),
          ),
        );
    final newRegime = plan.newIsBetter;
    final best = newRegime ? plan.newRegime : plan.oldRegime;
    final slabs = (newRegime ? plan.rules.newRegime : plan.rules.oldRegime)
            .slabs[AgeBand.below60] ??
        const <TaxSlab>[];
    return [
      Text(
        t(
          '{fyLabel} estimate. FY 2026-27 rules unconfirmed.',
          args: {'fyLabel': plan.fyLabel},
        ),
        key: const Key('tax-note'),
        style: tt.bodySmall?.copyWith(color: scheme.onSurfaceVariant),
      ),
      const SizedBox(height: 12),
      card('Income', [
        row('Salary', money(plan.salaryUsed)),
        row('Interest', money(plan.interestUsed)),
        row('Dividends', money(plan.dividendsUsed)),
        row('Rent', money(plan.rentUsed)),
        row('Other', money(plan.otherUsed)),
        const Divider(),
        row('Total', money(plan.income), style: tt.titleSmall),
        if (plan.est.estimated)
          Text(
            t(
              'Estimated from {monthsOfData} months of data',
              args: {'monthsOfData': plan.est.monthsOfData},
            ),
            style: tt.bodySmall,
          ),
      ]),
      if (!plan.hasIncome)
        Padding(
          padding: const EdgeInsets.only(bottom: 12),
          child: Text(
            t('No income found. Use What if to enter figures.'),
            key: const Key('tax-no-income'),
          ),
        )
      else
        card(
          plan.newIsBetter
              ? 'New regime saves ${money(plan.saving)}'
              : 'Old regime saves ${money(plan.saving)}',
          [
            Row(
              key: const Key('tax-compare'),
              children: [
                Expanded(child: _regime(context, 'New', plan.newRegime, money)),
                const SizedBox(width: 12),
                Expanded(child: _regime(context, 'Old', plan.oldRegime, money)),
              ],
            ),
          ],
        ),
      if (plan.hasIncome)
        card('Slabs (${newRegime ? 'new' : 'old'} regime)', [
          for (final l in TaxCalculator.slabLines(best.taxable, slabs))
            row(
              l.to == null
                  ? 'Above ${money(l.from)} at ${l.rate}%'
                  : '${money(l.from)} to ${money(l.to!)} at ${l.rate}%',
              money(l.tax),
            ),
        ]),
      card('Detected deductions', [
        row('80C', '${money(plan.c80)} of ${money(plan.rules.limit80C)}'),
        for (final i in plan.deductions.items80C)
          row(i.label, money(i.amountMinor)),
        row('80D', money(plan.d80)),
        for (final i in plan.deductions.items80D)
          row(i.label, money(i.amountMinor)),
        row('NPS', money(plan.nps)),
        if (plan.left80C > 0) Text('${money(plan.left80C)} of 80C left'),
      ]),
      Row(
        children: [
          Expanded(
            child: FilledButton.tonal(
              key: const Key('tax-whatif'),
              onPressed: () => showTaxWhatIfSheet(context, ref, plan),
              child: Text(t('What if')),
            ),
          ),
          if (plan.whatIf.any) ...[
            const SizedBox(width: 8),
            TextButton(
              key: const Key('tax-whatif-reset'),
              onPressed: () => ref
                  .read(taxWhatIfStateProvider.notifier)
                  .set(const TaxWhatIf()),
              child: Text(t('Reset')),
            ),
          ],
        ],
      ),
    ];
  }

  Widget _regime(
    BuildContext context,
    String name,
    RegimeTax r,
    String Function(int) money,
  ) {
    final tt = Theme.of(context).textTheme;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Text(name, style: tt.labelLarge),
        Text(money(r.total), key: Key('tax-total-$name'), style: tt.titleLarge),
        Text('Taxable ${money(r.taxable)}', style: tt.bodySmall),
        Text('Deductions ${money(r.deductions)}', style: tt.bodySmall),
        Text('Cess ${money(r.cess)}', style: tt.bodySmall),
      ],
    );
  }
}
