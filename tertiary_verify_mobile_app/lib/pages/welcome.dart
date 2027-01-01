import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tertiary_verify/model/welcome_data.dart';
import 'package:tertiary_verify/service/session_provider.dart';
import 'package:tertiary_verify/service/tertiary_verify_service.dart';
import 'package:url_launcher/url_launcher_string.dart';

import 'common.dart';

class Welcome extends StatefulWidget {
  const Welcome({super.key});

  @override
  State<Welcome> createState() => _WelcomeState();
}

class _WelcomeState extends State<Welcome> {
  late Future<WelcomeData> _welcomeData;

  @override
  void initState() {
    super.initState();
    _welcomeData = TertiaryVerifyService.getWelcomeData();
  }

  Widget _feature(IconData icon, String title, String description) => Row(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Common.iconBadge(icon, size: 40),
      const SizedBox(width: 12),
      Expanded(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text(
              title,
              style: const TextStyle(
                fontSize: 14,
                fontWeight: FontWeight.w700,
                color: Common.ink,
              ),
            ),
            const SizedBox(height: 2),
            Text(
              description,
              style: const TextStyle(
                fontSize: 12,
                height: 1.35,
                color: Common.grey,
              ),
            ),
          ],
        ),
      ),
    ],
  );

  Widget _privacy(BuildContext context, SessionProvider sessionProvider) =>
      FutureBuilder<WelcomeData>(
        future: _welcomeData,
        builder: (context, snapshot) {
          if (snapshot.connectionState == ConnectionState.waiting) {
            return const Text('LOADING...', style: Common.label);
          }
          if (snapshot.hasError ||
              snapshot.data == null ||
              snapshot.data!.dataPrivacyUrl.isEmpty) {
            return TextButton.icon(
              onPressed: () {
                final retry = TertiaryVerifyService.getWelcomeData();
                setState(() {
                  _welcomeData = retry;
                });
              },
              icon: const Icon(Icons.refresh_rounded),
              label: const Text('Retry loading privacy information'),
            );
          }
          return TextButton.icon(
            icon: const Icon(Icons.privacy_tip_outlined, size: 18),
            label: const Text('DATA PRIVACY'),
            onPressed: () async {
              TertiaryVerifyService.saveStatistic(
                title: 'Data privacy',
                description: 'Data privacy link opened',
                sessionId: sessionProvider.sessionId,
              );
              try {
                final url = Uri.tryParse(snapshot.data!.dataPrivacyUrl.trim());
                if (url != null &&
                    (url.scheme == 'https' || url.scheme == 'http') &&
                    url.host.isNotEmpty &&
                    await launchUrlString(
                      url.toString(),
                      mode: LaunchMode.externalApplication,
                    )) {
                  return;
                }
              } catch (_) {
                // An unavailable external browser must not crash the app.
              }
              if (context.mounted) {
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text('Unable to open privacy information.'),
                  ),
                );
              }
            },
          );
        },
      );

  @override
  Widget build(BuildContext context) {
    final sessionProvider = Provider.of<SessionProvider>(context);

    return Scaffold(
      appBar: Common.buildHomeAppBar(context),
      bottomNavigationBar: Common.buildFooter,
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            final minHeight = (constraints.maxHeight - 34).clamp(
              0.0,
              double.infinity,
            );
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 22, 20, 12),
              child: Align(
                alignment: Alignment.topCenter,
                child: ConstrainedBox(
                  constraints: BoxConstraints(
                    maxWidth: 480,
                    minHeight: minHeight,
                  ),
                  child: IntrinsicHeight(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        const SizedBox(height: 26),
                        Center(
                          child: Container(
                            width: 136,
                            height: 136,
                            decoration: BoxDecoration(
                              color: Common.paleGreen,
                              shape: BoxShape.circle,
                              border: Border.all(
                                color: const Color(0xFFD2E6DA),
                                width: 2,
                              ),
                            ),
                            alignment: Alignment.center,
                            child: ClipOval(
                              child: SizedBox.square(
                                dimension: 128,
                                child: Image.asset(
                                  'assets/images/welcome.png',
                                  fit: BoxFit.cover,
                                  semanticLabel: 'Graduates celebrating',
                                ),
                              ),
                            ),
                          ),
                        ),
                        const SizedBox(height: 24),
                        const Text(
                          'Welcome!',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            color: Common.ink,
                            fontSize: 32,
                            height: 1.15,
                            fontWeight: FontWeight.w800,
                            letterSpacing: -.9,
                          ),
                        ),
                        const SizedBox(height: 10),
                        const Text(
                          'Make informed education choices.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 17,
                            fontWeight: FontWeight.w600,
                            color: Common.primaryColor,
                            height: 1.35,
                          ),
                        ),
                        const SizedBox(height: 9),
                        const Text(
                          'Verify higher education institutions, report concerns and track submissions in one place.',
                          textAlign: TextAlign.center,
                          style: TextStyle(
                            fontSize: 14,
                            height: 1.5,
                            color: Common.grey,
                          ),
                        ),
                        const SizedBox(height: 30),
                        Container(
                          padding: const EdgeInsets.all(16),
                          decoration: BoxDecoration(
                            color: Colors.white,
                            border: Border.all(color: Common.dividerGreyColor),
                            borderRadius: BorderRadius.circular(18),
                          ),
                          child: Column(
                            children: [
                              _feature(
                                Icons.account_balance_outlined,
                                'Institutions',
                                'Check accreditation.',
                              ),
                              const Divider(height: 22),
                              _feature(
                                Icons.school_outlined,
                                'Courses',
                                'Explore accredited qualifications.',
                              ),
                              const Divider(height: 22),
                              _feature(
                                Icons.fact_check_outlined,
                                'Reports',
                                'Report concerns and check progress.',
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        const Spacer(),
                        FilledButton(
                          style: FilledButton.styleFrom(
                            backgroundColor: Common.primaryColor,
                            foregroundColor: Colors.white,
                            minimumSize: const Size.fromHeight(54),
                            shape: RoundedRectangleBorder(
                              borderRadius: BorderRadius.circular(14),
                            ),
                          ),
                          onPressed: () {
                            TertiaryVerifyService.saveStatistic(
                              title: 'Welcome',
                              description: 'Get started button Clicked',
                              sessionId: sessionProvider.sessionId,
                            );
                            Navigator.pushNamed(context, 'home');
                          },
                          child: const Row(
                            children: [
                              Spacer(),
                              Text(
                                'GET STARTED',
                                style: TextStyle(fontWeight: FontWeight.w700),
                              ),
                              Spacer(),
                              Icon(Icons.arrow_forward_rounded, size: 20),
                            ],
                          ),
                        ),
                        const SizedBox(height: 8),
                        Center(child: _privacy(context, sessionProvider)),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
  }
}
