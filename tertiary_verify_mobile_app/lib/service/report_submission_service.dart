import 'dart:convert';

import 'package:http/http.dart' as http;

import 'report_history.dart';
import 'tertiary_verify_service.dart';

/// The public API returns a reference in MessageResponse.data on success.
/// Older backend versions may not return it. A missing reference must not
/// turn an accepted submission into a failure or cause a duplicate report.
class ReportSubmissionResult {
  final bool success;
  final String? reference;

  const ReportSubmissionResult(this.success, [this.reference]);

  factory ReportSubmissionResult.fromResponse(Object? response) {
    if (response is! Map || response['success'] != true) {
      return const ReportSubmissionResult(false);
    }
    final value = response['data'];
    final reference = value is String ? value.trim() : '';
    return ReportSubmissionResult(
      true,
      ReportReference.isValidReference(reference) ? reference : null,
    );
  }

  /// Persist before presenting the success sheet. Storage failure must not
  /// affect the server submission, and the acknowledgement email still works.
  Future<bool> remember(ReportKind kind) async {
    if (!success || reference == null) return false;
    try {
      await ReportHistory.save(reference!, kind);
      return true;
    } catch (_) {
      return false;
    }
  }

  String confirmation({required bool remembered}) {
    if (reference == null) return '';
    return '\n\nReference number: $reference\n'
        '${remembered ? "Saved privately on this device in My reports." : "Could not save this reference on this device. Keep your acknowledgement email."}';
  }
}

class ReportSubmissionService {
  static Future<ReportSubmissionResult> reportBogusInstitution({
    required String userName,
    required String userSurname,
    required String userEmail,
    required String userCellNumber,
    required String instName,
    required String instKnownAs,
    required String instAddressLine1,
    required String instAddressLine2,
    required String instAddressLine3,
    required String provinceName,
    required String instSuburb,
    required String instPostalCode,
    required String additionalInfo,
  }) async {
    final url = Uri.parse(
      '${TertiaryVerifyService.hostName}/report_bogus_institution',
    );
    final data = {
      'userName': userName,
      'userSurname': userSurname,
      'userEmail': userEmail,
      'userCellNumber': userCellNumber,
      'instName': instName,
      'instKnownAs': instKnownAs,
      'instAddressLine1': instAddressLine1,
      'instAddressLine2': instAddressLine2,
      'instAddressLine3': instAddressLine3,
      'provinceName': provinceName,
      'instSuburb': instSuburb,
      'instPostalCode': instPostalCode,
      'additionalInfo': additionalInfo,
    };

    try {
      final response = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: json.encode(data),
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        return const ReportSubmissionResult(false);
      }
      return ReportSubmissionResult.fromResponse(jsonDecode(response.body));
    } catch (_) {
      // Report body and reference numbers must never be logged.
      return const ReportSubmissionResult(false);
    }
  }

  static Future<ReportSubmissionResult> reportBogusCourse({
    required String userName,
    required String userSurname,
    required String userEmail,
    required int instId,
    required String instName,
    required String instKnownAs,
    required int? courseId,
    required String courseType,
    required String userCellNumber,
    required String courseLevel,
    required String courseDesc,
    String additionalInfo = '',
  }) async {
    final url = Uri.parse(
      '${TertiaryVerifyService.hostName}/report_bogus_course',
    );
    final data = {
      'userName': userName,
      'userSurname': userSurname,
      'userEmail': userEmail,
      'userCellNumber': userCellNumber,
      'instId': instId,
      'instName': instName,
      'instKnownAs': instKnownAs,
      'courseId': courseId,
      'courseType': courseType,
      'courseLevel': courseLevel,
      'courseDesc': courseDesc,
      'additionalInfo': additionalInfo,
    };

    try {
      final response = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: json.encode(data),
          )
          .timeout(const Duration(seconds: 20));
      if (response.statusCode != 200) {
        return const ReportSubmissionResult(false);
      }
      return ReportSubmissionResult.fromResponse(jsonDecode(response.body));
    } catch (_) {
      // Report body and reference numbers must never be logged.
      return const ReportSubmissionResult(false);
    }
  }
}
