import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tertiary_verify/pages/success_bottom_sheet.dart';
import 'package:tertiary_verify/service/session_provider.dart';

import '../service/tertiary_verify_service.dart';
import '../service/report_history.dart';
import '../service/report_submission_service.dart';
import '../validator/common_validator.dart';
import 'common.dart';
import 'failure_bottom_sheet.dart';

class ReportInstitutionPage extends StatefulWidget {
  const ReportInstitutionPage({super.key});

  @override
  _ReportInstitutionPageState createState() => _ReportInstitutionPageState();
}

class _ReportInstitutionPageState extends State<ReportInstitutionPage> {
  final _formKey = GlobalKey<FormState>();
  bool _validationStarted = false;
  bool _submitting = false;
  late TextEditingController _nameController;
  late TextEditingController _surnameController;
  late TextEditingController _emailController;
  late TextEditingController _cellController;

  late TextEditingController _institutionController;
  late TextEditingController _knownAsController;
  late TextEditingController _additionalInfo;
  late TextEditingController _address1Controller;
  late TextEditingController _address2Controller;
  late TextEditingController _address3Controller;
  late TextEditingController _suburbController;
  late TextEditingController _postalCodeController;

  final List<String> _provinces = [
    'Eastern Cape',
    'Free State',
    'Gauteng',
    'KwaZulu-Natal',
    'Limpopo',
    'Mpumalanga',
    'North West',
    'Northern Cape',
    'Western Cape',
  ];
  String _province = '';
  String _provinceInput = '';
  int _currentPageIndex = 0;
  bool _isProvinceSelected = false;

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _surnameController = TextEditingController();
    _emailController = TextEditingController();
    _cellController = TextEditingController();

    _institutionController = TextEditingController();
    _knownAsController = TextEditingController();
    _additionalInfo = TextEditingController();
    _address1Controller = TextEditingController();
    _address2Controller = TextEditingController();
    _address3Controller = TextEditingController();
    _suburbController = TextEditingController();
    _postalCodeController = TextEditingController();
  }

  @override
  void dispose() {
    _nameController.dispose();
    _surnameController.dispose();
    _emailController.dispose();
    _cellController.dispose();

    _institutionController.dispose();
    _knownAsController.dispose();
    _additionalInfo.dispose();
    _address1Controller.dispose();
    _address2Controller.dispose();
    _address3Controller.dispose();
    _suburbController.dispose();
    _postalCodeController.dispose();

    super.dispose();
  }

  Future<void> _submitForm() async {
    if (_submitting) return;
    final sessionProvider = Provider.of<SessionProvider>(
      context,
      listen: false,
    );
    TertiaryVerifyService.saveStatistic(
      title: 'Report Institution',
      description: 'Report Institution, Submit Button Clicked',
      sessionId: sessionProvider.sessionId,
    );

    setState(() => _validationStarted = true);
    if (_formKey.currentState!.validate()) {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => _submitting = true);
      final submission = await ReportSubmissionService.reportBogusInstitution(
        userName: _nameController.text,
        userSurname: _surnameController.text,
        userEmail: _emailController.text,
        userCellNumber: _cellController.text.trim(),
        instName: _institutionController.text,
        instKnownAs: _knownAsController.text,
        instAddressLine1: _address1Controller.text,
        instAddressLine2: _address2Controller.text,
        instAddressLine3: _address3Controller.text,
        provinceName: _province,
        instSuburb: _suburbController.text,
        instPostalCode: _postalCodeController.text,
        additionalInfo: _additionalInfo.text,
      );

      final remembered = await submission.remember(ReportKind.institution);
      if (!mounted) return;
      if (submission.success) {
        await showModalBottomSheet<void>(
          isScrollControlled: true,
          isDismissible: false,
          enableDrag: false,
          context: context,
          builder: (BuildContext context) {
            return SuccessBottomSheet(
              title: "Institution reported",
              message:
                  "Thank you for reporting this institution. "
                  "We appreciate your efforts in helping us maintain "
                  "the standards and legitimacy of institutions in our system. "
                  "An acknowledgement email will be sent to you shortly with "
                  "further information regarding your report."
                  "${submission.confirmation(remembered: remembered)}",
              navTo: '',
              eventTitle: 'Report Institution',
              eventDesc:
                  "Success Bottom Sheet, Close Button Clicked On Report Institution Page",
            );
          },
        );
        // Every dismissal path (including system back) leaves the completed form.
        if (mounted) Common.goHome(context);
      } else {
        await showModalBottomSheet<void>(
          isScrollControlled: true,
          context: context,
          builder: (BuildContext context) {
            return const FailureBottomSheet(
              title: "Service unavailable",
              message:
                  "We apologize for the inconvenience, but we "
                  "are unable to submit your report at this time. "
                  "Please try again later or contact our support team for assistance.",
              navTo: '',
              eventTitle: 'Report Institution',
              eventDesc:
                  "Failure Bottom Sheet, Close Button Clicked On Report Institution",
            );
          },
        );
        if (mounted) setState(() => _submitting = false);
      }
    }
  }

  @override
  Widget build(BuildContext context) {
    final sessionProvider = Provider.of<SessionProvider>(context);
    return PopScope(
      canPop: !_submitting,
      child: Scaffold(
        appBar: Common.buildAppBar(context, navigationEnabled: !_submitting),
        body: SingleChildScrollView(
          child: Column(
            children: [
              Common.buildFormCardHeader(
                "Report Bogus Institution",
                "We deploy all efforts to protect the private nature of your personal information.",
                "assets/images/report.png",
              ),
              Common.surface(
                child: AbsorbPointer(
                  absorbing: _submitting,
                  child: Form(
                    key: _formKey,
                    autovalidateMode: _validationStarted
                        ? AutovalidateMode.onUserInteraction
                        : AutovalidateMode.disabled,
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Common.stepProgress(_currentPageIndex, 3),
                        if (_currentPageIndex == 0)
                          const Text(
                            'Personal details',
                            style: TextStyle(
                              fontSize: 21.0,
                              fontWeight: FontWeight.bold,
                              fontFamily: "DefaultFont",
                              color: Common.primaryColor,
                            ),
                          ),
                        if (_currentPageIndex == 0)
                          const SizedBox(height: 14.0),
                        if (_currentPageIndex == 0)
                          TextFormField(
                            controller: _nameController,
                            decoration: Common.buildInputDecoration(
                              'Name',
                              'Enter name',
                            ),
                            validator: CommonValidator.validateName,
                          ),
                        if (_currentPageIndex == 0) const SizedBox(height: 14),
                        if (_currentPageIndex == 0)
                          TextFormField(
                            controller: _surnameController,
                            decoration: Common.buildInputDecoration(
                              'Surname',
                              'Enter surname',
                            ),
                            validator: CommonValidator.validateSurname,
                          ),
                        if (_currentPageIndex == 0) const SizedBox(height: 14),
                        if (_currentPageIndex == 0)
                          TextFormField(
                            controller: _emailController,
                            decoration: Common.buildInputDecoration(
                              'Email address',
                              'Enter email address',
                            ),
                            validator: CommonValidator.validateEmail,
                          ),
                        if (_currentPageIndex == 0) const SizedBox(height: 14),
                        if (_currentPageIndex == 0)
                          TextFormField(
                            controller: _cellController,
                            keyboardType: TextInputType.phone,
                            decoration: Common.buildInputDecoration(
                              'Cell number',
                              'Enter cell number',
                            ),
                            validator: CommonValidator.validateCellNumber,
                          ),
                        if (_currentPageIndex == 1)
                          const Text(
                            'Institution details',
                            style: TextStyle(
                              fontSize: 21.0,
                              fontWeight: FontWeight.bold,
                              fontFamily: "DefaultFont",
                              color: Common.primaryColor,
                            ),
                          ),
                        if (_currentPageIndex == 1)
                          const SizedBox(height: 14.0),
                        if (_currentPageIndex == 1)
                          TextFormField(
                            controller: _institutionController,
                            decoration: Common.buildInputDecoration(
                              'Institution Name',
                              'Enter institution name',
                            ),
                            validator: (value) {
                              if (value == null ||
                                  value.isEmpty ||
                                  value.trim().isEmpty) {
                                return 'Please enter institution name';
                              }
                              return null;
                            },
                          ),
                        if (_currentPageIndex == 1) const SizedBox(height: 14),
                        if (_currentPageIndex == 1)
                          TextFormField(
                            controller: _knownAsController,
                            decoration: Common.buildInputDecoration(
                              'Known as',
                              'Enter know as name',
                            ),
                            validator: (value) {
                              if (value == null ||
                                  value.isEmpty ||
                                  value.trim().isEmpty) {
                                return 'Please enter institution name';
                              }
                              return null;
                            },
                          ),
                        if (_currentPageIndex == 1) const SizedBox(height: 14),
                        if (_currentPageIndex == 1)
                          TextFormField(
                            controller: _additionalInfo,
                            decoration: Common.buildInputDecoration(
                              'Additional Info',
                              'Enter additional information',
                            ),
                            validator: (value) {
                              if (value == null ||
                                  value.isEmpty ||
                                  value.trim().isEmpty) {
                                return 'Please enter additional information';
                              }
                              return null;
                            },
                          ),
                        if (_currentPageIndex == 2)
                          const Text(
                            'Institution address',
                            style: TextStyle(
                              fontSize: 21.0,
                              fontWeight: FontWeight.bold,
                              fontFamily: "DefaultFont",
                              color: Common.primaryColor,
                            ),
                          ),
                        if (_currentPageIndex == 2)
                          const SizedBox(height: 14.0),
                        if (_currentPageIndex == 2)
                          TextFormField(
                            controller: _address1Controller,
                            decoration: Common.buildInputDecoration(
                              'Address line 1',
                              'Enter address line 1',
                            ),
                            validator: (value) {
                              if (value == null ||
                                  value.isEmpty ||
                                  value.trim().isEmpty) {
                                return 'Please enter address line 1';
                              }
                              return null;
                            },
                          ),
                        if (_currentPageIndex == 2) const SizedBox(height: 14),
                        if (_currentPageIndex == 2)
                          TextFormField(
                            controller: _address2Controller,
                            decoration: Common.buildInputDecoration(
                              'Address line 2',
                              'Enter address line 2',
                            ),
                            validator: (value) {
                              if (value == null ||
                                  value.isEmpty ||
                                  value.trim().isEmpty) {
                                return 'Please enter address line 2';
                              }
                              return null;
                            },
                          ),
                        if (_currentPageIndex == 2) const SizedBox(height: 14),
                        if (_currentPageIndex == 2)
                          TextFormField(
                            controller: _address3Controller,
                            decoration: Common.buildInputDecoration(
                              'Address line 3',
                              'Enter address line 3',
                            ),
                            validator: (value) {
                              return null;
                            },
                          ),
                        if (_currentPageIndex == 2) const SizedBox(height: 14),
                        if (_currentPageIndex == 2)
                          Autocomplete<String>(
                            initialValue: TextEditingValue(
                              text: _provinceInput,
                            ),
                            optionsBuilder: (textEditingValue) {
                              return _provinces.where(
                                (option) => option.toLowerCase().contains(
                                  textEditingValue.text.toLowerCase(),
                                ),
                              );
                            },
                            onSelected: (String selection) {
                              setState(() {
                                _province = selection;
                                _provinceInput = selection;
                                _isProvinceSelected = true;
                              });
                              if (_validationStarted) {
                                _formKey.currentState?.validate();
                              }
                            },
                            fieldViewBuilder:
                                (
                                  BuildContext context,
                                  TextEditingController textEditingController,
                                  FocusNode focusNode,
                                  VoidCallback onFieldSubmitted,
                                ) {
                                  return Column(
                                    children: [
                                      TextFormField(
                                        controller: textEditingController,
                                        focusNode: focusNode,
                                        onFieldSubmitted: (_) =>
                                            onFieldSubmitted(),
                                        onChanged: (value) {
                                          _provinceInput = value;
                                          _isProvinceSelected = false;
                                          if (_validationStarted) {
                                            _formKey.currentState?.validate();
                                          }
                                        },
                                        decoration:
                                            Common.buildInputDecoration(
                                              'Province',
                                              'Search for province',
                                            ).copyWith(
                                              prefixIcon: const Icon(
                                                Icons.location_on_outlined,
                                              ),
                                            ),
                                        validator: (value) {
                                          if (!_isProvinceSelected ||
                                              value != _province) {
                                            return 'Please select a province'; // Return the error message if institution is not selected
                                          }
                                          return null; // Return null if there are no validation errors
                                        },
                                      ),
                                    ],
                                  );
                                },
                            displayStringForOption: (option) => option,
                            optionsViewBuilder:
                                (context, onSelected, options) =>
                                    Common.autocompleteOptions<String>(
                                      field: 'Province',
                                      options: options,
                                      onSelected: onSelected,
                                      title: (option) => option,
                                      leading: (_) => const Icon(
                                        Icons.location_on_outlined,
                                        color: Common.primaryColor,
                                      ),
                                    ),
                          ),
                        if (_currentPageIndex == 2) const SizedBox(height: 14),
                        if (_currentPageIndex == 2)
                          TextFormField(
                            controller: _suburbController,
                            decoration: Common.buildInputDecoration(
                              'Suburb/Area',
                              'Enter suburb/area',
                            ),
                            validator: (value) {
                              if (value == null ||
                                  value.isEmpty ||
                                  value.trim().isEmpty) {
                                return 'Please enter suburb/area';
                              }
                              return null;
                            },
                          ),
                        if (_currentPageIndex == 2) const SizedBox(height: 14),
                        if (_currentPageIndex == 2)
                          TextFormField(
                            controller: _postalCodeController,
                            keyboardType: TextInputType.number,
                            decoration: Common.buildInputDecoration(
                              'Postal code',
                              'Enter postal code',
                            ),
                            validator: CommonValidator.validatePostalCode,
                          ),
                        const SizedBox(height: 16.0),
                        Row(
                          mainAxisAlignment: _currentPageIndex == 0
                              ? MainAxisAlignment.end
                              : MainAxisAlignment.spaceBetween,
                          children: [
                            if (_currentPageIndex > 0)
                              ElevatedButton(
                                style: Common.getWizardButtonStyle(),
                                onPressed: _submitting
                                    ? null
                                    : () {
                                        FocusManager.instance.primaryFocus
                                            ?.unfocus();
                                        TertiaryVerifyService.saveStatistic(
                                          title: 'Report Institution',
                                          description:
                                              'Report Institution, Previous Button Clicked',
                                          sessionId: sessionProvider.sessionId,
                                        );
                                        setState(() {
                                          _currentPageIndex--;
                                          _validationStarted = false;
                                        });
                                      },
                                child: Text(
                                  'PREVIOUS',
                                  style: Common.getWizardButtonTextStyle(),
                                ),
                              ),
                            if (_currentPageIndex < 2)
                              ElevatedButton(
                                style: Common.getWizardSubmitButtonStyle(),
                                onPressed: () {
                                  TertiaryVerifyService.saveStatistic(
                                    title: 'Report Institution',
                                    description:
                                        'Report Institution, Next Button Clicked',
                                    sessionId: sessionProvider.sessionId,
                                  );
                                  setState(() => _validationStarted = true);
                                  if (_formKey.currentState!.validate()) {
                                    FocusManager.instance.primaryFocus
                                        ?.unfocus();
                                    setState(() {
                                      _validationStarted = false;
                                      _currentPageIndex++;
                                    });
                                  }
                                },
                                child: Text(
                                  'NEXT',
                                  style:
                                      Common.getWizardSubmitButtonTextStyle(),
                                ),
                              ),
                            if (_currentPageIndex == 2)
                              ElevatedButton(
                                style: Common.getWizardSubmitButtonStyle(),
                                onPressed: _submitting ? null : _submitForm,
                                child: Text(
                                  'SUBMIT',
                                  style:
                                      Common.getWizardSubmitButtonTextStyle(),
                                ),
                              ),
                          ],
                        ),
                      ],
                    ),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
