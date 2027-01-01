import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import 'package:tertiary_verify/pages/common.dart';
import 'package:tertiary_verify/service/session_provider.dart';
import 'package:url_launcher/url_launcher_string.dart';

import '../model/institution.dart';
import '../service/tertiary_verify_service.dart';

class SearchInstitution extends StatefulWidget {
  const SearchInstitution({super.key});

  @override
  _SearchInstitutionState createState() => _SearchInstitutionState();
}

class _SearchInstitutionState extends State<SearchInstitution> {
  // create a list to store the items
  List<Institution> items = [];
  bool _isLoading = true;
  bool _loadFailed = false;

  // create a text controller for the search input field
  final TextEditingController _searchController = TextEditingController();

  // create a filtered list that will change based on the search input
  List<Institution> _filteredList = [];

  void _filterList(String value) {
    setState(() {
      _filteredList = items.where((item) {
        String lowerCaseValue = value.toLowerCase();
        return item.name.toLowerCase().contains(lowerCaseValue) ||
            item.knownAs.toLowerCase().contains(lowerCaseValue) ||
            item.accreditedNumber.toLowerCase().contains(lowerCaseValue) ||
            item.addressList.any(
              (address) => address.toLowerCase().contains(lowerCaseValue),
            );
      }).toList();
    });
  }

  @override
  void initState() {
    super.initState();
    _searchController.addListener(() => _filterList(_searchController.text));
    fetchInstitutions();
  }

  @override
  void dispose() {
    _searchController.dispose();
    super.dispose();
  }

  Future<void> fetchInstitutions() async {
    setState(() {
      _isLoading = true;
      _loadFailed = false;
    });
    try {
      final result = await TertiaryVerifyService.fetchAccreditedInstitutions();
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
      title: 'Search Institution',
      description: description,
      sessionId: session.sessionId,
    );

    return Scaffold(
      appBar: Common.buildAppBar(context),
      body: SafeArea(
        child: Column(
          children: [
            Common.buildHomeCard(
              'Accredited Institutions',
              'Verify institutions registered with the Department of Higher Education and Training.',
              'assets/images/search_inst.png',
            ),
            if (!_isLoading && !_loadFailed) ...[
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 10, 16, 4),
                child: TextField(
                  controller: _searchController,
                  decoration: Common.searchDecoration(
                    'Enter keyword...',
                    suffixIcon: IconButton(
                      tooltip: 'Search information',
                      icon: const Icon(Icons.info_outline),
                      onPressed: () {
                        track(
                          'Search Institution Info Icon Clicked on Accredited Institutions',
                        );
                        Common.infoDialog(
                          context,
                          title: 'Search Information',
                          message:
                              'Search by institution name, alternative name, accreditation number, province or address.',
                          onClose: () => track(
                            'Search Institution Info Dialog, OK button Clicked',
                          ),
                        );
                      },
                    ),
                  ),
                ),
              ),
              Common.resultsCount(_filteredList.length, 'institution'),
            ],
            Expanded(
              child: _isLoading
                  ? Center(child: Common.buildProgressBar())
                  : _loadFailed
                  ? Common.buildLoadError(fetchInstitutions)
                  : _filteredList.isEmpty
                  ? Common.emptyState(
                      'Institution not found',
                      'Try a different institution name or accreditation number.',
                    )
                  : ListView.builder(
                      padding: const EdgeInsets.only(top: 4, bottom: 18),
                      keyboardDismissBehavior:
                          ScrollViewKeyboardDismissBehavior.onDrag,
                      itemCount: _filteredList.length,
                      itemBuilder: (context, index) {
                        final item = _filteredList[index];
                        return Card(
                          key: ValueKey(item.id),
                          clipBehavior: Clip.antiAlias,
                          child: ExpansionTile(
                            leading: Common.thumbnail(item.image),
                            title: Text(
                              item.name.trim(),
                              style: const TextStyle(
                                fontSize: 15,
                                color: Common.ink,
                                fontWeight: FontWeight.w700,
                                height: 1.35,
                              ),
                            ),
                            subtitle: Padding(
                              padding: const EdgeInsets.only(top: 5),
                              child: Column(
                                crossAxisAlignment: CrossAxisAlignment.start,
                                children: [
                                  if (item.status.trim().isNotEmpty)
                                    Common.chip(
                                      item.status.trim(),
                                      icon: Icons.verified_outlined,
                                    ),
                                  const SizedBox(height: 5),
                                  Text(
                                    'Valid: ${item.accreditedStartDate.trim()} – ${item.accreditedEndDate.trim()}',
                                    style: const TextStyle(
                                      fontSize: 12,
                                      color: Common.grey,
                                      height: 1.4,
                                    ),
                                  ),
                                ],
                              ),
                            ),
                            onExpansionChanged: (expanded) {
                              if (expanded)
                                track(
                                  'Expansion Tile Clicked, Viewing Institution: ${item.name}',
                                );
                            },
                            children: [
                              const Divider(height: 16),
                              Common.dataItem(
                                'Accreditation number',
                                item.accreditedNumber,
                                icon: Icons.assignment_outlined,
                              ),
                              Common.dataItem(
                                'Contact number',
                                item.cellNumber,
                                icon: Icons.call_outlined,
                              ),
                              if (item.addressList.isNotEmpty) ...[
                                const SizedBox(height: 4),
                                const Text(
                                  'Campus addresses',
                                  style: Common.label,
                                ),
                                ...item.addressList.map(
                                  (address) => Common.dataItem(
                                    'Address',
                                    address,
                                    icon: Icons.location_on_outlined,
                                  ),
                                ),
                              ],
                              const SizedBox(height: 10),
                              Row(
                                children: [
                                  Expanded(
                                    child: OutlinedButton.icon(
                                      icon: const Icon(
                                        Icons.info_outline,
                                        size: 18,
                                      ),
                                      label: const Text('MORE INFO'),
                                      onPressed: () {
                                        track(
                                          'More Info button Clicked, Viewing ${item.name}',
                                        );
                                        Navigator.pushNamed(
                                          context,
                                          'institution_details',
                                          arguments: item,
                                        );
                                      },
                                    ),
                                  ),
                                  if (item.showApplyLink) ...[
                                    const SizedBox(width: 8),
                                    Expanded(
                                      child: ElevatedButton.icon(
                                        icon: const Icon(
                                          Icons.open_in_new_rounded,
                                          size: 18,
                                        ),
                                        label: const Text('APPLY HERE'),
                                        onPressed: () async {
                                          track(
                                            'Apply here button Clicked, Institution name: ${item.name}',
                                          );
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
                                                  mode: LaunchMode
                                                      .externalApplication,
                                                )) {
                                              return;
                                            }
                                          } catch (_) {
                                            // The browser may be unavailable; show a recoverable message.
                                          }
                                          if (context.mounted) {
                                            Common.infoDialog(
                                              context,
                                              title: 'Unable to open link',
                                              message:
                                                  'Please try again later.',
                                            );
                                          }
                                        },
                                      ),
                                    ),
                                  ],
                                ],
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
