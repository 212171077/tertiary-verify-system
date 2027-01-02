import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tertiary_verify/pages/common.dart';
import 'package:tertiary_verify/pages/success_bottom_sheet.dart';
import 'package:tertiary_verify/service/session_provider.dart';
import 'package:tertiary_verify/validator/common_validator.dart';

import '../service/tertiary_verify_service.dart';
import 'failure_bottom_sheet.dart';

class ContactPage extends StatefulWidget {
  const ContactPage({super.key});

  @override
  _ContactPageState createState() => _ContactPageState();
}

class _ContactPageState extends State<ContactPage> {
  final _formKey = GlobalKey<FormState>();
  bool _validationStarted = false;
  bool _submitting = false;
  late String _name;
  late String _email;
  late String _phone;
  late String _message;

  @override
  Widget build(BuildContext context) {
    final sessionProvider = Provider.of<SessionProvider>(context);
    return Scaffold(
      appBar: Common.buildAppBar(context, navigationEnabled: !_submitting),
      body: SingleChildScrollView(
        child: Column(
          children: [
            Common.buildFormCardHeader(
              "Contact us",
              "Your questions, suggestions, and comments are important to us. We'd love to hear from you.",
              "assets/images/contact_us.png",
            ),
            Common.surface(
              child: Form(
                key: _formKey,
                autovalidateMode: _validationStarted
                    ? AutovalidateMode.onUserInteraction
                    : AutovalidateMode.disabled,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Send us a message', style: Common.heading),
                    const SizedBox(height: 6),
                    const Text(
                      'Complete your details below.',
                      style: Common.body,
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      decoration: Common.buildInputDecoration(
                        'Full Name',
                        'Enter full name',
                      ),
                      validator: CommonValidator.validateFullName,
                      onSaved: (value) {
                        _name = value!.trim();
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      decoration: Common.buildInputDecoration(
                        'Email',
                        'Enter email address',
                      ),
                      keyboardType: TextInputType.emailAddress,
                      validator: CommonValidator.validateEmail,
                      onSaved: (value) {
                        _email = value!;
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      decoration: Common.buildInputDecoration(
                        'Phone Number',
                        'Enter phone number',
                      ),
                      keyboardType: TextInputType.phone,
                      validator: CommonValidator.validateCellNumber,
                      onSaved: (value) {
                        _phone = value!.trim();
                      },
                    ),
                    const SizedBox(height: 14),
                    TextFormField(
                      decoration: Common.buildInputDecoration(
                        'Message',
                        'Enter message',
                      ),
                      maxLines: 3,
                      validator: CommonValidator.validateMessage,
                      onSaved: (value) {
                        _message = value!;
                      },
                    ),
                    const SizedBox(height: 14),
                    SizedBox(
                      width: double.infinity,
                      child: ElevatedButton(
                        style: Common.getButtonStyle(),
                        onPressed: _submitting
                            ? null
                            : () async {
                                // The same callback can be invoked twice before
                                // the disabled state is rebuilt on the next frame.
                                if (_submitting) return;
                                TertiaryVerifyService.saveStatistic(
                                  title: 'Contact us',
                                  description:
                                      'Contact us, Submit Button Clicked',
                                  sessionId: sessionProvider.sessionId,
                                );

                                setState(() => _validationStarted = true);
                                if (_formKey.currentState!.validate()) {
                                  FocusManager.instance.primaryFocus?.unfocus();
                                  setState(() => _submitting = true);
                                  _formKey.currentState!.save();

                                  bool isSent =
                                      await TertiaryVerifyService.sendContactUsMessage(
                                        name: _name,
                                        email: _email,
                                        phone: _phone,
                                        message: _message,
                                      );

                                  if (!mounted) return;
                                  if (isSent) {
                                    await showModalBottomSheet<void>(
                                      isScrollControlled: true,
                                      context: context,
                                      builder: (BuildContext context) {
                                        return const SuccessBottomSheet(
                                          title: "Message sent",
                                          message:
                                              "Thank you. Your message has been sent successfully.",
                                          navTo: "",
                                          eventTitle: 'Contact us',
                                          eventDesc:
                                              "Success Bottom Sheet, Close Button Clicked On Contact us page",
                                        );
                                      },
                                    );
                                    if (!mounted) return;
                                    // A completed message should never be
                                    // submitted again via a stale form route.
                                    setState(() {
                                      _validationStarted = false;
                                      _submitting = false;
                                    });
                                    _formKey.currentState?.reset();
                                    Common.goHome(context);
                                  } else {
                                    await showModalBottomSheet<void>(
                                      isScrollControlled: true,
                                      context: context,
                                      builder: (BuildContext context) {
                                        return const FailureBottomSheet(
                                          title: "Service unavailable",
                                          message:
                                              "We are unable to send messages at this time, please try again later.",
                                          navTo: "",
                                          eventTitle: 'Contact us',
                                          eventDesc:
                                              "Failure Bottom Sheet, Close Button Clicked On Contact us page",
                                        );
                                      },
                                    );
                                    if (!mounted) return;
                                    // Keep the entered values for retry.
                                    setState(() => _submitting = false);
                                  }
                                }
                              },
                        child: Text(
                          'SUBMIT',
                          style: Common.getButtonTextStyle(),
                        ),
                        // Set the overlay color of the button to red
                      ),
                    ),
                    const SizedBox(height: 14),
                  ],
                ),
              ),
            ),
          ],
        ),
      ),
    );
  }
}
