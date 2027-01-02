import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tertiary_verify/pages/success_bottom_sheet.dart';
import 'package:tertiary_verify/service/session_provider.dart';
import 'package:tertiary_verify/validator/common_validator.dart';

import '../model/course.dart';
import '../model/institution.dart';
import '../service/tertiary_verify_service.dart';
import '../service/report_history.dart';
import '../service/report_submission_service.dart';
import 'common.dart';
import 'failure_bottom_sheet.dart';

class ReportCoursePage extends StatefulWidget {
  const ReportCoursePage({super.key});

  @override
  _ReportCoursePageState createState() => _ReportCoursePageState();
}

class _ReportCoursePageState extends State<ReportCoursePage> {
  final _formKey = GlobalKey<FormState>();
  bool _validationStarted = false;
  bool _submitting = false;
  late TextEditingController _nameController;
  late TextEditingController _surnameController;
  late TextEditingController _emailController;
  late TextEditingController _cellController;
  late TextEditingController _courseController;
  late TextEditingController _additionalInfoController;

  List<Course> _courseList = [];
  List<Institution> _institutionList = [];
  bool _loadingLookups = false;
  bool _lookupFailed = false;

  late Course _course;
  late Institution _institution;
  int _currentPageIndex = 0;

  bool _isInstitutionSelected = false;
  bool _isCourseSelected = false;
  // Autocomplete owns its controller; preserve both draft text and selected IDs
  // when the wizard removes and recreates its second step.
  String _institutionInput = '';
  String _courseInput = '';

  @override
  void initState() {
    super.initState();
    _nameController = TextEditingController();
    _surnameController = TextEditingController();
    _emailController = TextEditingController();
    _cellController = TextEditingController();
    _courseController = TextEditingController();
    _additionalInfoController = TextEditingController();
    fetchData();
  }

  Future<void> fetchData() async {
    if (_loadingLookups) return;
    setState(() {
      _loadingLookups = true;
      _lookupFailed = false;
    });
    try {
      final courses = await TertiaryVerifyService.findAllCourses();
      final institutions = await TertiaryVerifyService.findAllInstitutions();
      if (!mounted) return;
      setState(() {
        _courseList = courses;
        _institutionList = institutions;
        _loadingLookups = false;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loadingLookups = false;
        _lookupFailed = true;
      });
    }
  }

  @override
  void dispose() {
    _nameController.dispose();
    _surnameController.dispose();
    _emailController.dispose();
    _cellController.dispose();
    _courseController.dispose();
    _additionalInfoController.dispose();

    super.dispose();
  }

  Future<void> _submitForm() async {
    if (_submitting) return;
    final sessionProvider = Provider.of<SessionProvider>(
      context,
      listen: false,
    );
    TertiaryVerifyService.saveStatistic(
      title: 'Report course',
      description: 'Report Course, Submit Button Clicked',
      sessionId: sessionProvider.sessionId,
    );

    setState(() => _validationStarted = true);
    if (_formKey.currentState!.validate()) {
      FocusManager.instance.primaryFocus?.unfocus();
      setState(() => _submitting = true);
      String courseDesc = '';
      int? courseId;
      String courseType = '';
      String courseLevel = '';
      if (_isCourseSelected && _courseInput == _course.name) {
        courseId = _course.id;
        courseType = _course.type;
        courseLevel = _course.level;
        courseDesc = _course.name;
      } else {
        courseDesc = _courseController.text.trim();
      }

      final submission = await ReportSubmissionService.reportBogusCourse(
        userName: _nameController.text,
        userSurname: _surnameController.text,
        userEmail: _emailController.text,
        instId: _institution.id,
        instName: _institution.name,
        instKnownAs: _institution.knownAs,
        courseId: courseId,
        courseType: courseType,
        userCellNumber: _cellController.text.trim(),
        courseLevel: courseLevel,
        courseDesc: courseDesc,
        additionalInfo: _additionalInfoController.text.trim(),
      );

      final remembered = await submission.remember(ReportKind.course);
      if (!mounted) return;
      if (submission.success) {
        await showModalBottomSheet<void>(
          isScrollControlled: true,
          isDismissible: false,
          enableDrag: false,
          context: context,
          builder: (BuildContext context) {
            return SuccessBottomSheet(
              title: "Bogus course reported",
              message:
                  "Thank you for reporting this bogus course. "
                  "We appreciate your efforts in helping us maintain "
                  "the standards and legitimacy of institutions in our system. "
                  "An acknowledgement email will be sent to you shortly with "
                  "further information regarding your report."
                  "${submission.confirmation(remembered: remembered)}",
              navTo: '',
              eventTitle: 'Report course',
              eventDesc:
                  "Success Bottom Sheet, Close Button Clicked on Report Course Page",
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
              eventTitle: 'Report course',
              eventDesc:
                  "Failure Bottom Sheet, Close Button Clicked On Report course page",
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
                "Report Bogus Course",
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
                        Common.stepProgress(_currentPageIndex, 2),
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
                            'Course details',
                            style: TextStyle(
                              fontSize: 21.0,
                              fontWeight: FontWeight.bold,
                              fontFamily: "DefaultFont",
                              color: Common.primaryColor,
                            ),
                          ),
                        if (_currentPageIndex == 1 && _loadingLookups)
                          const Padding(
                            padding: EdgeInsets.only(top: 14),
                            child: LinearProgressIndicator(),
                          ),
                        if (_currentPageIndex == 1 && _lookupFailed) ...[
                          const SizedBox(height: 14),
                          const Text(
                            'Unable to load courses or institutions.',
                            style: Common.body,
                          ),
                          const SizedBox(height: 8),
                          OutlinedButton.icon(
                            onPressed: fetchData,
                            icon: const Icon(Icons.refresh),
                            label: const Text('RETRY'),
                          ),
                        ],
                        if (_currentPageIndex == 1) const SizedBox(height: 14),
                        if (_currentPageIndex == 1)
                          Autocomplete<Institution>(
                            initialValue: TextEditingValue(
                              text: _institutionInput,
                            ),
                            optionsBuilder:
                                (TextEditingValue textEditingValue) {
                                  return _institutionList.where(
                                    (inst) =>
                                        inst.name.toLowerCase().contains(
                                          textEditingValue.text.toLowerCase(),
                                        ) ||
                                        inst.accreditedNumber
                                            .toLowerCase()
                                            .contains(
                                              textEditingValue.text
                                                  .toLowerCase(),
                                            ) ||
                                        inst.cellNumber.toLowerCase().contains(
                                          textEditingValue.text.toLowerCase(),
                                        ),
                                  );
                                },
                            onSelected: (Institution selection) {
                              setState(() {
                                _institution = selection;
                                _institutionInput = selection.name;
                                _isInstitutionSelected = true;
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
                                  return TextFormField(
                                    controller: textEditingController,
                                    focusNode: focusNode,
                                    onFieldSubmitted: (_) => onFieldSubmitted(),
                                    onChanged: (value) {
                                      _institutionInput = value;
                                      _isInstitutionSelected = false;
                                      if (_validationStarted) {
                                        _formKey.currentState?.validate();
                                      }
                                    },
                                    decoration: buildAutoCompleteDecoration(
                                      'Institution',
                                      'Search for an institution',
                                    ),
                                    validator: (value) {
                                      if (!_isInstitutionSelected ||
                                          value != _institution.name) {
                                        return 'Please select an institution'; // Return the error message if institution is not selected
                                      }
                                      return null; // Return null if there are no validation errors
                                    },
                                  );
                                },
                            displayStringForOption: (Institution inst) =>
                                inst.name,
                            optionsViewBuilder:
                                (
                                  BuildContext context,
                                  AutocompleteOnSelected<Institution>
                                  onSelected,
                                  Iterable<Institution> options,
                                ) {
                                  return Common.autocompleteOptions<
                                    Institution
                                  >(
                                    field: 'Institution',
                                    options: options,
                                    onSelected: onSelected,
                                    title: (item) => item.name,
                                    leading: (item) =>
                                        Common.thumbnail(item.image, size: 36),
                                    subtitle: (item) => Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(
                                          'Ref: ${item.accreditedNumber}',
                                          style: Common.label,
                                        ),
                                        if (item.cellNumber.trim().isNotEmpty)
                                          Text(
                                            item.cellNumber,
                                            style: Common.body.copyWith(
                                              fontSize: 12,
                                            ),
                                          ),
                                      ],
                                    ),
                                  );
                                },
                          ),
                        if (_currentPageIndex == 1) const SizedBox(height: 14),
                        if (_currentPageIndex == 1)
                          Autocomplete<Course>(
                            initialValue: TextEditingValue(text: _courseInput),
                            optionsBuilder:
                                (TextEditingValue textEditingValue) {
                                  return _courseList.where(
                                    (course) =>
                                        course.name.toLowerCase().contains(
                                          textEditingValue.text.toLowerCase(),
                                        ) ||
                                        course.type.toLowerCase().contains(
                                          textEditingValue.text.toLowerCase(),
                                        ) ||
                                        course.level.toLowerCase().contains(
                                          textEditingValue.text.toLowerCase(),
                                        ),
                                  );
                                },
                            onSelected: (Course selection) {
                              setState(() {
                                _course = selection;
                                _courseInput = selection.name;
                                _isCourseSelected = true;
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
                                  return TextFormField(
                                    controller: textEditingController,
                                    focusNode: focusNode,
                                    onFieldSubmitted: (_) => onFieldSubmitted(),
                                    onChanged: (value) {
                                      _courseInput = value;
                                      _isCourseSelected = false;
                                      if (_validationStarted) {
                                        _formKey.currentState?.validate();
                                      }
                                    },
                                    decoration: buildAutoCompleteDecoration(
                                      'Course',
                                      'Search for a course',
                                    ),
                                  );
                                },
                            displayStringForOption: (Course course) =>
                                course.name,
                            optionsViewBuilder:
                                (
                                  BuildContext context,
                                  AutocompleteOnSelected<Course> onSelected,
                                  Iterable<Course> options,
                                ) {
                                  return Common.autocompleteOptions<Course>(
                                    field: 'Course',
                                    options: options,
                                    onSelected: onSelected,
                                    title: (item) => item.name,
                                    leading: (item) => Common.thumbnail(
                                      item.image,
                                      size: 36,
                                      course: true,
                                    ),
                                    subtitle: (item) => Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.start,
                                      children: [
                                        Text(item.type, style: Common.label),
                                        Text(
                                          item.level,
                                          style: Common.body.copyWith(
                                            fontSize: 12,
                                          ),
                                        ),
                                      ],
                                    ),
                                  );
                                },
                          ),
                        if (_currentPageIndex == 1) const SizedBox(height: 10),
                        if (_currentPageIndex == 1)
                          const Text(
                            "If you don't see the course you're looking for listed above, "
                            "kindly specify the course details and we'll do our best to help you out.",
                            style: TextStyle(
                              fontSize: 13,
                              height: 1.4,
                              color: Common.grey,
                            ),
                          ),
                        if (_currentPageIndex == 1) const SizedBox(height: 10),
                        if (_currentPageIndex == 1)
                          TextFormField(
                            controller: _courseController,
                            decoration: Common.buildInputDecoration(
                              'Bogus course details',
                              'Specify course details if it is not available on the above list',
                            ),
                            validator: (value) {
                              if ((value == null || value.trim().isEmpty) &&
                                  !(_isCourseSelected &&
                                      _courseInput == _course.name)) {
                                return 'Specify course details or select one from the above list';
                              }
                              return null;
                            },
                          ),
                        const SizedBox(height: 16.0),
                        if (_currentPageIndex == 1) const SizedBox(height: 10),
                        if (_currentPageIndex == 1)
                          TextFormField(
                            controller: _additionalInfoController,
                            decoration: Common.buildInputDecoration(
                              'Additional Info',
                              'Enter additional information',
                            ),
                            validator: (value) {
                              if (value == null || value.trim().isEmpty) {
                                return 'Please enter additional information';
                              }
                              return null;
                            },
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
                                          title: 'Report course',
                                          description:
                                              'Report Course, Previous Button Clicked',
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
                            if (_currentPageIndex < 1)
                              ElevatedButton(
                                style: Common.getWizardSubmitButtonStyle(),
                                onPressed: () {
                                  TertiaryVerifyService.saveStatistic(
                                    title: 'Report course',
                                    description:
                                        'Report Course, Next Button Clicked',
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
                            if (_currentPageIndex == 1)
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

  InputDecoration buildAutoCompleteDecoration(String label, String hint) =>
      Common.buildInputDecoration(
        label,
        hint,
      ).copyWith(prefixIcon: const Icon(Icons.search_rounded));
}
