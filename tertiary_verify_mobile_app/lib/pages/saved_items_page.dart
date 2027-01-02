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
        content: const Text('This removes your bookmarks from this device.'),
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

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: Common.buildAppBar(context),
    body: SafeArea(
      child: ListenableBuilder(
        listenable: store,
        builder: (context, _) {
          final entries = store.items
              .where((item) => item.kind == _kind)
              .toList();
          return ListView(
            padding: const EdgeInsets.all(16),
            children: [
              Row(
                children: [
                  Common.iconBadge(Icons.bookmarks_outlined, size: 48),
                  const SizedBox(width: 12),
                  const Expanded(
                    child: Text('Saved items', style: Common.heading),
                  ),
                  if (store.items.isNotEmpty || store.unavailable)
                    IconButton(
                      tooltip: 'Clear saved items',
                      onPressed: store.busy ? null : _clear,
                      icon: const Icon(Icons.delete_sweep_outlined),
                    ),
                ],
              ),
              const SizedBox(height: 8),
              const Text(
                'Your shortlist stays on this device. Open an entry to check the current directory; saved items are not proof of accreditation.',
              ),
              const SizedBox(height: 16),
              Wrap(
                spacing: 8,
                children: [
                  ChoiceChip(
                    label: Text(
                      'Institutions (${store.items.where((item) => item.kind == 'institution').length})',
                    ),
                    selected: _kind == 'institution',
                    onSelected: (_) => setState(() => _kind = 'institution'),
                  ),
                  ChoiceChip(
                    label: Text(
                      'Courses (${store.items.where((item) => item.kind == 'course').length})',
                    ),
                    selected: _kind == 'course',
                    onSelected: (_) => setState(() => _kind = 'course'),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              if (!store.ready)
                const Center(child: CircularProgressIndicator())
              else if (store.unavailable)
                Column(
                  children: [
                    const Text('Saved items are unavailable on this device.'),
                    TextButton(
                      onPressed: store.reload,
                      child: const Text('Try again'),
                    ),
                  ],
                )
              else if (entries.isEmpty)
                Card(
                  child: Padding(
                    padding: const EdgeInsets.all(24),
                    child: Column(
                      children: [
                        const Icon(
                          Icons.bookmark_border_rounded,
                          size: 42,
                          color: Common.grey,
                        ),
                        const SizedBox(height: 10),
                        Text(
                          'No saved ${_kind == 'institution' ? 'institutions' : 'courses'} yet',
                          style: Common.heading,
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 8),
                        const Text(
                          'Tap the bookmark icon next to an entry to add it here.',
                          textAlign: TextAlign.center,
                        ),
                        const SizedBox(height: 12),
                        OutlinedButton(
                          onPressed: () => Navigator.pushNamed(
                            context,
                            _kind == 'institution'
                                ? 'search_institution'
                                : 'search_course',
                          ),
                          child: const Text('Explore directory'),
                        ),
                      ],
                    ),
                  ),
                )
              else
                for (final item in entries)
                  Card(
                    child: ListTile(
                      leading: Icon(
                        item.kind == 'institution'
                            ? Icons.account_balance_outlined
                            : Icons.school_outlined,
                        color: Common.primaryColor,
                      ),
                      title: Text(
                        item.name,
                        style: const TextStyle(fontWeight: FontWeight.w700),
                      ),
                      subtitle: item.kind == 'course'
                          ? Text(
                              [
                                item.type,
                                item.level,
                              ].where((part) => part.isNotEmpty).join(' • '),
                            )
                          : const Text('View institution'),
                      onTap: _opening == null ? () => _open(item) : null,
                      trailing: _opening == item.key
                          ? const SizedBox(
                              width: 24,
                              height: 24,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : BookmarkButton(item: item),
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
