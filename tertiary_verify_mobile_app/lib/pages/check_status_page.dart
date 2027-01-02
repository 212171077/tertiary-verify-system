import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tertiary_verify/pages/check_status_bottom_sheet.dart';
import 'package:tertiary_verify/pages/common.dart';
import 'package:tertiary_verify/service/session_provider.dart';

import '../service/tertiary_verify_service.dart';
import 'failure_bottom_sheet.dart';

class CheckStatusPage extends StatefulWidget {
  final String? initialReference;

  const CheckStatusPage({super.key, this.initialReference});

  @override
  State<CheckStatusPage> createState() => _CheckStatusPageState();
}

class _CheckStatusPageState extends State<CheckStatusPage> {
  final _formKey = GlobalKey<FormState>();
  late String _refNumber;
  bool _validationStarted = false;
  bool _loading = false;
  bool _showingResult = false;

  bool get _busy => _loading || _showingResult;

  @override
  Widget build(BuildContext context) {
    final session = Provider.of<SessionProvider>(context);
    void track(String description) => TertiaryVerifyService.saveStatistic(
      title: 'Check status',
      description: description,
      sessionId: session.sessionId,
    );

    return Scaffold(
      appBar: Common.buildAppBar(context, navigationEnabled: !_busy),
      body: SafeArea(
        child: SingleChildScrollView(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Common.buildFormCardHeader(
                'Check status',
                'Use your reference number to view the progress of your reported institution or course.',
                'assets/images/check_status.png',
              ),
              Common.surface(
                child: Form(
                  key: _formKey,
                  autovalidateMode: _validationStarted
                      ? AutovalidateMode.onUserInteraction
                      : AutovalidateMode.disabled,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text('Find your report', style: Common.heading),
                      const SizedBox(height: 8),
                      const Text(
                        'Enter the reference number from your acknowledgement email.',
                        style: Common.body,
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        initialValue: widget.initialReference,
                        decoration:
                            Common.buildInputDecoration(
                              'Reference Number',
                              'Enter reference number',
                            ).copyWith(
                              suffixIcon: IconButton(
                                icon: const Icon(Icons.info_outline),
                                tooltip: 'Reference number help',
                                onPressed: () {
                                  track(
                                    'Reference number dialog, Info Button Clicked',
                                  );
                                  Common.infoDialog(
                                    context,
                                    title: 'Reference number',
                                    message:
                                        'Your reference number is in the acknowledgement email you received after reporting an institution or course. Enter it here to track the progress of your report.',
                                    onClose: () => track(
                                      'Reference number dialog, Ok Button Clicked',
                                    ),
                                  );
                                },
                              ),
                            ),
                        validator: (value) =>
                            value == null || value.trim().isEmpty
                            ? 'Please enter your reference number'
                            : null,
                        onSaved: (value) => _refNumber = value!.trim(),
                      ),
                      const SizedBox(height: 16),
                      ElevatedButton.icon(
                        icon: _loading
                            ? const SizedBox(
                                width: 18,
                                height: 18,
                                child: CircularProgressIndicator(
                                  color: Colors.white,
                                  strokeWidth: 2,
                                ),
                              )
                            : const Icon(Icons.search_rounded),
                        label: Text(_loading ? 'CHECKING...' : 'CHECK STATUS'),
                        onPressed: _busy
                            ? null
                            : () async {
                                if (_busy) return;
                                track('Check status');
                                setState(() => _validationStarted = true);
                                if (!_formKey.currentState!.validate()) return;
                                _formKey.currentState!.save();
                                FocusManager.instance.primaryFocus?.unfocus();
                                setState(() => _loading = true);
                                final report =
                                    await TertiaryVerifyService.findReportedInstitution(
                                      _refNumber,
                                    );
                                if (!mounted) return;
                                // The progress spinner must stop when the
                                // response arrives, even while the sheet is open.
                                setState(() {
                                  _loading = false;
                                  _showingResult = true;
                                });
                                await showModalBottomSheet<void>(
                                  isScrollControlled: true,
                                  context: context,
                                  builder: (context) => report.success
                                      ? CheckStatusBottomSheet(
                                          reportedInstitution: report,
                                        )
                                      : FailureBottomSheet(
                                          title: 'Error',
                                          message: report.errorMessage,
                                          navTo: '',
                                          eventTitle: 'Check Status',
                                          eventDesc:
                                              'Failure Bottom Sheet, Close Button Clicked On Check Status page',
                                        ),
                                );
                                if (!mounted) return;
                                setState(() => _showingResult = false);
                              },
                      ),
                    ],
                  ),
                ),
              ),
              Common.surface(
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Common.iconBadge(Icons.mark_email_read_outlined),
                    const SizedBox(width: 12),
                    const Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            'Keep your reference safe',
                            style: TextStyle(
                              color: Common.ink,
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
                            ),
                          ),
                          SizedBox(height: 4),
                          Text(
                            'We send progress information to the email address provided with your report.',
                            style: Common.body,
                          ),
                        ],
                      ),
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
