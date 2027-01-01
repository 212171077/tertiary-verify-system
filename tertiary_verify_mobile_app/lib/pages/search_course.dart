import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tertiary_verify/pages/common.dart';
import 'package:tertiary_verify/service/session_provider.dart';

import '../model/course_detail.dart';
import '../model/institution.dart';
import '../service/tertiary_verify_service.dart';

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

  // create a text controller for the search input field
  final TextEditingController _searchController = TextEditingController();

  // create a filtered list that will change based on the search input
  List<CourseDetail> _filteredList = [];

  // function to filter the list based on the search input
  void _filterList(String value) {
    setState(() {
      _filteredList = items.where((item) {
        String lowerCaseValue = value.toLowerCase();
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
    });
    try {
      final result = await TertiaryVerifyService.fetchAccreditedCourses();
      if (!mounted) return;
      items = result;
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

    return Scaffold(
      appBar: Common.buildAppBar(context),
      body: SafeArea(
        child: Column(
          children: [
            Common.buildHomeCard(
              'Accredited Courses',
              'Explore courses offered by registered institutions.',
              'assets/images/search_course.png',
            ),
            if (!_isLoading && !_loadFailed) ...[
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
                              'Search by course name, course type or course level to filter your results.',
                          onClose: () => track(
                            'Search Course Info Dialog, OK button Clicked',
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              Common.resultsCount(_filteredList.length, 'course'),
            ],
            Expanded(
              child: _isLoading
                  ? Center(child: Common.buildProgressBar())
                  : _loadFailed
                  ? Common.buildLoadError(fetchCourseDetails)
                  : _filteredList.isEmpty
                  ? Common.emptyState(
                      'Course not found',
                      'Try a different course name, qualification type or level.',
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
                              Common.dataItem('Course name', item.name),
                              Common.dataItem('Course type', item.type),
                              Common.dataItem('Course level', item.level),
                              const SizedBox(height: 12),
                              Align(
                                alignment: Alignment.centerLeft,
                                child: Text(
                                  'Institutions offering this course (${item.institutions.length})',
                                  style: const TextStyle(
                                    color: Common.ink,
                                    fontWeight: FontWeight.w700,
                                    fontSize: 14,
                                  ),
                                ),
                              ),
                              const SizedBox(height: 8),
                              HorizontalInstCard(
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

/// Expand a manageable set of readable vertical institution cards at a time.
class HorizontalInstCard extends StatefulWidget {
  final List<Institution> institutions;
  final Function(Institution) onClick;
  const HorizontalInstCard({
    super.key,
    required this.institutions,
    required this.onClick,
  });

  @override
  State<HorizontalInstCard> createState() => _HorizontalInstCardState();
}

class _HorizontalInstCardState extends State<HorizontalInstCard> {
  int _visible = 6;

  @override
  Widget build(BuildContext context) {
    final count = widget.institutions.length;
    return Column(
      children: [
        ...widget.institutions
            .take(_visible)
            .map(
              (inst) => Card(
                color: Common.background,
                margin: const EdgeInsets.only(bottom: 8),
                clipBehavior: Clip.antiAlias,
                child: ListTile(
                  contentPadding: const EdgeInsets.symmetric(
                    horizontal: 10,
                    vertical: 4,
                  ),
                  leading: Common.thumbnail(inst.image, size: 42),
                  title: Text(
                    inst.name,
                    style: const TextStyle(
                      fontWeight: FontWeight.w600,
                      color: Common.ink,
                      fontSize: 13,
                    ),
                  ),
                  trailing: const Icon(
                    Icons.chevron_right_rounded,
                    color: Common.primaryColor,
                  ),
                  onTap: () => widget.onClick(inst),
                ),
              ),
            ),
        if (count > _visible)
          TextButton.icon(
            onPressed: () => setState(() => _visible += 6),
            icon: const Icon(Icons.expand_more),
            label: Text(
              'Show more institutions (${count - _visible} remaining)',
            ),
          ),
      ],
    );
  }
}
