import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tertiary_verify/pages/common.dart';
import 'package:tertiary_verify/service/session_provider.dart';

import '../model/course_detail.dart';
import '../model/institution.dart';
import '../service/tertiary_verify_service.dart';
import 'directory_filters.dart';
import 'directory_cache_notice.dart';
import 'saved_items_page.dart';
import '../service/saved_items.dart';

class SearchCourse extends StatefulWidget {
  const SearchCourse({super.key});

  @override
  _SearchCourseState createState() => _SearchCourseState();
}

class _SearchCourseState extends State<SearchCourse> {
  // create a list to store the items
  List<CourseDetail> items = [];
  bool _isLoading = true;
  bool _loadFailed = false;
  DateTime? _cachedAt;

  // create a text controller for the search input field
  final TextEditingController _searchController = TextEditingController();

  // create a filtered list that will change based on the search input
  List<CourseDetail> _filteredList = [];

  DirectoryFilters _filters = const DirectoryFilters();
  bool _initializedQuery = false;
  SavedItem? _savedSelection;

  void _filterList(String value) {
    if (_savedSelection != null && value != _savedSelection!.name.trim()) {
      _savedSelection = null;
    }
    setState(
      () => _filteredList = filterCourses(
        items,
        value,
        _filters,
        exactSavedName: _savedSelection?.name,
      ),
    );
  }

  void _applyFilters(DirectoryFilters filters) {
    setState(() {
      _savedSelection = null;
      _filters = filters;
      _filteredList = filterCourses(items, _searchController.text, _filters);
    });
  }

  Future<void> _openFilters() async {
    final selected = await showDirectoryFilters(
      context,
      current: _filters,
      firstLabel: 'Qualification type',
      secondLabel: 'NQF level',
      firstOptions: directoryFilterOptions(items.map((item) => item.type)),
      secondOptions: directoryFilterOptions(items.map((item) => item.level)),
    );
    if (mounted && selected != null) _applyFilters(selected);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    if (_initializedQuery) return;
    _initializedQuery = true;
    final query = ModalRoute.of(context)?.settings.arguments;
    if (query is SavedItem && query.kind == 'course') {
      _savedSelection = query;
      _filters = DirectoryFilters(first: query.type, second: query.level);
      _searchController.text = query.name.trim();
    } else if (query is String && query.trim().isNotEmpty) {
      _searchController.text = query.trim();
    }
  }

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => _filterList(_searchController.text));
    fetchCourseDetails();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> fetchCourseDetails() async {
    setState(() {
      _isLoading = true;
      _loadFailed = false;
      _cachedAt = null;
    });
    try {
      final snapshot = await TertiaryVerifyService.loadAccreditedCourses();
      if (!mounted) return;
      items = snapshot.items;
      _cachedAt = snapshot.isCached ? snapshot.checkedAt : null;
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
    void track(String description) => TertiaryVerifyService.saveStatistic(
      title: 'Search Courses',
      description: description,
      sessionId: session.sessionId,
    );

    final viewport = MediaQuery.sizeOf(context);
    final scale = MediaQuery.textScalerOf(context).scale(1);
    final compactHeader =
        viewport.height - MediaQuery.viewInsetsOf(context).bottom < 720 ||
        (viewport.width < 390 && scale > 1.2) ||
        _cachedAt != null;
    return Scaffold(
      appBar: Common.buildAppBar(context),
      body: SafeArea(
        child: Column(
          children: [
            if (compactHeader)
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 0),
                child: Align(
                  alignment: Alignment.centerLeft,
                  child: Text('Accredited Courses', style: Common.heading),
                ),
              )
            else
              Common.buildHomeCard(
                'Accredited Courses',
                'Explore courses offered by registered institutions.',
                'assets/images/search_course.png',
              ),
            if (!_isLoading && !_loadFailed) ...[
              if (_cachedAt != null)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 8, 16, 0),
                  child: DirectoryCacheNotice(
                    checkedAt: _cachedAt,
                    compact: true,
                    onRetry: fetchCourseDetails,
                  ),
                ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: TextField(
                  controller: _searchController,
                  decoration: Common.searchDecoration(
                    'Enter course name...',
                    suffixIcon: IconButton(
                      tooltip: 'Search information',
                      icon: const Icon(Icons.info_outline),
                      onPressed: () {
                        track(
                          'Search Course Info Icon Clicked on Accredited Courses',
                        );
                        Common.infoDialog(
                          context,
                          title: 'Search Information',
                          message:
                              'Search by course name, course type or course level. Use Filters to narrow results by qualification type and NQF level.',
                          onClose: () => track(
                            'Search Course Info Dialog, OK button Clicked',
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              DirectoryFilterBar(
                resultCount: _filteredList.length,
                singular: 'course',
                filters: _filters,
                onOpen: _openFilters,
                onClear: () => _applyFilters(const DirectoryFilters()),
              ),
            ],
            Expanded(
              child: _isLoading
                  ? Center(child: Common.buildProgressBar())
                  : _loadFailed
                  ? Common.buildLoadError(fetchCourseDetails)
                  : _filteredList.isEmpty
                  ? Center(
                      child: SingleChildScrollView(
                        child: Common.emptyState(
                          'Course not found',
                          'Try a different course name or clear your filters.',
                        ),
                      ),
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(top: 4, bottom: 18),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: _filteredList.length,
                      itemBuilder: (context, index) {
                        final item = _filteredList[index];
                        return Card(
                          key: ObjectKey(item),
                          clipBehavior: Clip.antiAlias,
                          child: ExpansionTile(
                            leading: Common.thumbnail(item.image, course: true),
                            title: Text(
                              item.name.trim(),
                              style: const TextStyle(
                                fontSize: 15,
                                fontWeight: FontWeight.w700,
                                color: Common.ink,
                                height: 1.35,
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Text(
                                '${item.type.trim()} · ${item.level.trim()}',
                                style: const TextStyle(
                                  color: Common.grey,
                                  fontSize: 12,
                                  height: 1.4,
                                ),
                              ),
                            ),
                            onExpansionChanged: (expanded) {
                              if (expanded)
                                track(
                                  'Expansion Tile Clicked on Accredited Courses, Viewing Course: ${item.name}',
                                );
                            },
                            children: [
                              const Divider(height: 16),
                              Row(
                                children: [
                                  const Expanded(
                                    child: Text(
                                      'Save for later',
                                      style: Common.label,
                                    ),
                                  ),
                                  BookmarkButton.course(item),
                                ],
                              ),
                              CourseInstitutionPreview(
                                courseName: item.name,
                                institutions: item.institutions,
                                onClick: (inst) {
                                  track(
                                    'Institution Card Clicked, Course: ${item.name}, Institution: ${inst.name}',
                                  );
                                  Navigator.pushNamed(
                                    context,
                                    'institution_details',
                                    arguments: inst,
                                  );
                                },
                              ),
                            ],
                          ),
                        );
                      },
                    ),
            ),
          ],
        ),
      ),
    );
  }
}

/// Keep the course card compact regardless of the number of providers.
class CourseInstitutionPreview extends StatelessWidget {
  static const int previewLimit = 3;
  final String courseName;
  final List<Institution> institutions;
  final ValueChanged<Institution> onClick;

  const CourseInstitutionPreview({
    super.key,
    required this.courseName,
    required this.institutions,
    required this.onClick,
  });

  Future<void> _showAll(BuildContext context) async {
    final selected = await showModalBottomSheet<Institution>(
      context: context,
      isScrollControlled: true,
      useSafeArea: true,
      showDragHandle: true,
      builder: (context) => _InstitutionDirectorySheet(
        courseName: courseName,
        institutions: institutions,
      ),
    );
    if (selected != null && context.mounted) onClick(selected);
  }

  @override
  Widget build(BuildContext context) {
    final count = institutions.length;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          crossAxisAlignment: CrossAxisAlignment.center,
          children: [
            const Expanded(
              child: Text(
                'Institutions offering this course',
                style: TextStyle(
                  color: Common.ink,
                  fontWeight: FontWeight.w700,
                  fontSize: 14,
                  height: 1.3,
                ),
              ),
            ),
            const SizedBox(width: 8),
            Common.chip('$count'),
          ],
        ),
        const SizedBox(height: 10),
        if (count == 0)
          const Padding(
            padding: EdgeInsets.symmetric(vertical: 8),
            child: Text(
              'No accredited institutions found.',
              style: Common.body,
            ),
          )
        else ...[
          ...institutions
              .take(previewLimit)
              .map(
                (inst) => Padding(
                  padding: const EdgeInsets.only(bottom: 6),
                  child: _InstitutionRow(
                    institution: inst,
                    onTap: () => onClick(inst),
                  ),
                ),
              ),
          if (count > previewLimit) ...[
            const SizedBox(height: 4),
            Text(
              'Showing $previewLimit of $count institutions',
              style: Common.label,
              textAlign: TextAlign.center,
            ),
            const SizedBox(height: 8),
            OutlinedButton.icon(
              key: const ValueKey('view-all-institutions'),
              onPressed: () => _showAll(context),
              icon: const Icon(Icons.list_rounded, size: 19),
              label: Text('View all $count institutions'),
            ),
          ],
        ],
      ],
    );
  }
}

class _InstitutionRow extends StatelessWidget {
  final Institution institution;
  final VoidCallback onTap;
  const _InstitutionRow({required this.institution, required this.onTap});

  String get _status {
    final value = institution.status.trim();
    final normalized = value.toUpperCase().replaceAll('-', ' ');
    if (normalized == 'APPROVED') return 'Approved';
    if (normalized == 'PROV APPROVED' ||
        normalized == 'PROVISIONALLY APPROVED' ||
        normalized == 'PROVISIONAL APPROVED')
      return 'Provisionally approved';
    return value;
  }

  @override
  Widget build(BuildContext context) {
    final code = institution.accreditedNumber.trim();
    final status = _status;
    final info = [status, code].where((value) => value.isNotEmpty).join(' · ');
    return Material(
      color: Common.background,
      shape: RoundedRectangleBorder(
        borderRadius: BorderRadius.circular(12),
        side: const BorderSide(color: Common.dividerGreyColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: ListTile(
        dense: true,
        minLeadingWidth: 34,
        horizontalTitleGap: 10,
        contentPadding: const EdgeInsets.symmetric(horizontal: 10, vertical: 2),
        leading: Common.thumbnail(institution.image, size: 36),
        title: Text(
          institution.name,
          style: const TextStyle(
            color: Common.ink,
            fontWeight: FontWeight.w600,
            fontSize: 13,
            height: 1.3,
          ),
        ),
        subtitle: info.isEmpty
            ? null
            : Text(
                info,
                style: const TextStyle(
                  color: Common.grey,
                  fontSize: 11,
                  height: 1.35,
                ),
              ),
        trailing: const Icon(
          Icons.chevron_right_rounded,
          size: 20,
          color: Common.primaryColor,
        ),
        onTap: onTap,
      ),
    );
  }
}

class _InstitutionDirectorySheet extends StatefulWidget {
  final String courseName;
  final List<Institution> institutions;

  const _InstitutionDirectorySheet({
    required this.courseName,
    required this.institutions,
  });

  @override
  State<_InstitutionDirectorySheet> createState() =>
      _InstitutionDirectorySheetState();
}

class _InstitutionDirectorySheetState
    extends State<_InstitutionDirectorySheet> {
  final _search = TextEditingController();
  String _query = '';

  @override
  void dispose() {
    _search.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final query = _query.trim().toLowerCase();
    final filtered = query.isEmpty
        ? widget.institutions
        : widget.institutions
              .where(
                (inst) => [
                  inst.name,
                  inst.knownAs,
                  inst.accreditedNumber,
                  ...inst.addressList,
                ].any((value) => value.toLowerCase().contains(query)),
              )
              .toList();
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.viewInsetsOf(context).bottom),
      child: FractionallySizedBox(
        heightFactor: .9,
        child: SafeArea(
          top: false,
          child: Padding(
            key: const ValueKey('course-institutions-sheet'),
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Row(
                  children: [
                    const Expanded(
                      child: Text(
                        'Institutions offering this course',
                        style: Common.heading,
                      ),
                    ),
                    IconButton(
                      tooltip: 'Close institutions',
                      icon: const Icon(Icons.close),
                      onPressed: () => Navigator.pop(context),
                    ),
                  ],
                ),
                Text(widget.courseName, style: Common.body),
                const SizedBox(height: 12),
                TextField(
                  controller: _search,
                  decoration: Common.searchDecoration(
                    'Search institutions...',
                    suffixIcon: _query.isEmpty
                        ? null
                        : IconButton(
                            tooltip: 'Clear institution search',
                            icon: const Icon(Icons.close, size: 18),
                            onPressed: () {
                              _search.clear();
                              setState(() => _query = '');
                            },
                          ),
                  ),
                  onChanged: (value) => setState(() => _query = value),
                ),
                const SizedBox(height: 8),
                Text(
                  '${filtered.length} of ${widget.institutions.length} institutions',
                  style: Common.label,
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: filtered.isEmpty
                      ? Common.emptyState(
                          'No matching institutions',
                          'Try a different name, accreditation number or location.',
                        )
                      : ListView.separated(
                          key: const ValueKey('all-course-institutions-list'),
                          keyboardDismissBehavior:
                              ScrollViewKeyboardDismissBehavior.onDrag,
                          itemCount: filtered.length,
                          separatorBuilder: (_, __) =>
                              const SizedBox(height: 6),
                          itemBuilder: (context, index) {
                            final inst = filtered[index];
                            return _InstitutionRow(
                              institution: inst,
                              onTap: () => Navigator.pop(context, inst),
                            );
                          },
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
