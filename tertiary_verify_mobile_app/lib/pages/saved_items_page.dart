import 'dart:async';
import 'package:flutter/material.dart';
import '../model/course_detail.dart';
import '../model/institution.dart';
import '../service/saved_items.dart';
import '../service/tertiary_verify_service.dart';
import 'common.dart';

class BookmarkButton extends StatefulWidget {
  const BookmarkButton({super.key, required this.item});
  factory BookmarkButton.institution(Institution institution) =>
      BookmarkButton(item: SavedItem.institution(institution));
  factory BookmarkButton.course(CourseDetail course) =>
      BookmarkButton(item: SavedItem.course(course));
  final SavedItem item;

  @override
  State<BookmarkButton> createState() => _BookmarkButtonState();
}

class _BookmarkButtonState extends State<BookmarkButton> {
  final store = SavedItemsStore.instance;
  @override
  void initState() {
    super.initState();
    unawaited(store.load());
  }

  @override
  Widget build(BuildContext context) => ListenableBuilder(
    listenable: store,
    builder: (context, _) {
      final saved = store.contains(widget.item);
      return IconButton(
        tooltip: saved ? 'Remove from saved' : 'Save ${widget.item.kind}',
        // Align the visible glyph with the content edge without reducing
        // the accessible 48×48 touch target.
        style: IconButton.styleFrom(
          minimumSize: const Size(48, 48),
          padding: EdgeInsets.zero,
          alignment: Alignment.centerRight,
        ),
        color: Common.primaryColor,
        icon: Icon(
          saved ? Icons.bookmark_rounded : Icons.bookmark_border_rounded,
        ),
        onPressed: !store.ready || store.busy
            ? null
            : () async {
                final ok = await store.toggle(widget.item);
                if (!context.mounted || ok) return;
                ScaffoldMessenger.of(context).showSnackBar(
                  const SnackBar(
                    content: Text(
                      'Unable to save. Check device storage or remove an older bookmark.',
                    ),
                  ),
                );
              },
      );
    },
  );
}

class SavedItemsPage extends StatefulWidget {
  const SavedItemsPage({super.key});

  @override
  State<SavedItemsPage> createState() => _SavedItemsPageState();
}

class _SavedItemsPageState extends State<SavedItemsPage> {
  final store = SavedItemsStore.instance;
  String? _opening;
  String _kind = 'institution';

  @override
  void initState() {
    super.initState();
    unawaited(store.load());
  }

  Future<void> _open(SavedItem item) async {
    if (_opening != null) return;
    if (item.kind == 'course') {
      await Navigator.pushNamed(context, 'search_course', arguments: item);
      return;
    }
    setState(() => _opening = item.key);
    try {
      final snapshot = await TertiaryVerifyService.loadAccreditedInstitutions();
      final matches = snapshot.items.where(
        (entry) => entry.id == item.institutionId,
      );
      if (!mounted) return;
      if (matches.isEmpty) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Not in the available directory. Reconnect and check accreditation before applying.',
            ),
          ),
        );
      } else {
        await Navigator.pushNamed(
          context,
          'institution_details',
          arguments: matches.first,
        );
      }
    } catch (_) {
      if (mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(
            content: Text(
              'Directory unavailable. Connect to the internet to view this institution.',
            ),
          ),
        );
      }
    } finally {
      if (mounted) setState(() => _opening = null);
    }
  }

  Future<void> _clear() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Clear saved items?'),
        content: const Text(
          'This removes all saved institutions and courses from this device.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancel'),
          ),
          TextButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Clear'),
          ),
        ],
      ),
    );
    if (confirmed != true || !mounted) return;
    final ok = await store.clear();
    if (mounted && !ok) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Could not clear saved items. Try again.'),
        ),
      );
    }
  }

  Widget _categoryButton({
    required String kind,
    required String title,
    required IconData icon,
    required int count,
  }) {
    final selected = _kind == kind;
    return Semantics(
      selected: selected,
      child: OutlinedButton(
        style: OutlinedButton.styleFrom(
          backgroundColor: selected ? Common.paleGreen : Colors.white,
          side: BorderSide(
            color: selected ? Common.primaryColor : Common.dividerGreyColor,
            width: selected ? 1.5 : 1,
          ),
          minimumSize: const Size(0, 68),
          padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 10),
        ),
        onPressed: () => setState(() => _kind = kind),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            Icon(icon, size: 23),
            const SizedBox(height: 5),
            Text(
              '$title ($count)',
              textAlign: TextAlign.center,
              style: TextStyle(
                fontSize: 13,
                fontWeight: selected ? FontWeight.w700 : FontWeight.w600,
                color: Common.primaryColor,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _savedCard(SavedItem item) {
    final isInstitution = item.kind == 'institution';
    final isOpening = _opening == item.key;
    final metadata = [
      item.type,
      item.level,
    ].where((part) => part.trim().isNotEmpty).join(' • ');
    return Common.surface(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Common.iconBadge(
                isInstitution
                    ? Icons.account_balance_outlined
                    : Icons.school_outlined,
                size: 42,
              ),
              const SizedBox(width: 12),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      isInstitution ? 'INSTITUTION' : 'QUALIFICATION',
                      style: Common.label.copyWith(
                        fontSize: 11,
                        letterSpacing: .5,
                      ),
                    ),
                    const SizedBox(height: 3),
                    Text(
                      item.name,
                      style: const TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w700,
                        height: 1.35,
                        color: Common.ink,
                      ),
                    ),
                    if (!isInstitution && metadata.isNotEmpty) ...[
                      const SizedBox(height: 5),
                      Text(metadata, style: Common.label),
                    ],
                  ],
                ),
              ),
              BookmarkButton(item: item),
            ],
          ),
          const SizedBox(height: 12),
          OutlinedButton.icon(
            onPressed: _opening == null ? () => _open(item) : null,
            icon: isOpening
                ? const SizedBox(
                    width: 16,
                    height: 16,
                    child: CircularProgressIndicator(strokeWidth: 2),
                  )
                : const Icon(Icons.arrow_forward_rounded, size: 19),
            label: Text(
              isOpening
                  ? 'Opening...'
                  : isInstitution
                  ? 'View institution'
                  : 'View course',
            ),
          ),
        ],
      ),
    );
  }

  Widget _emptyState() => Common.surface(
    padding: const EdgeInsets.symmetric(vertical: 30, horizontal: 20),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.center,
      children: [
        Common.iconBadge(Icons.bookmark_add_outlined, size: 58),
        const SizedBox(height: 16),
        Text(
          'No saved ${_kind == 'institution' ? 'institutions' : 'courses'} yet',
          style: Common.heading.copyWith(fontSize: 18),
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 8),
        const Text(
          'Explore the directory and tap the bookmark icon to build your shortlist.',
          style: Common.body,
          textAlign: TextAlign.center,
        ),
        const SizedBox(height: 20),
        SizedBox(
          width: double.infinity,
          child: ElevatedButton.icon(
            style: Common.getButtonStyle(),
            onPressed: () => Navigator.pushNamed(
              context,
              _kind == 'institution' ? 'search_institution' : 'search_course',
            ),
            icon: const Icon(Icons.search_rounded, size: 19),
            label: const Text('Explore directory'),
          ),
        ),
      ],
    ),
  );

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: Common.buildAppBar(context),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final institutions = store.items
              .where((item) => item.kind == 'institution')
              .length;
          final courses = store.items
              .where((item) => item.kind == 'course')
              .length;
          final entries = store.items
              .where((item) => item.kind == _kind)
              .toList();
          return ListView(
            padding: const EdgeInsets.only(bottom: 16),
            children: [
              Common.buildFormCardHeader(
                'Saved items',
                'Keep all your favourite institutions and courses in one place.',
                'assets/images/how_can_we_help.png',
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(16, 12, 16, 6),
                child: Row(
                  crossAxisAlignment: CrossAxisAlignment.center,
                  children: [
                    Expanded(
                      child: _categoryButton(
                        kind: 'institution',
                        title: 'Institutions',
                        icon: Icons.account_balance_outlined,
                        count: institutions,
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: _categoryButton(
                        kind: 'course',
                        title: 'Courses',
                        icon: Icons.school_outlined,
                        count: courses,
                      ),
                    ),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 6, 20, 4),
                child: Wrap(
                  alignment: WrapAlignment.spaceBetween,
                  crossAxisAlignment: WrapCrossAlignment.center,
                  children: [
                    Text(
                      '${entries.length} saved ${_kind == 'institution' ? (entries.length == 1 ? 'institution' : 'institutions') : (entries.length == 1 ? 'course' : 'courses')}',
                      style: Common.heading.copyWith(fontSize: 17),
                    ),
                    if (store.items.isNotEmpty || store.unavailable)
                      TextButton.icon(
                        onPressed: store.busy ? null : _clear,
                        icon: const Icon(Icons.delete_sweep_outlined, size: 18),
                        label: const Text('Clear all'),
                      ),
                  ],
                ),
              ),
              if (!store.ready)
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                )
              else if (store.unavailable)
                Common.surface(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      const Text(
                        'Saved items are unavailable on this device.',
                        style: Common.body,
                      ),
                      const SizedBox(height: 12),
                      OutlinedButton.icon(
                        onPressed: store.reload,
                        icon: const Icon(Icons.refresh_rounded),
                        label: const Text('Try again'),
                      ),
                    ],
                  ),
                )
              else if (entries.isEmpty)
                _emptyState()
              else
                for (final item in entries) _savedCard(item),
              if (store.ready && !store.unavailable)
                Padding(
                  padding: const EdgeInsets.fromLTRB(20, 12, 20, 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      const Icon(
                        Icons.info_outline,
                        size: 18,
                        color: Common.grey,
                      ),
                      const SizedBox(width: 8),
                      const Expanded(
                        child: Text(
                          'Saved on this device. Always check the current accreditation before applying.',
                          style: Common.body,
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    ),
    bottomNavigationBar: Common.buildFooter,
  );
}
