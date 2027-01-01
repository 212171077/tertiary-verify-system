import 'package:flutter/material.dart';
import 'package:tertiary_verify/pages/success_bottom_sheet.dart';

class FailureBottomSheet extends StatelessWidget {
  final String title;
  final String message;
  final String navTo;
  final String eventDesc;
  final String eventTitle;

  const FailureBottomSheet({
    super.key,
    required this.title,
    required this.message,
    required this.navTo,
    required this.eventDesc,
    required this.eventTitle,
  });

  @override
  Widget build(BuildContext context) => ResultBottomSheet(
    title: title,
    message: message,
    navTo: navTo,
    eventDesc: eventDesc,
    eventTitle: eventTitle,
    success: false,
  );
}
