import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tertiary_verify/model/reported_institution.dart';
import 'package:tertiary_verify/pages/common.dart';
import 'package:tertiary_verify/service/session_provider.dart';
import 'package:tertiary_verify/service/tertiary_verify_service.dart';

class CheckStatusBottomSheet extends StatelessWidget {
  final ReportedInstitution reportedInstitution;
  const CheckStatusBottomSheet({super.key, required this.reportedInstitution});

  @override
  Widget build(BuildContext context) {
    final session = Provider.of<SessionProvider>(context);
    return SafeArea(
      top: false,
      child: SingleChildScrollView(
        padding: const EdgeInsets.fromLTRB(22, 12, 22, 22),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          mainAxisSize: MainAxisSize.min,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Common.dividerGreyColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            Row(
              children: [
                Common.iconBadge(Icons.fact_check_outlined),
                const SizedBox(width: 10),
                const Expanded(
                  child: Text('Status details', style: Common.heading),
                ),
                IconButton(
                  tooltip: 'Close',
                  icon: const Icon(Icons.close),
                  onPressed: () {
                    TertiaryVerifyService.saveStatistic(
                      title: 'Check status',
                      description:
                          'Check status bottom sheet, Close Icon Clicked',
                      sessionId: session.sessionId,
                    );
                    Navigator.pop(context);
                  },
                ),
              ],
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(16),
              decoration: BoxDecoration(
                color: Common.background,
                borderRadius: BorderRadius.circular(14),
                border: Border.all(color: Common.dividerGreyColor),
              ),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  const Text('Status', style: Common.label),
                  const SizedBox(height: 6),
                  Common.chip(
                    reportedInstitution.status,
                    icon: Icons.fact_check_outlined,
                  ),
                  const Divider(height: 18),
                  Common.dataItem(
                    'Institution name',
                    reportedInstitution.institutionName,
                    icon: Icons.account_balance_outlined,
                  ),
                  Common.dataItem(
                    'Report type',
                    reportedInstitution.reportType,
                    icon: Icons.flag_outlined,
                  ),
                  Common.dataItem(
                    'Reference number',
                    reportedInstitution.refNumber,
                    icon: Icons.tag,
                  ),
                ],
              ),
            ),
            const SizedBox(height: 12),
            Container(
              padding: const EdgeInsets.all(12),
              decoration: BoxDecoration(
                color: Common.paleGreen,
                borderRadius: BorderRadius.circular(12),
              ),
              child: const Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Icon(Icons.mail_outline_rounded, color: Common.primaryColor),
                  SizedBox(width: 10),
                  Expanded(
                    child: Text(
                      'Check your email for more information about the status of your report.',
                      style: TextStyle(
                        color: Common.primaryColor,
                        fontSize: 13,
                        height: 1.45,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 18),
            Common.buildCloseOutlinedButton(
              context,
              'home',
              'Check Status Bottom Sheet',
              'Check Status Bottom Sheet, Close Button Clicked',
            ),
          ],
        ),
      ),
    );
  }
}
