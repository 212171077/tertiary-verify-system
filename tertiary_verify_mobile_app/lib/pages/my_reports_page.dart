import 'package:flutter/material.dart';

import '../service/report_history.dart';
import 'check_status_page.dart';
import 'common.dart';

/// A local history of successful submissions; current statuses are fetched
/// by the existing online tracking screen and are never cached as current.
class MyReportsPage extends StatefulWidget {
  const MyReportsPage({super.key});

  @override
  State<MyReportsPage> createState() => _MyReportsPageState();
}

class _MyReportsPageState extends State<MyReportsPage> {
  List<ReportReference> _reports = [];
  bool _loading = true;
  bool _failed = false;
  bool _busy = false;

  @override
  void initState() {
    super.initState();
    _load();
  }

  Future<void> _load() async {
    if (!_loading) setState(() => _loading = true);
    try {
      final reports = await ReportHistory.load();
      if (!mounted) return;
      setState(() {
        _reports = reports;
        _failed = false;
        _loading = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _reports = [];
        _failed = true;
        _loading = false;
      });
    }
  }

  Future<void> _forget([ReportReference? item]) async {
    if (_busy) return;
    final all = item == null;
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          all ? 'Clear saved references?' : 'Remove saved reference?',
        ),
        content: const Text(
          'This only removes the reference from your device. Your submitted report is not deleted. You can still track it using the acknowledgement email.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('CANCEL'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: Text(all ? 'CLEAR' : 'REMOVE'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    setState(() => _busy = true);
    try {
      if (item == null) {
        await ReportHistory.clear();
      } else {
        await ReportHistory.remove(item.reference);
      }
      if (mounted) await _load();
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Unable to remove saved references. Please try again.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _track(ReportReference entry) async {
    await Navigator.push<void>(
      context,
      MaterialPageRoute(
        builder: (_) => CheckStatusPage(initialReference: entry.reference),
      ),
    );
    if (mounted) await _load();
  }

  Widget _reportCard(ReportReference entry) {
    final institution = entry.kind == ReportKind.institution;
    final date = MaterialLocalizations.of(
      context,
    ).formatMediumDate(entry.submittedAt.toLocal());
    return Common.surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              Common.iconBadge(
                institution
                    ? Icons.account_balance_outlined
                    : Icons.school_outlined,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      institution ? 'Institution report' : 'Course report',
                      style: const TextStyle(
                        fontSize: 16,
                        color: Common.ink,
                        fontWeight: FontWeight.w700,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text('Submitted $date', style: Common.label),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Remove saved report',
                onPressed: _busy ? null : () => _forget(entry),
                icon: const Icon(Icons.delete_outline),
              ),
            ],
          ),
          const SizedBox(height: 14),
          const Text('REFERENCE NUMBER', style: Common.label),
          const SizedBox(height: 6),
          DecoratedBox(
            decoration: BoxDecoration(
              color: Common.background,
              borderRadius: BorderRadius.circular(12),
            ),
            child: Padding(
              padding: const EdgeInsets.all(12),
              child: SelectableText(
                entry.reference,
                style: const TextStyle(
                  fontWeight: FontWeight.w600,
                  fontSize: 14,
                  color: Common.ink,
                ),
              ),
            ),
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _busy ? null : () => _track(entry),
            icon: const Icon(Icons.fact_check_outlined),
            label: const Text('TRACK REPORT'),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: Common.buildAppBar(context, navigationEnabled: !_busy),
    body: SafeArea(
      child: _loading
          ? Center(child: Common.buildProgressBar())
          : ListView(
              padding: const EdgeInsets.only(bottom: 16),
              children: [
                Common.buildFormCardHeader(
                  'My reports',
                  'Your submitted references, saved privately on this device.',
                  'assets/images/check_status.png',
                ),
                if (_failed)
                  Common.surface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const Text(
                          'Saved reports unavailable',
                          style: Common.heading,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Unable to open device storage. You can still track a report using its reference number.',
                          style: Common.body,
                        ),
                        const SizedBox(height: 16),
                        OutlinedButton.icon(
                          onPressed: _busy ? null : _load,
                          icon: const Icon(Icons.refresh),
                          label: const Text('RETRY'),
                        ),
                        TextButton(
                          onPressed: _busy ? null : () => _forget(),
                          child: const Text('CLEAR SAVED REFERENCES'),
                        ),
                      ],
                    ),
                  )
                else if (_reports.isEmpty)
                  Common.surface(
                    child: Column(
                      children: [
                        Common.iconBadge(Icons.receipt_long_outlined, size: 54),
                        const SizedBox(height: 12),
                        const Text(
                          'No saved reports yet',
                          textAlign: TextAlign.center,
                          style: Common.heading,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'When you submit an institution or course report, its reference will appear here.',
                          textAlign: TextAlign.center,
                          style: Common.body,
                        ),
                      ],
                    ),
                  )
                else ...[
                  Padding(
                    padding: const EdgeInsets.symmetric(
                      horizontal: 20,
                      vertical: 8,
                    ),
                    child: Wrap(
                      alignment: WrapAlignment.spaceBetween,
                      crossAxisAlignment: WrapCrossAlignment.center,
                      children: [
                        Text(
                          '${_reports.length} saved report${_reports.length == 1 ? '' : 's'}',
                          style: Common.heading,
                        ),
                        TextButton(
                          onPressed: _busy ? null : () => _forget(),
                          child: const Text('CLEAR ALL'),
                        ),
                      ],
                    ),
                  ),
                  ..._reports.map(_reportCard),
                ],
                Common.surface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Have another reference number?',
                        style: Common.heading,
                      ),
                      const SizedBox(height: 6),
                      const Text(
                        'Check the live status of any report using its acknowledgement reference.',
                        style: Common.body,
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton(
                        onPressed: _busy
                            ? null
                            : () => Navigator.push<void>(
                                context,
                                MaterialPageRoute(
                                  builder: (_) => const CheckStatusPage(),
                                ),
                              ),
                        child: const Text('CHECK STATUS'),
                      ),
                    ],
                  ),
                ),
              ],
            ),
    ),
  );
}
