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

  @override
  Widget build(BuildContext context) {
    final sessionProvider = Provider.of<SessionProvider>(context);

    return Scaffold(
      appBar: Common.buildHomeAppBar(context),
      body: SafeArea(
        child: LayoutBuilder(
          builder: (context, constraints) {
            return SingleChildScrollView(
              padding: const EdgeInsets.fromLTRB(20, 20, 20, 18),
              child: ConstrainedBox(
                constraints: BoxConstraints(
                  minHeight: (constraints.maxHeight - 38).clamp(
                    0,
                    double.infinity,
                  ),
                ),
                child: Center(
                  child: ConstrainedBox(
                    constraints: const BoxConstraints(maxWidth: 480),
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Container(
                          padding: const EdgeInsets.fromLTRB(20, 20, 20, 26),
                          decoration: BoxDecoration(
                            color: Common.paleGreen,
                            borderRadius: BorderRadius.circular(24),
                          ),
                          child: Column(
                            children: [
                              Common.chip(
                                'Your education verification portal',
                                icon: Icons.verified_user_outlined,
                              ),
                              const SizedBox(height: 16),
                              ClipOval(
                                child: SizedBox.square(
                                  dimension: 156,
                                  child: Image.asset(
                                    'assets/images/welcome.png',
                                    fit: BoxFit.cover,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 16),
                              const Text(
                                'Welcome!',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  color: Common.ink,
                                  fontSize: 32,
                                  fontWeight: FontWeight.w700,
                                  letterSpacing: -.7,
                                ),
                              ),
                              const SizedBox(height: 9),
                              const Text(
                                'Make informed education choices.',
                                textAlign: TextAlign.center,
                                style: TextStyle(
                                  fontSize: 16,
                                  fontWeight: FontWeight.w600,
                                  color: Common.primaryColor,
                                ),
                              ),
                              const SizedBox(height: 8),
                              const Text(
                                'Verify higher learning institutions and courses, report concerns and track your submissions.',
                                textAlign: TextAlign.center,
                                style: Common.body,
                              ),
                            ],
                          ),
                        ),
                        const SizedBox(height: 22),
                        ElevatedButton.icon(
                          style: Common.getButtonStyle(),
                          icon: const Icon(Icons.arrow_forward_rounded),
                          label: const Text(
                            'GET STARTED',
                            style: TextStyle(
                              fontSize: 14,
                              fontWeight: FontWeight.w700,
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
                        ),
                        const SizedBox(height: 10),
                        FutureBuilder<WelcomeData>(
                          future: _welcomeData,
                          builder: (context, snapshot) {
                            if (snapshot.connectionState ==
                                ConnectionState.waiting) {
                              return const Center(
                                child: Text('LOADING...', style: Common.label),
                              );
                            }
                            if (snapshot.hasError ||
                                snapshot.data == null ||
                                snapshot.data!.dataPrivacyUrl.isEmpty) {
                              return Center(
                                child: TextButton.icon(
                                  onPressed: () => setState(
                                    () => _welcomeData =
                                        TertiaryVerifyService.getWelcomeData(),
                                  ),
                                  icon: const Icon(Icons.refresh_rounded),
                                  label: const Text(
                                    'Retry loading privacy information',
                                  ),
                                ),
                              );
                            }
                            return Center(
                              child: TextButton.icon(
                                icon: const Icon(
                                  Icons.privacy_tip_outlined,
                                  size: 18,
                                ),
                                label: const Text('DATA PRIVACY'),
                                onPressed: () async {
                                  TertiaryVerifyService.saveStatistic(
                                    title: 'Data privacy',
                                    description: 'Data privacy link opened',
                                    sessionId: sessionProvider.sessionId,
                                  );
                                  final url = snapshot.data!.dataPrivacyUrl;
                                  if (await canLaunchUrlString(url)) {
                                    await launchUrlString(url);
                                  } else if (context.mounted) {
                                    ScaffoldMessenger.of(context).showSnackBar(
                                      const SnackBar(
                                        content: Text(
                                          'Unable to open privacy information.',
                                        ),
                                      ),
                                    );
                                  }
                                },
                              ),
                            );
                          },
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
      bottomNavigationBar: Common.buildFooter,
    );
  }
}
