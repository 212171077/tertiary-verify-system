import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tertiary_verify/service/session_provider.dart';
import 'package:url_launcher/url_launcher_string.dart';

import '../model/course.dart';
import '../model/institution.dart';
import '../service/tertiary_verify_service.dart';
import 'common.dart';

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
  Institution? institution;

  // create a text controller for the search input field
  final TextEditingController _searchController = TextEditingController();

  // create a filtered list that will change based on the search input
  List<Course> _filteredList = [];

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
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (institution != null) {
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
    });
    try {
      final result = await TertiaryVerifyService.fetchInstitutionCourses(
        instID,
      );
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
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 16, 16, 6),
                    child: Container(
                      padding: const EdgeInsets.all(16),
                      decoration: BoxDecoration(
                        color: Common.deepGreen,
                        borderRadius: BorderRadius.circular(18),
                      ),
                      child: Row(
                        crossAxisAlignment: CrossAxisAlignment.center,
                        children: [
                          Common.thumbnail(item.image, size: 68),
                          const SizedBox(width: 14),
                          Expanded(
                            child: Column(
                              crossAxisAlignment: CrossAxisAlignment.start,
                              children: [
                                const Text(
                                  'INSTITUTION PROFILE',
                                  style: TextStyle(
                                    color: Color(0xFFD5E9DF),
                                    fontSize: 11,
                                    letterSpacing: .8,
                                    fontWeight: FontWeight.w600,
                                  ),
                                ),
                                const SizedBox(height: 5),
                                Text(
                                  item.name.trim(),
                                  style: const TextStyle(
                                    color: Colors.white,
                                    fontSize: 21,
                                    fontWeight: FontWeight.w700,
                                    height: 1.25,
                                  ),
                                ),
                                if (item.knownAs.trim().isNotEmpty &&
                                    item.knownAs.trim() != item.name.trim())
                                  Text(
                                    item.knownAs.trim(),
                                    style: const TextStyle(
                                      color: Color(0xFFD5E9DF),
                                      fontSize: 12,
                                    ),
                                  ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                  Common.surface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text(
                          'Institution Details',
                          style: Common.heading,
                        ),
                        const SizedBox(height: 9),
                        Row(
                          children: [
                            Expanded(
                              child: Align(
                                alignment: Alignment.centerLeft,
                                child: Container(
                                  padding: const EdgeInsets.symmetric(
                                    horizontal: 10,
                                    vertical: 6,
                                  ),
                                  decoration: BoxDecoration(
                                    color:
                                        item.status.toLowerCase() == 'approved'
                                        ? Common.paleGreen
                                        : const Color(0xFFFFF1D5),
                                    borderRadius: BorderRadius.circular(8),
                                  ),
                                  child: Text(
                                    item.status,
                                    style: TextStyle(
                                      fontSize: 13,
                                      fontWeight: FontWeight.w700,
                                      color:
                                          item.status.toLowerCase() ==
                                              'approved'
                                          ? Common.primaryColor
                                          : const Color(0xFF805400),
                                    ),
                                  ),
                                ),
                              ),
                            ),
                            IconButton(
                              tooltip: 'Status description',
                              icon: const Icon(
                                Icons.info_outline,
                                color: Common.primaryColor,
                              ),
                              onPressed: () {
                                track(
                                  'Status Description Dialog, Info Button Clicked',
                                );
                                Common.infoDialog(
                                  context,
                                  title: 'Status description',
                                  message: item.statusDescription,
                                  onClose: () => track(
                                    'Status Description Dialog, Ok Button Clicked',
                                  ),
                                );
                              },
                            ),
                          ],
                        ),
                        Common.dataItem(
                          'Accreditation number',
                          item.accreditedNumber,
                          icon: Icons.assignment_outlined,
                        ),
                        Row(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Expanded(
                              child: Common.dataItem(
                                'Start date',
                                item.accreditedStartDate,
                              ),
                            ),
                            const SizedBox(width: 12),
                            Expanded(
                              child: Common.dataItem(
                                'End date',
                                item.accreditedEndDate,
                              ),
                            ),
                          ],
                        ),
                        const Divider(height: 16),
                        Common.dataItem(
                          'Phone',
                          item.cellNumber,
                          icon: Icons.call_outlined,
                        ),
                        Common.dataItem(
                          'Email',
                          item.email,
                          icon: Icons.mail_outline_rounded,
                        ),
                        if (item.showApplyLink)
                          SizedBox(
                            width: double.infinity,
                            child: ElevatedButton.icon(
                              icon: const Icon(
                                Icons.open_in_new_rounded,
                                size: 18,
                              ),
                              label: const Text('Apply Now'),
                              onPressed: () async {
                                if (await canLaunchUrlString(item.applyLink)) {
                                  await launchUrlString(item.applyLink);
                                } else if (context.mounted) {
                                  Common.infoDialog(
                                    context,
                                    title: 'Error',
                                    message: 'Failed to open the link.',
                                  );
                                }
                              },
                            ),
                          ),
                      ],
                    ),
                  ),
                  Common.surface(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        const Text('Address Details', style: Common.heading),
                        if (item.addressList.isEmpty)
                          const Padding(
                            padding: EdgeInsets.only(top: 8),
                            child: Text(
                              'No address available',
                              style: Common.body,
                            ),
                          ),
                        ...item.addressList.asMap().entries.map(
                          (entry) => Common.dataItem(
                            'Campus ${entry.key + 1}',
                            entry.value,
                            icon: Icons.location_on_outlined,
                          ),
                        ),
                      ],
                    ),
                  ),
                  Padding(
                    padding: const EdgeInsets.fromLTRB(18, 14, 18, 8),
                    child: const Text(
                      'Accredited Courses',
                      style: Common.heading,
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
                  return Card(
                    key: ValueKey(course.id),
                    clipBehavior: Clip.antiAlias,
                    child: ExpansionTile(
                      leading: Common.thumbnail(course.image, course: true),
                      title: Text(
                        course.name.trim(),
                        style: const TextStyle(
                          color: Common.ink,
                          fontSize: 15,
                          fontWeight: FontWeight.w700,
                          height: 1.3,
                        ),
                      ),
                      subtitle: Text(
                        '${course.type.trim()} · ${course.level.trim()}',
                        style: const TextStyle(
                          color: Common.grey,
                          fontSize: 12,
                        ),
                      ),
                      onExpansionChanged: (expanded) {
                        if (expanded)
                          track(
                            'Expansion Tile Clicked on Institution Details, Viewing Course: ${course.name}',
                          );
                      },
                      children: [
                        const Divider(height: 16),
                        Common.dataItem('Course name', course.name),
                        Common.dataItem('Course type', course.type),
                        Common.dataItem('Course level', course.level),
                      ],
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
