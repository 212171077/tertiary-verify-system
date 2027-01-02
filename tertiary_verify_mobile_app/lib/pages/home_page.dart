import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tertiary_verify/pages/common.dart';
import 'package:tertiary_verify/service/session_provider.dart';
import 'package:tertiary_verify/service/tertiary_verify_service.dart';

import '../model/home_option.dart';

class HomePage extends StatelessWidget {
  const HomePage({super.key});

  @override
  Widget build(BuildContext context) {
    final sessionProvider = Provider.of<SessionProvider>(context);
    final homeOptions = [
      HomeOption(
        'Search Institution',
        Icons.account_balance_outlined,
        'search_institution',
      ),
      HomeOption('Search Course', Icons.school_outlined, 'search_course'),
      HomeOption(
        'Report Institution',
        Icons.report_gmailerrorred_outlined,
        'report_institution',
      ),
      HomeOption('Report Course', Icons.flag_outlined, 'report_course'),
      HomeOption('Contact us', Icons.mail_outline_rounded, 'contact_us'),
      HomeOption('Check Status', Icons.fact_check_outlined, 'check_status'),
      HomeOption('Saved items', Icons.bookmarks_outlined, 'saved_items'),
      HomeOption('My reports', Icons.receipt_long_outlined, 'my_reports'),
    ];
    const descriptions = [
      'Check institution accreditation',
      'Find accredited courses',
      'Flag a suspicious institution',
      'Flag a suspicious course',
      'Get help or share feedback',
      'Track a submitted report',
      'Revisit your shortlist',
      'View your submitted references',
    ];

    return Scaffold(
      appBar: Common.buildHomeAppBar(context),
      body: SafeArea(
        child: Column(
          children: [
            Common.buildHomeCard(
              'How can we help?',
              'Choose a service to get started.',
              'assets/images/how_can_we_help.png',
            ),
            const Padding(
              padding: EdgeInsets.fromLTRB(18, 12, 18, 8),
              child: Align(
                alignment: Alignment.centerLeft,
                child: Text('Services', style: Common.heading),
              ),
            ),
            Expanded(
              child: LayoutBuilder(
                builder: (context, constraints) {
                  final columns = constraints.maxWidth >= 680
                      ? 3
                      : constraints.maxWidth < 315
                      ? 1
                      : 2;
                  return GridView.builder(
                    padding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
                    gridDelegate: SliverGridDelegateWithFixedCrossAxisCount(
                      crossAxisCount: columns,
                      crossAxisSpacing: 10,
                      mainAxisSpacing: 10,
                      mainAxisExtent: MediaQuery.textScalerOf(
                        context,
                      ).scale(146),
                    ),
                    itemCount: homeOptions.length,
                    itemBuilder: (context, index) {
                      final option = homeOptions[index];
                      return Card(
                        margin: EdgeInsets.zero,
                        clipBehavior: Clip.antiAlias,
                        child: InkWell(
                          onTap: () {
                            TertiaryVerifyService.saveStatistic(
                              title: option.title,
                              description: '${option.title} Clicked',
                              sessionId: sessionProvider.sessionId,
                            );
                            Navigator.pushNamed(context, option.route);
                          },
                          child: Padding(
                            padding: const EdgeInsets.all(12),
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                Row(
                                  children: [
                                    Common.iconBadge(option.icon, size: 40),
                                    const Spacer(),
                                    const Icon(
                                      Icons.chevron_right_rounded,
                                      size: 20,
                                      color: Common.grey,
                                    ),
                                  ],
                                ),
                                const SizedBox(height: 9),
                                Text(
                                  option.title,
                                  style: const TextStyle(
                                    fontSize: 14,
                                    height: 1.25,
                                    color: Common.ink,
                                    fontWeight: FontWeight.w700,
                                  ),
                                ),
                                const SizedBox(height: 4),
                                Expanded(
                                  child: Text(
                                    descriptions[index],
                                    style: const TextStyle(
                                      color: Common.grey,
                                      fontSize: 12,
                                      height: 1.3,
                                    ),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ),
                      );
                    },
                  );
                },
              ),
            ),
          ],
        ),
      ),
      bottomNavigationBar: Common.buildFooter,
    );
  }
}
