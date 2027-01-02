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
        final lowerCaseValue = value.trim().toLowerCase();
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
                                    _AccreditationBadge(status: item.status),
                                  const SizedBox(height: 5),
                                  Text(
                                    item.accreditedStartDate.isEmpty &&
                                            item.accreditedEndDate.isEmpty
                                        ? 'Accreditation dates unavailable'
                                        : 'Valid: ${_displayDate(item.accreditedStartDate)} – ${_displayDate(item.accreditedEndDate)}',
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
                              _InstitutionQuickDetails(item: item),
                              const SizedBox(height: 10),
                              LayoutBuilder(
                                builder: (context, constraints) {
                                  final moreInfo = OutlinedButton.icon(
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
                                  );
                                  if (!item.showApplyLink) {
                                    return SizedBox(
                                      width: double.infinity,
                                      child: moreInfo,
                                    );
                                  }
                                  final apply = ElevatedButton.icon(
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
                                        // The browser may be unavailable.
                                      }
                                      if (context.mounted) {
                                        Common.infoDialog(
                                          context,
                                          title: 'Unable to open link',
                                          message: 'Please try again later.',
                                        );
                                      }
                                    },
                                  );
                                  if (constraints.maxWidth < 300 ||
                                      MediaQuery.textScalerOf(
                                            context,
                                          ).scale(1) >
                                          1.25) {
                                    return Column(
                                      crossAxisAlignment:
                                          CrossAxisAlignment.stretch,
                                      children: [
                                        moreInfo,
                                        const SizedBox(height: 8),
                                        apply,
                                      ],
                                    );
                                  }
                                  return Row(
                                    children: [
                                      Expanded(child: moreInfo),
                                      const SizedBox(width: 8),
                                      Expanded(child: apply),
                                    ],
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

String _displayDate(String value) =>
    value.trim().isEmpty ? 'Not available' : value.trim();

class _AccreditationBadge extends StatelessWidget {
  final String status;
  const _AccreditationBadge({required this.status});

  @override
  Widget build(BuildContext context) {
    final normalized = status.trim().toUpperCase().replaceAll('-', ' ');
    final approved = normalized == 'APPROVED';
    final provisional =
        normalized == 'PROV APPROVED' ||
        normalized == 'PROVISIONAL APPROVED' ||
        normalized == 'PROVISIONALLY APPROVED';
    final foreground = approved ? Common.primaryColor : const Color(0xFF805400);
    final background = approved ? Common.paleGreen : const Color(0xFFFFF1D5);
    return Container(
      padding: const EdgeInsets.symmetric(horizontal: 9, vertical: 5),
      decoration: BoxDecoration(
        color: background,
        borderRadius: BorderRadius.circular(8),
      ),
      child: Row(
        mainAxisSize: MainAxisSize.min,
        children: [
          Icon(
            approved ? Icons.verified_outlined : Icons.info_outline,
            size: 15,
            color: foreground,
          ),
          const SizedBox(width: 5),
          Flexible(
            child: Text(
              approved
                  ? 'Approved'
                  : provisional
                  ? 'Provisionally approved'
                  : status.trim(),
              style: TextStyle(
                color: foreground,
                fontWeight: FontWeight.w600,
                fontSize: 12,
                height: 1.3,
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _InstitutionQuickDetails extends StatelessWidget {
  final Institution item;
  const _InstitutionQuickDetails({required this.item});

  @override
  Widget build(BuildContext context) {
    final contact = item.cellNumber
        .split('/')
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toSet()
        .join('\n');
    final campuses = item.addressList
        .where((address) => address.trim().isNotEmpty)
        .toList();
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Container(
          padding: const EdgeInsets.fromLTRB(12, 4, 12, 4),
          decoration: BoxDecoration(
            color: Common.background,
            borderRadius: BorderRadius.circular(12),
            border: Border.all(color: Common.dividerGreyColor),
          ),
          child: Column(
            children: [
              _QuickDetailRow(
                icon: Icons.assignment_outlined,
                label: 'Accreditation number',
                value: item.accreditedNumber,
              ),
              const Divider(height: 1),
              _QuickDetailRow(
                icon: Icons.call_outlined,
                label: 'Contact number',
                value: contact,
              ),
            ],
          ),
        ),
        if (campuses.isEmpty) ...[
          const SizedBox(height: 12),
          const Text('No address available', style: Common.body),
        ] else ...[
          const SizedBox(height: 16),
          Row(
            children: [
              const Expanded(
                child: Text(
                  'Campus addresses',
                  style: TextStyle(
                    fontSize: 14,
                    fontWeight: FontWeight.w700,
                    color: Common.ink,
                  ),
                ),
              ),
              Common.chip('${campuses.length}'),
            ],
          ),
          const SizedBox(height: 6),
          for (var i = 0; i < campuses.length && i < 2; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 5),
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Common.iconBadge(Icons.location_on_outlined, size: 34),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Campus ${i + 1}', style: Common.label),
                        const SizedBox(height: 3),
                        Text(
                          campuses[i].trim(),
                          style: const TextStyle(
                            fontSize: 13,
                            color: Common.ink,
                            height: 1.45,
                          ),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          if (campuses.length > 2)
            Padding(
              padding: const EdgeInsets.only(top: 6),
              child: Text(
                'See all ${campuses.length} campuses in More info.',
                style: Common.label,
              ),
            ),
        ],
      ],
    );
  }
}

class _QuickDetailRow extends StatelessWidget {
  final IconData icon;
  final String label;
  final String value;
  const _QuickDetailRow({
    required this.icon,
    required this.label,
    required this.value,
  });

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.symmetric(vertical: 9),
    child: Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Icon(icon, color: Common.primaryColor, size: 19),
        const SizedBox(width: 8),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Text(label, style: Common.label),
              const SizedBox(height: 3),
              Text(
                value.trim().isEmpty ? 'Not available' : value.trim(),
                style: const TextStyle(
                  fontSize: 13.5,
                  height: 1.35,
                  fontWeight: FontWeight.w600,
                  color: Common.ink,
                ),
              ),
            ],
          ),
        ),
      ],
    ),
  );
}
