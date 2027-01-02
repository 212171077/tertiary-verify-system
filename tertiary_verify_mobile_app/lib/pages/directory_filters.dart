import 'package:flutter/material.dart';

import '../model/course_detail.dart';
import '../model/institution.dart';
import 'common.dart';

String _key(String value) =>
    value.trim().toLowerCase().replaceAll(RegExp(r'[\s_-]+'), ' ');

/// The public directory appends the province as the final comma-separated
/// address component when a campus has an assigned province.
const southAfricanProvinces = <String>[
  'Eastern Cape',
  'Free State',
  'Gauteng',
  'KwaZulu-Natal',
  'Limpopo',
  'Mpumalanga',
  'North West',
  'Northern Cape',
  'Western Cape',
];

String accreditationLabel(String value) {
  switch (_key(value)) {
    case 'approved':
      return 'Approved';
    case 'prov approved':
    case 'provisional approved':
    case 'provisionally approved':
      return 'Provisionally approved';
    default:
      return value.trim();
  }
}

Set<String> institutionProvinces(Institution institution) {
  final result = <String>{};
  for (final address in institution.addressList) {
    final parts = address
        .split(',')
        .map((value) => value.trim())
        .where((value) => value.isNotEmpty)
        .toList();
    if (parts.isEmpty) continue;
    final province = _key(parts.last);
    for (final candidate in southAfricanProvinces) {
      if (province == _key(candidate)) result.add(candidate);
    }
  }
  return result;
}

List<String> directoryFilterOptions(Iterable<String> values) {
  final unique = <String, String>{};
  for (final value in values) {
    if (value.trim().isNotEmpty) {
      unique.putIfAbsent(_key(value), () => value.trim());
    }
  }
  final result = unique.values.toList();
  result.sort((a, b) {
    final nA = int.tryParse(RegExp(r'\d+').firstMatch(a)?.group(0) ?? '');
    final nB = int.tryParse(RegExp(r'\d+').firstMatch(b)?.group(0) ?? '');
    if (nA != null && nB != null && nA != nB) return nA.compareTo(nB);
    return _key(a).compareTo(_key(b));
  });
  return result;
}

@immutable
class DirectoryFilters {
  final String first;
  final String second;
  const DirectoryFilters({this.first = '', this.second = ''});
  int get count => (first.isEmpty ? 0 : 1) + (second.isEmpty ? 0 : 1);
}

List<Institution> filterInstitutions(
  Iterable<Institution> items,
  String query,
  DirectoryFilters filters,
) {
  final keyword = query.trim().toLowerCase();
  return items.where((item) {
    final matchesKeyword = [
      item.name,
      item.knownAs,
      item.accreditedNumber,
      ...item.addressList,
    ].any((value) => value.toLowerCase().contains(keyword));
    final matchesProvince =
        filters.first.isEmpty ||
        institutionProvinces(item).any((p) => _key(p) == _key(filters.first));
    final matchesStatus =
        filters.second.isEmpty ||
        _key(accreditationLabel(item.status)) == _key(filters.second);
    return matchesKeyword && matchesProvince && matchesStatus;
  }).toList();
}

List<CourseDetail> filterCourses(
  Iterable<CourseDetail> items,
  String query,
  DirectoryFilters filters, {
  String? exactSavedName,
}) {
  final keyword = query.trim().toLowerCase();
  return items.where((item) {
    final matchesKeyword = exactSavedName != null
        ? item.name.trim() == exactSavedName.trim()
        : [
            item.name,
            item.type,
            item.level,
          ].any((value) => value.toLowerCase().contains(keyword));
    return matchesKeyword &&
        (filters.first.isEmpty || _key(item.type) == _key(filters.first)) &&
        (filters.second.isEmpty || _key(item.level) == _key(filters.second));
  }).toList();
}

class DirectoryFilterBar extends StatelessWidget {
  final int resultCount;
  final String singular;
  final DirectoryFilters filters;
  final VoidCallback onOpen;
  final VoidCallback onClear;

  const DirectoryFilterBar({
    super.key,
    required this.resultCount,
    required this.singular,
    required this.filters,
    required this.onOpen,
    required this.onClear,
  });

  @override
  Widget build(BuildContext context) {
    final count = Common.resultsCount(resultCount, singular);
    final compact = MediaQuery.sizeOf(context).width < 390;
    final button = OutlinedButton.icon(
      key: const ValueKey('directory-filters'),
      icon: const Icon(Icons.tune_rounded, size: 18),
      label: Text(
        filters.count == 0 ? 'Filters' : 'Filters (${filters.count})',
      ),
      onPressed: onOpen,
      style: OutlinedButton.styleFrom(
        padding: const EdgeInsets.symmetric(horizontal: 11, vertical: 8),
        minimumSize: const Size(0, 40),
      ),
    );
    final clear = IconButton(
      tooltip: 'Clear filters',
      icon: const Icon(Icons.filter_alt_off_outlined, size: 20),
      onPressed: onClear,
    );
    return Padding(
      padding: const EdgeInsets.only(right: 16),
      child: compact && filters.count > 0
          ? Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                count,
                Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    clear,
                    Flexible(child: button),
                  ],
                ),
              ],
            )
          : Row(
              children: [
                Expanded(child: count),
                if (filters.count > 0) clear,
                Flexible(flex: 0, child: button),
              ],
            ),
    );
  }
}

Future<DirectoryFilters?> showDirectoryFilters(
  BuildContext context, {
  required DirectoryFilters current,
  required String firstLabel,
  required String secondLabel,
  required List<String> firstOptions,
  required List<String> secondOptions,
}) {
  FocusScope.of(context).unfocus();
  return showModalBottomSheet<DirectoryFilters>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (context) => _FilterSheet(
      current: current,
      firstLabel: firstLabel,
      secondLabel: secondLabel,
      firstOptions: firstOptions,
      secondOptions: secondOptions,
    ),
  );
}

class _FilterSheet extends StatefulWidget {
  final DirectoryFilters current;
  final String firstLabel;
  final String secondLabel;
  final List<String> firstOptions;
  final List<String> secondOptions;

  const _FilterSheet({
    required this.current,
    required this.firstLabel,
    required this.secondLabel,
    required this.firstOptions,
    required this.secondOptions,
  });

  @override
  State<_FilterSheet> createState() => _FilterSheetState();
}

class _FilterSheetState extends State<_FilterSheet> {
  late String first = widget.current.first;
  late String second = widget.current.second;

  Widget _selector(
    String label,
    String value,
    List<String> options,
    ValueChanged<String> onChanged,
  ) {
    final choices = <String>['', ...options];
    if (!choices.contains(value)) choices.add(value);
    return InputDecorator(
      decoration: InputDecoration(
        labelText: label,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(12)),
        contentPadding: const EdgeInsets.symmetric(horizontal: 14, vertical: 4),
      ),
      child: DropdownButtonHideUnderline(
        child: DropdownButton<String>(
          key: ValueKey('filter-${_key(label)}'),
          value: value,
          isExpanded: true,
          menuMaxHeight: 340,
          items: [
            for (final choice in choices)
              DropdownMenuItem(
                value: choice,
                child: Text(
                  choice.isEmpty ? 'Any ${label.toLowerCase()}' : choice,
                  maxLines: 2,
                  overflow: TextOverflow.ellipsis,
                ),
              ),
          ],
          onChanged: (choice) {
            if (choice != null) onChanged(choice);
          },
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    top: false,
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              const Expanded(
                child: Text('Refine results', style: Common.heading),
              ),
              IconButton(
                tooltip: 'Close filters',
                onPressed: () => Navigator.pop(context),
                icon: const Icon(Icons.close),
              ),
            ],
          ),
          const Text(
            'Choose one or both filters to narrow the directory.',
            style: Common.body,
          ),
          const SizedBox(height: 20),
          _selector(
            widget.firstLabel,
            first,
            widget.firstOptions,
            (value) => setState(() => first = value),
          ),
          const SizedBox(height: 12),
          _selector(
            widget.secondLabel,
            second,
            widget.secondOptions,
            (value) => setState(() => second = value),
          ),
          const SizedBox(height: 20),
          IntrinsicHeight(
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: ElevatedButton(
                    style: Common.getWizardButtonStyle().copyWith(
                      padding: const WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                      ),
                    ),
                    onPressed: () => setState(() {
                      first = '';
                      second = '';
                    }),
                    child: Text(
                      'Reset filters',
                      style: Common.getWizardButtonTextStyle(),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: ElevatedButton(
                    style: Common.getWizardSubmitButtonStyle().copyWith(
                      padding: const WidgetStatePropertyAll(
                        EdgeInsets.symmetric(horizontal: 8, vertical: 14),
                      ),
                    ),
                    onPressed: () => Navigator.pop(
                      context,
                      DirectoryFilters(first: first, second: second),
                    ),
                    child: Text(
                      'Apply filters',
                      style: Common.getWizardSubmitButtonTextStyle(),
                      textAlign: TextAlign.center,
                    ),
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    ),
  );
}
