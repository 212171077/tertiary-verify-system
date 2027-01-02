import 'dart:convert';
import 'package:http/http.dart' as http;
import 'package:tertiary_verify/model/welcome_data.dart';
import '../model/course.dart';
import '../model/institution.dart';
import '../model/course_detail.dart';
import '../model/reported_institution.dart';
import 'directory_cache.dart';

export 'directory_cache.dart' show DirectorySnapshot;

class TertiaryVerifyService {
  //static String hostName = "http://localhost:8081/api/tertiary_verify";
  static String hostName =
      "https://tertiaryverify.dedicated.co.za:8082/api/tertiary_verify";

  static DirectoryCache directoryCache = DirectoryCache();

  // Test seam for deterministic read-only transport failures. Production uses HTTP.
  static Future<http.Response> Function(Uri) directoryGet = http.get;

  static final _institutionSource = Expando<_DirectorySource>(
    'public institution source',
  );

  static DateTime? directoryCheckedAtFor(Institution institution) =>
      _institutionSource[institution]?.checkedAt;

  /// A manually constructed/restored institution cannot claim live status.
  static bool isCachedInstitution(Institution institution) =>
      _institutionSource[institution]?.isCached ?? true;

  static void markSavedInstitution(
    Institution institution,
    DateTime? checkedAt,
  ) {
    _institutionSource[institution] = _DirectorySource(
      checkedAt?.toUtc(),
      true,
    );
  }

  static void _setInstitutionSources(
    Iterable<Institution> institutions,
    DateTime checkedAt,
    bool isCached,
  ) {
    final source = _DirectorySource(checkedAt, isCached);
    for (final institution in institutions) {
      _institutionSource[institution] = source;
    }
  }

  static String institutionImage(dynamic value) {
    final image = value is String ? value.trim() : '';
    if (image == 'assets/images/institution.png' ||
        image == '/assets/images/institution.png') {
      return 'assets/images/institution.png';
    }
    final uri = Uri.tryParse(image);
    if (uri != null &&
        (uri.scheme == 'http' || uri.scheme == 'https') &&
        uri.host.isNotEmpty) {
      return image;
    }
    return 'assets/images/institution.png';
  }

  // A directory response may contain partial contact or accreditation details.
  // Preserve its identity and render absent display fields as unavailable.
  static String _displayText(dynamic value) =>
      value is String ? value.trim() : '';

  static Institution _publicInstitution(dynamic inst) {
    final addressList = inst['addressList'];
    final applyLink = _displayText(inst['applyLink']);
    return Institution(
      id: inst['id'],
      name: inst['name'],
      knownAs: _displayText(inst['knownAs']),
      cellNumber: _displayText(inst['cellNumber']),
      email: _displayText(inst['email']),
      accreditedNumber: _displayText(inst['accreditedNumber']),
      addressList: addressList is List
          ? addressList
                .whereType<String>()
                .map((address) => address.trim())
                .where((address) => address.isNotEmpty)
                .toList()
          : <String>[],
      image: institutionImage(inst['image']),
      accreditedStartDate: _displayText(inst['accreditedStartDate']),
      accreditedEndDate: _displayText(inst['accreditedEndDate']),
      applyLink: applyLink,
      showApplyLink: inst['prioritize'] == true && applyLink.isNotEmpty,
      status: _displayText(inst['status']),
      statusDescription: _displayText(inst['statusDescription']),
      prioritize: inst['prioritize'] == true,
    );
  }

  // Store only public display fields used by the directory. A new response
  // cannot accidentally persist arbitrary extra backend fields.
  static Map<String, dynamic> _selectFields(dynamic raw, List<String> fields) {
    if (raw is! Map) {
      throw const FormatException('Invalid directory entry');
    }
    return {
      for (final field in fields) field: _publicCacheValue(field, raw[field]),
    };
  }

  static dynamic _publicCacheValue(String field, dynamic value) {
    if (field == 'addressList') {
      return value is List ? value.whereType<String>().toList() : <String>[];
    }
    return value is String || value is num || value is bool ? value : null;
  }

  static Map<String, dynamic> _institutionCacheJson(dynamic raw) =>
      _selectFields(raw, const [
        'id',
        'name',
        'knownAs',
        'cellNumber',
        'email',
        'accreditedNumber',
        'addressList',
        'image',
        'accreditedStartDate',
        'accreditedEndDate',
        'applyLink',
        'prioritize',
        'status',
        'statusDescription',
      ]);

  static List<dynamic> _courseDirectoryCacheJson(List<dynamic> raw) => raw.map((
    entry,
  ) {
    final course = _selectFields(entry, const ['id', 'name', 'type', 'level']);
    final institutions = entry['institutionList'];
    course['institutionList'] = institutions is List
        ? institutions.map(_institutionCacheJson).toList()
        : [];
    return course;
  }).toList();

  static List<dynamic> _institutionCoursesCacheJson(List<dynamic> raw) => raw
      .map(
        (entry) => _selectFields(entry, const [
          'id',
          'description',
          'courseType',
          'courseLevel',
        ]),
      )
      .toList();

  static Future<DirectorySnapshot<T>> _loadDirectory<T>({
    required String endpoint,
    required List<T> Function(List<dynamic>) parse,
    required List<dynamic> Function(List<dynamic>) cachePayload,
    required bool allowCached,
    required String failureMessage,
    void Function(List<T>, DateTime, bool)? markSource,
  }) async {
    final uri = Uri.parse('$hostName/$endpoint');
    final cache = directoryCache;
    Future<DirectorySnapshot<T>> fail(Object error) async {
      if (allowCached) {
        final cached = await cache.read(uri);
        if (cached != null) {
          try {
            final items = parse(cached.payload);
            markSource?.call(items, cached.checkedAt, true);
            return DirectorySnapshot<T>(
              items: items,
              checkedAt: cached.checkedAt,
              isCached: true,
            );
          } on Object {
            // A malformed cache is never a substitute for a valid response.
            await cache.invalidate(uri);
          }
        }
      }
      throw error;
    }

    final http.Response response;
    try {
      response = await directoryGet(uri).timeout(const Duration(seconds: 20));
    } on Exception catch (error) {
      // Timeout or connectivity failure: offline snapshots may still be useful.
      return fail(error);
    }
    if (response.statusCode != 200) {
      final error = Exception(failureMessage);
      if (response.statusCode >= 500 ||
          response.statusCode == 408 ||
          response.statusCode == 429) {
        return fail(error);
      }
      // Do not revive explicitly unavailable or unauthorized live records.
      await cache.invalidate(uri);
      throw error;
    }

    // A live malformed response must show the load error rather than
    // concealing a contract regression or overwriting the last good cache.
    final raw = jsonDecode(response.body);
    if (raw is! List) throw const FormatException('Invalid directory response');
    final items = parse(raw);
    final checkedAt = cache.now().toUtc();
    markSource?.call(items, checkedAt, false);
    await cache.save(uri, cachePayload(raw), checkedAt);
    return DirectorySnapshot<T>(
      items: items,
      checkedAt: checkedAt,
      isCached: false,
    );
  }

  static List<CourseDetail> _publicCourses(List<dynamic> data) {
    return data.map((courseData) {
      final course = CourseDetail(
        image: 'assets/images/course.png',
        name: courseData['name'],
        type: courseData['type'],
        level: courseData['level'],
        institutions: [],
      );
      final providers = courseData['institutionList'];
      if (providers is List) {
        for (final inst in providers) {
          course.institutions.add(_publicInstitution(inst));
        }
      }
      return course;
    }).toList();
  }

  static Future<DirectorySnapshot<CourseDetail>> loadAccreditedCourses({
    bool allowCached = true,
  }) => _loadDirectory(
    endpoint: 'find_accredited_courses',
    parse: _publicCourses,
    cachePayload: _courseDirectoryCacheJson,
    allowCached: allowCached,
    failureMessage: 'Failed to load courses',
    markSource: (courses, time, cached) => _setInstitutionSources(
      courses.expand((course) => course.institutions),
      time,
      cached,
    ),
  );

  // Keep existing callers live-only unless they explicitly render cache state.
  static Future<List<CourseDetail>> fetchAccreditedCourses() async =>
      (await loadAccreditedCourses(allowCached: false)).items;

  static Future<List<Course>> findAllCourses() async {
    final response = await http
        .get(Uri.parse('$hostName/find_all_courses'))
        .timeout(const Duration(seconds: 20));
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);

      final List<Course> courses = [];

      for (var cs in data) {
        final course = Course(
          id: cs['id'],
          image: "assets/images/course.png",
          name: cs['description'],
          type: cs['courseType'],
          level: cs['courseLevel'],
        );

        courses.add(course);
      }
      return courses;
    } else {
      throw Exception('Failed to load courses');
    }
  }

  static Future<DirectorySnapshot<Institution>> loadAccreditedInstitutions({
    bool allowCached = true,
  }) => _loadDirectory(
    endpoint: 'find_accredited_institutions',
    parse: (data) => data.map(_publicInstitution).toList(),
    cachePayload: (data) => data.map(_institutionCacheJson).toList(),
    allowCached: allowCached,
    failureMessage: 'Failed to load institutions',
    markSource: _setInstitutionSources,
  );

  static Future<List<Institution>> fetchAccreditedInstitutions() async =>
      (await loadAccreditedInstitutions(allowCached: false)).items;

  static Future<List<Institution>> findAllInstitutions() async {
    final response = await http
        .get(Uri.parse('$hostName/find_all_institutions'))
        .timeout(const Duration(seconds: 20));
    if (response.statusCode == 200) {
      final data = jsonDecode(response.body);

      final List<Institution> institutions = [];

      for (var inst in data) {
        final institution = Institution(
          id: inst['id'],
          name: inst['institutionName'],
          knownAs: '',
          cellNumber: inst['contactNumber'],
          email: '',
          accreditedNumber: inst['accreditationNumber'],
          addressList: [],
          image: institutionImage(inst['image']),
          accreditedStartDate: '',
          accreditedEndDate: '',
          applyLink: inst['applyLink'] ?? '',
          showApplyLink:
              inst['prioritize'] == true &&
              inst['applyLink'] != null &&
              inst['applyLink'].isNotEmpty,
          status: inst['status'],
          statusDescription: inst['statusDescription'],
          prioritize: inst['prioritize'] == true,
        );
        institutions.add(institution);
      }

      return institutions;
    } else {
      throw Exception('Failed to load institutions');
    }
  }

  static Future<DirectorySnapshot<Course>> loadInstitutionCourses(
    int instID, {
    bool allowCached = true,
  }) => _loadDirectory(
    endpoint: 'find_institution_course/$instID',
    parse: (data) => data
        .map(
          (cs) => Course(
            id: cs['id'],
            image: 'assets/images/course.png',
            name: cs['description'],
            type: cs['courseType'],
            level: cs['courseLevel'],
          ),
        )
        .toList(),
    cachePayload: _institutionCoursesCacheJson,
    allowCached: allowCached,
    failureMessage: 'Failed to load courses',
  );

  static Future<List<Course>> fetchInstitutionCourses(int instID) async =>
      (await loadInstitutionCourses(instID, allowCached: false)).items;

  static Future<bool> sendContactUsMessage({
    required String name,
    required String email,
    required String phone,
    required String message,
  }) async {
    final url = Uri.parse('$hostName/contact_us');
    final data = {
      'cellNumber': phone.startsWith('+27') ? '0${phone.substring(3)}' : phone,
      'email': email,
      'fullName': name,
      'message': message,
    };

    try {
      final response = await http
          .post(
            url,
            headers: {'Content-Type': 'application/json'},
            body: json.encode(data),
          )
          .timeout(const Duration(seconds: 20));
      return response.statusCode == 200 &&
          jsonDecode(response.body)['success'] == true;
    } catch (_) {
      return false;
    }
  }

  static Future<ReportedInstitution> findReportedInstitution(
    String refNumber,
  ) async {
    try {
      final response = await http
          .get(
            Uri.parse(
              '$hostName/find_reported_institution/${Uri.encodeComponent(refNumber.trim())}',
            ),
          )
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data['success']) {
          return ReportedInstitution(
            success: true,
            institutionName: data['institutionName'],
            reportType: data['reportType'],
            reportedDate: data['reportedDate'],
            refNumber: data['refNumber'],
            investigatorFeedback: data['investigatorFeedback'],
            status: data['status'],
            lastUpdatedDate: data['lastUpdatedDate'],
            errorMessage: '',
          );
        } else {
          return ReportedInstitution(
            success: false,
            institutionName: '',
            reportType: '',
            reportedDate: '',
            refNumber: '',
            investigatorFeedback: '',
            status: '',
            lastUpdatedDate: '',
            errorMessage: data['errorMessage'],
          );
        }
      } else {
        throw Exception('Service unavailable');
      }
    } catch (_) {
      return ReportedInstitution(
        success: false,
        institutionName: '',
        reportType: '',
        reportedDate: '',
        refNumber: '',
        investigatorFeedback: '',
        status: '',
        lastUpdatedDate: '',
        errorMessage: 'Service unavailable. Please try again later.',
      );
    }
  }

  static Future<bool> reportBogusInstitution({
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
    final url = Uri.parse('$hostName/report_bogus_institution');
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
      return response.statusCode == 200 &&
          jsonDecode(response.body)['success'] == true;
    } catch (e) {
      print("An error occurred: $e");
      return false;
    }
  }

  static Future<bool> reportBogusCourse({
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
    final url = Uri.parse('$hostName/report_bogus_course');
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
      return response.statusCode == 200 &&
          jsonDecode(response.body)['success'] == true;
    } catch (e) {
      print("An error occurred: $e");
      return false;
    }
  }

  static void saveStatistic({
    required String title,
    required String description,
    required String sessionId,
  }) async {
    final url = Uri.parse('$hostName/save_statistic');
    final data = {
      'title': title,
      'echoRef': sessionId,
      'description': description,
      'channel': 'MOBILE APP',
    };

    await http
        .post(
          url,
          headers: {'Content-Type': 'application/json'},
          body: json.encode(data),
        )
        .then((response) {
          if (response.statusCode == 200) {
            // Request was successful.
            print('Statistic saved successfully.');
          } else {
            // Handle the error.
            print('Failed to save statistic: ${response.statusCode}');
          }
        })
        .catchError((error) {
          // Handle any exceptions.
          print('Error: $error');
        });
  }

  static Future<WelcomeData> getWelcomeData() async {
    try {
      final response = await http
          .get(Uri.parse('$hostName/get_welcome_data'))
          .timeout(const Duration(seconds: 20));

      if (response.statusCode == 200) {
        final data = jsonDecode(response.body);

        if (data['success']) {
          return WelcomeData(
            dataPrivacyUrl: data['dataPrivacyUrl'],
            errorMessage: '',
          );
        } else {
          return WelcomeData(
            dataPrivacyUrl: '',
            errorMessage: data['errorMessage'],
          );
        }
      } else {
        throw Exception('Service unavailable');
      }
    } catch (e) {
      return WelcomeData(dataPrivacyUrl: '', errorMessage: e.toString());
    }
  }
}

class _DirectorySource {
  final DateTime? checkedAt;
  final bool isCached;
  const _DirectorySource(this.checkedAt, this.isCached);
}
