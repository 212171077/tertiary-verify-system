import 'package:flutter/material.dart';
import 'package:tertiary_verify/pages/common.dart';

class SuccessBottomSheet extends StatelessWidget {
  final String title;
  final String message;
  final String navTo;
  final String eventDesc;
  final String eventTitle;

  const SuccessBottomSheet({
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
    success: true,
  );
}

class ResultBottomSheet extends StatelessWidget {
  final String title, message, navTo, eventDesc, eventTitle;
  final bool success;
  const ResultBottomSheet({
    super.key,
    required this.title,
    required this.message,
    required this.navTo,
    required this.eventDesc,
    required this.eventTitle,
    required this.success,
  });

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(22, 10, 22, 22),
      child: Column(
        mainAxisSize: MainAxisSize.min,
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            children: [
              const Spacer(),
              Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: Common.dividerGreyColor,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
              const Expanded(child: SizedBox()),
            ],
          ),
          Align(
            alignment: Alignment.centerRight,
            child: IconButton(
              tooltip: 'Close',
              icon: const Icon(Icons.close),
              onPressed: () {
                final navigator = Navigator.of(context);
                navigator.pop();
                if (success && navTo.isNotEmpty) {
                  navigator.pushNamed(navTo);
                }
              },
            ),
          ),
          Center(
            child: Common.iconBadge(
              success ? Icons.check_circle_outline : Icons.error_outline,
              size: 64,
              foreground: success ? Common.primaryColor : Common.danger,
              background: success ? Common.paleGreen : const Color(0xFFFEECEB),
            ),
          ),
          const SizedBox(height: 13),
          Text(title, textAlign: TextAlign.center, style: Common.heading),
          const SizedBox(height: 9),
          Text(message, textAlign: TextAlign.center, style: Common.body),
          const SizedBox(height: 22),
          SizedBox(
            width: double.infinity,
            child: Common.buildCloseOutlinedButton(
              context,
              navTo,
              eventTitle,
              eventDesc,
            ),
          ),
        ],
      ),
    ),
  );
}
