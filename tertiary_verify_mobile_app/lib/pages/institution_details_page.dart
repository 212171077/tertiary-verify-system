import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tertiary_verify/service/session_provider.dart';
import 'package:url_launcher/url_launcher_string.dart';

import '../model/course.dart';
import '../model/institution.dart';
import '../service/tertiary_verify_service.dart';
import 'common.dart';
import 'directory_cache_notice.dart';
import 'saved_items_page.dart';
import 'verification_card.dart';

class InstitutionDetailsPage extends StatefulWidget {
  const InstitutionDetailsPage({super.key});

  @override
  State<InstitutionDetailsPage> createState() => _InstitutionDetailsPageState();
}

class _InstitutionDetailsPageState extends State<InstitutionDetailsPage> {
  // create a list to store the items
  List<Course> items = [];
  bool _isLoading = true;
  bool _loadFailed = false;
  bool _cachedCourses = false;
  DateTime? _coursesCheckedAt;
  Institution? institution;

  // create a text controller for the search input field
  final TextEditingController _searchController = TextEditingController();

  // create a filtered list that will change based on the search input
  List<Course> _filteredList = [];

  // function to filter the list based on the search input
  void _filterList(String value) {
    setState(() {
      _filteredList = items.where((item) {
        final lowerCaseValue = value.trim().toLowerCase();
        return item.name.toLowerCase().contains(lowerCaseValue) ||
            item.type.toLowerCase().contains(lowerCaseValue) ||
            item.level.toLowerCase().contains(lowerCaseValue);
      }).toList();
    });
  }

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => _filterList(_searchController.text));
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && institution != null) {
        fetchInstitutionCourses(institution!.id);
      }
    });
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> fetchInstitutionCourses(int instID) async {
    setState(() {
      _isLoading = true;
      _loadFailed = false;
      _cachedCourses = false;
      _coursesCheckedAt = null;
    });
    try {
      final result = await TertiaryVerifyService.loadInstitutionCourses(instID);
      if (!mounted) return;
      items = result.items;
      _cachedCourses = result.isCached;
      _coursesCheckedAt = result.checkedAt;
      _filterList(_searchController.text);
      setState(() => _isLoading = false);
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _isLoading = false;
        _loadFailed = true;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final session = Provider.of<SessionProvider>(context);
    institution = ModalRoute.of(context)!.settings.arguments as Institution;
    final item = institution!;
    void track(String description) => TertiaryVerifyService.saveStatistic(
      title: 'Institution Details',
      description: description,
      sessionId: session.sessionId,
    );

    return Scaffold(
      appBar: Common.buildAppBar(context),
      body: SafeArea(
        child: CustomScrollView(
          keyboardDismissBehavior: ScrollViewKeyboardDismissBehavior.onDrag,
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.stretch,
                children: [
                  _InstitutionProfile(item: item),
                  if (TertiaryVerifyService.isCachedInstitution(item))
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: DirectoryCacheNotice(
                        checkedAt: TertiaryVerifyService.directoryCheckedAtFor(
                          item,
                        ),
                      ),
                    ),
                  Common.surface(
                    padding: const EdgeInsets.all(14),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Row(
                          children: [
                            const Expanded(
                              child: Text(
                                'Institution Details',
                                style: Common.heading,
                              ),
                            ),
                            BookmarkButton.institution(item),
                          ],
                        ),
                        const SizedBox(height: 8),
                        _AccreditationSummary(
                          item: item,
                          onInfo: () {
                            track(
                              'Status Description Dialog, Info Button Clicked',
                            );
                            Common.infoDialog(
                              context,
                              title: 'Status description',
                              message: item.statusDescription.trim().isEmpty
                                  ? 'No status description available.'
                                  : item.statusDescription,
                              onClose: () => track(
                                'Status Description Dialog, Ok Button Clicked',
                              ),
                            );
                          },
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton.icon(
                          key: const ValueKey('share-verification-details'),
                          icon: const Icon(Icons.ios_share_rounded, size: 18),
                          label: const Text('Share verification details'),
                          onPressed: () => VerificationSharing.open(
                            context,
                            snapshot: VerificationSnapshot(
                              institution: item,
                              checkedAt:
                                  TertiaryVerifyService.directoryCheckedAtFor(
                                    item,
                                  ),
                              isCached:
                                  TertiaryVerifyService.isCachedInstitution(
                                    item,
                                  ),
                            ),
                          ),
                        ),
                        if (item.showApplyLink) ...[
                          const SizedBox(height: 12),
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              icon: const Icon(
                                Icons.open_in_new_rounded,
                                size: 18,
                              ),
                              label: const Text('Apply Now'),
                              onPressed: () async {
                                track('Apply Now clicked: ${item.name}');
                                try {
                                  final url = Uri.tryParse(
                                    item.applyLink.trim(),
                                  );
                                  if (url != null &&
                                      (url.scheme == 'http' ||
                                          url.scheme == 'https') &&
                                      url.host.isNotEmpty &&
                                      await launchUrlString(
                                        url.toString(),
                                        mode: LaunchMode.externalApplication,
                                      )) {
                                    return;
                                  }
                                } catch (_) {
                                  // The browser may be unavailable; show a recoverable message.
                                }
                                if (context.mounted) {
                                  Common.infoDialog(
                                    context,
                                    title: 'Unable to open application link',
                                    message: 'Please try again later.',
                                  );
                                }
                              },
                            ),
                          ),
                        ],
                        const SizedBox(height: 12),
                        const Text('Contact details', style: _sectionLabel),
                        const SizedBox(height: 3),
                        _DetailRow(
                          label: 'Phone',
                          value: item.cellNumber
                              .split('/')
                              .map((number) => number.trim())
                              .where((number) => number.isNotEmpty)
                              .toSet()
                              .join('\n'),
                          icon: Icons.call_outlined,
                        ),
                        const Divider(height: 1),
                        _DetailRow(
                          label: 'Email',
                          value: item.email,
                          icon: Icons.mail_outline_rounded,
                        ),
                      ],
                    ),
                  ),
                  _CampusAddresses(addresses: item.addressList),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                    child: const Text(
                      'Accredited Courses',
                      style: Common.heading,
                    ),
                  ),
                  if (_cachedCourses)
                    Padding(
                      padding: const EdgeInsets.symmetric(horizontal: 16),
                      child: DirectoryCacheNotice(
                        checkedAt: _coursesCheckedAt,
                        onRetry: () => fetchInstitutionCourses(item.id),
                      ),
                    ),
                  if (!_isLoading && !_loadFailed) ...[
                    Padding(
                      padding: const EdgeInsets.fromLTRB(16, 0, 16, 4),
                      child: TextField(
                        controller: _searchController,
                        decoration: Common.searchDecoration(
                          'Enter course name...',
                          suffixIcon: IconButton(
                            tooltip: 'Search information',
                            icon: const Icon(Icons.info_outline),
                            onPressed: () {
                              track(
                                'Search Course Info Dialog on Institution Details, Info Button Clicked',
                              );
                              Common.infoDialog(
                                context,
                                title: 'Search Information',
                                message:
                                    'Search by course name, course type or course level.',
                                onClose: () => track(
                                  'Search Course Info Dialog on Institution Details, Ok Button Clicked',
                                ),
                              );
                            },
                          ),
                        ),
                      ),
                    ),
                    Common.resultsCount(_filteredList.length, 'course'),
                  ],
                ],
              ),
            ),
            if (_isLoading)
              SliverToBoxAdapter(
                child: Padding(
                  padding: const EdgeInsets.all(30),
                  child: Common.buildProgressBar(),
                ),
              )
            else if (_loadFailed)
              SliverToBoxAdapter(
                child: Common.buildLoadError(
                  () => fetchInstitutionCourses(item.id),
                ),
              )
            else if (_filteredList.isEmpty)
              SliverToBoxAdapter(
                child: Common.emptyState(
                  'Course not found',
                  'Try a different course name, qualification type or level.',
                ),
              )
            else
              SliverList(
                delegate: SliverChildBuilderDelegate((context, index) {
                  final course = _filteredList[index];
                  return _InstitutionCourseCard(
                    key: ValueKey(course.id),
                    course: course,
                    onExpanded: () => track(
                      'Expansion Tile Clicked on Institution Details, Viewing Course: ${course.name}',
                    ),
                  );
                }, childCount: _filteredList.length),
              ),
            const SliverToBoxAdapter(child: SizedBox(height: 18)),
          ],
        ),
      ),
    );
  }
}

const _sectionLabel = TextStyle(
  color: Common.ink,
  fontSize: 13,
  fontWeight: FontWeight.w700,
  height: 1.35,
);
const _valueStyle = TextStyle(
  color: Common.ink,
  fontSize: 14,
  fontWeight: FontWeight.w600,
  height: 1.4,
);

String _valueOrUnavailable(String value) =>
    value.trim().isEmpty ? 'Not available' : value.trim();

/// Keep identity prominent without repeating details below the profile.
class _InstitutionProfile extends StatelessWidget {
  final Institution item;
  const _InstitutionProfile({required this.item});

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
    child: Container(
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(
        color: Common.deepGreen,
        borderRadius: BorderRadius.circular(16),
      ),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.center,
        children: [
          Common.thumbnail(item.image, size: 58),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'INSTITUTION PROFILE',
                  style: TextStyle(
                    color: Color(0xFFD5E9DF),
                    fontSize: 11,
                    letterSpacing: .7,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 4),
                Text(
                  item.name.trim(),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 19,
                    fontWeight: FontWeight.w700,
                    height: 1.3,
                  ),
                ),
                if (item.knownAs.trim().isNotEmpty &&
                    item.knownAs.trim().toLowerCase() !=
                        item.name.trim().toLowerCase()) ...[
                  const SizedBox(height: 3),
                  Text(
                    item.knownAs.trim(),
                    style: const TextStyle(
                      color: Color(0xFFD5E9DF),
                      fontSize: 12,
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
        ],
      ),
    ),
  );
}

/// Display accreditation status and its date range as a single coherent group.
class _AccreditationSummary extends StatelessWidget {
  final Institution item;
  final VoidCallback onInfo;
  const _AccreditationSummary({required this.item, required this.onInfo});

  @override
  Widget build(BuildContext context) {
    final normalized = item.status.trim().toUpperCase().replaceAll('-', ' ');
    final isApproved = normalized == 'APPROVED';
    final isProvisional =
        normalized == 'PROV APPROVED' ||
        normalized == 'PROVISIONAL APPROVED' ||
        normalized == 'PROVISIONALLY APPROVED';
    final statusLabel = isApproved
        ? 'Approved'
        : isProvisional
        ? 'Provisionally approved'
        : _valueOrUnavailable(item.status);
    final statusColor = isApproved
        ? Common.primaryColor
        : const Color(0xFF805400);
    return Container(
      padding: const EdgeInsets.fromLTRB(12, 4, 12, 12),
      decoration: BoxDecoration(
        color: Common.background,
        borderRadius: BorderRadius.circular(12),
        border: Border.all(color: Common.dividerGreyColor),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.center,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const Text('Accreditation status', style: Common.label),
                    const SizedBox(height: 4),
                    Container(
                      padding: const EdgeInsets.symmetric(
                        horizontal: 9,
                        vertical: 5,
                      ),
                      decoration: BoxDecoration(
                        color: isApproved
                            ? Common.paleGreen
                            : const Color(0xFFFFF1D5),
                        borderRadius: BorderRadius.circular(8),
                      ),
                      child: Row(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Icon(
                            isApproved
                                ? Icons.verified_outlined
                                : Icons.info_outline,
                            color: statusColor,
                            size: 16,
                          ),
                          const SizedBox(width: 5),
                          Flexible(
                            child: Text(
                              statusLabel,
                              style: TextStyle(
                                color: statusColor,
                                fontSize: 13,
                                fontWeight: FontWeight.w700,
                                height: 1.3,
                              ),
                            ),
                          ),
                        ],
                      ),
                    ),
                  ],
                ),
              ),
              IconButton(
                tooltip: 'Status description',
                onPressed: onInfo,
                icon: const Icon(
                  Icons.info_outline,
                  color: Common.primaryColor,
                ),
              ),
            ],
          ),
          const SizedBox(height: 8),
          const Divider(height: 1),
          const SizedBox(height: 10),
          _DetailValue(
            label: 'Accreditation number',
            value: item.accreditedNumber,
          ),
          const SizedBox(height: 10),
          LayoutBuilder(
            builder: (context, constraints) {
              final start = _DetailValue(
                label: 'Valid from',
                value: item.accreditedStartDate,
              );
              final end = _DetailValue(
                label: 'Valid until',
                value: item.accreditedEndDate,
              );
              if (constraints.maxWidth < 260 ||
                  MediaQuery.textScalerOf(context).scale(1) > 1.25) {
                return Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [start, const SizedBox(height: 8), end],
                );
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Expanded(child: start),
                  const SizedBox(width: 12),
                  Expanded(child: end),
                ],
              );
            },
          ),
        ],
      ),
    );
  }
}

class _DetailValue extends StatelessWidget {
  final String label, value;
  const _DetailValue({required this.label, required this.value});

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Common.label),
      const SizedBox(height: 3),
      Text(_valueOrUnavailable(value), style: _valueStyle),
    ],
  );
}

class _DetailRow extends StatelessWidget {
  final String label, value;
  final IconData icon;
  const _DetailRow({
    required this.label,
    required this.value,
    required this.icon,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Common.primaryColor, size: 18),
        const SizedBox(width: 9),
        Expanded(
          child: LayoutBuilder(
            builder: (context, constraints) {
              if (constraints.maxWidth < 240 ||
                  MediaQuery.textScalerOf(context).scale(1) > 1.25) {
                return _DetailValue(label: label, value: value);
              }
              return Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  SizedBox(width: 56, child: Text(label, style: Common.label)),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(_valueOrUnavailable(value), style: _valueStyle),
                  ),
                ],
              );
            },
          ),
        ),
      ],
    ),
  );
}

class _CampusAddresses extends StatelessWidget {
  final List<String> addresses;
  const _CampusAddresses({required this.addresses});

  @override
  Widget build(BuildContext context) => Common.surface(
    padding: const EdgeInsets.all(14),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        const Text('Address Details', style: Common.heading),
        const SizedBox(height: 8),
        if (addresses.isEmpty)
          const Text('No address available', style: Common.body),
        ...addresses.asMap().entries.map(
          (entry) => Padding(
            padding: const EdgeInsets.only(top: 2, bottom: 6),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Common.iconBadge(Icons.location_on_outlined, size: 32),
                const SizedBox(width: 10),
                Expanded(
                  child: _DetailValue(
                    label: addresses.length == 1
                        ? 'Campus address'
                        : 'Campus ${entry.key + 1}',
                    value: entry.value,
                  ),
                ),
              ],
            ),
          ),
        ),
      ],
    ),
  );
}

/// Show the course name once; expand to inspect the qualification metadata.
class _InstitutionCourseCard extends StatefulWidget {
  final Course course;
  final VoidCallback onExpanded;
  const _InstitutionCourseCard({
    super.key,
    required this.course,
    required this.onExpanded,
  });

  @override
  State<_InstitutionCourseCard> createState() => _InstitutionCourseCardState();
}

class _InstitutionCourseCardState extends State<_InstitutionCourseCard> {
  bool _expanded = false;

  @override
  Widget build(BuildContext context) {
    final course = widget.course;
    return Card(
      clipBehavior: Clip.antiAlias,
      child: ExpansionTile(
        leading: Common.thumbnail(course.image, course: true, size: 42),
        title: Text(
          course.name.trim(),
          style: const TextStyle(
            color: Common.ink,
            fontSize: 15,
            fontWeight: FontWeight.w700,
            height: 1.3,
          ),
        ),
        subtitle: _expanded
            ? null
            : Text(
                '${course.type.trim()} · ${course.level.trim()}',
                style: const TextStyle(
                  color: Common.grey,
                  fontSize: 12,
                  height: 1.4,
                ),
              ),
        onExpansionChanged: (expanded) {
          setState(() => _expanded = expanded);
          if (expanded) widget.onExpanded();
        },
        children: [
          const Divider(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(
              color: Common.background,
              borderRadius: BorderRadius.circular(10),
            ),
            child: LayoutBuilder(
              builder: (context, constraints) {
                final type = _DetailValue(
                  label: 'Course type',
                  value: course.type,
                );
                final level = _DetailValue(
                  label: 'Course level',
                  value: course.level,
                );
                if (constraints.maxWidth < 260 ||
                    MediaQuery.textScalerOf(context).scale(1) > 1.25) {
                  return Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [type, const SizedBox(height: 8), level],
                  );
                }
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Expanded(child: type),
                    const SizedBox(width: 12),
                    Expanded(child: level),
                  ],
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
