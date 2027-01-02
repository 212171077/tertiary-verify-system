import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';

import '../model/institution.dart';
import 'common.dart';

/// A portable snapshot of public directory information, not a certificate.
/// Retrieval time must come from a successful directory request or its cache.
class VerificationSnapshot {
  VerificationSnapshot({
    required this.institution,
    required this.checkedAt,
    required this.isCached,
  });

  final Institution institution;
  final DateTime? checkedAt;
  final bool isCached;

  static String valueOrUnavailable(String value) =>
      value.trim().isEmpty ? 'Not available' : value.trim();

  String get statusLabel {
    final normalized = institution.status.trim().toUpperCase().replaceAll(
      RegExp(r'[-_]'),
      ' ',
    );
    return switch (normalized) {
      'APPROVED' => 'Approved',
      'PROV APPROVED' ||
      'PROVISIONAL APPROVED' ||
      'PROVISIONALLY APPROVED' => 'Provisionally approved',
      _ => valueOrUnavailable(institution.status),
    };
  }

  bool get approved => statusLabel == 'Approved';
  bool get provisional => statusLabel == 'Provisionally approved';

  String get checkedLabel {
    final date = checkedAt?.toUtc();
    if (date == null) return 'Retrieval time unavailable';
    String two(int n) => n.toString().padLeft(2, '0');
    return '${date.year}-${two(date.month)}-${two(date.day)} '
        '${two(date.hour)}:${two(date.minute)} UTC';
  }

  String get sourceLabel => isCached || checkedAt == null
      ? 'Stored directory record. Status may have changed.'
      : 'Directory record retrieved at the time shown.';

  String get disclaimer =>
      'This is a directory snapshot, not an accreditation certificate. '
      'Check the current status in Tertiary Verify before applying.';

  String get summary => [
    'Tertiary Verify | Institution verification snapshot',
    valueOrUnavailable(institution.name),
    if (institution.knownAs.trim().isNotEmpty &&
        institution.knownAs.trim().toLowerCase() !=
            institution.name.trim().toLowerCase())
      'Known as: ${institution.knownAs.trim()}',
    'Accreditation status: $statusLabel',
    'Accreditation number: ${valueOrUnavailable(institution.accreditedNumber)}',
    'Valid from: ${valueOrUnavailable(institution.accreditedStartDate)}',
    'Valid until: ${valueOrUnavailable(institution.accreditedEndDate)}',
    'Directory checked: $checkedLabel',
    sourceLabel,
    disclaimer,
  ].join('\n');
}

/// Public for widget tests and screenshot galleries.
class VerificationCard extends StatelessWidget {
  const VerificationCard({super.key, required this.snapshot});

  final VerificationSnapshot snapshot;

  @override
  Widget build(BuildContext context) {
    final item = snapshot.institution;
    final color = snapshot.approved
        ? Common.primaryColor
        : snapshot.provisional
        ? const Color(0xFF805400)
        : Common.grey;
    return Container(
      width: double.infinity,
      decoration: BoxDecoration(
        color: Colors.white,
        borderRadius: BorderRadius.circular(16),
        border: Border.all(color: Common.dividerGreyColor),
      ),
      clipBehavior: Clip.antiAlias,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        mainAxisSize: MainAxisSize.min,
        children: [
          Container(
            color: Common.deepGreen,
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Row(
                  children: [
                    Icon(Icons.school_outlined, color: Colors.white, size: 24),
                    SizedBox(width: 8),
                    Expanded(
                      child: Text(
                        'TERTIARY VERIFY',
                        style: TextStyle(
                          color: Colors.white,
                          fontSize: 13,
                          fontWeight: FontWeight.w700,
                          letterSpacing: 1,
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 14),
                const Text(
                  'INSTITUTION VERIFICATION SNAPSHOT',
                  style: TextStyle(
                    fontSize: 10,
                    color: Color(0xFFD5E9DF),
                    letterSpacing: .4,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                const SizedBox(height: 6),
                Text(
                  VerificationSnapshot.valueOrUnavailable(item.name),
                  style: const TextStyle(
                    color: Colors.white,
                    fontSize: 22,
                    height: 1.25,
                    fontWeight: FontWeight.w700,
                  ),
                ),
                if (item.knownAs.trim().isNotEmpty &&
                    item.knownAs.trim().toLowerCase() !=
                        item.name.trim().toLowerCase()) ...[
                  const SizedBox(height: 5),
                  Text(
                    item.knownAs.trim(),
                    style: const TextStyle(
                      fontSize: 12,
                      color: Color(0xFFD5E9DF),
                      height: 1.4,
                    ),
                  ),
                ],
              ],
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                const Text('Accreditation status', style: Common.label),
                const SizedBox(height: 6),
                Container(
                  padding: const EdgeInsets.all(12),
                  decoration: BoxDecoration(
                    color: snapshot.approved
                        ? Common.paleGreen
                        : snapshot.provisional
                        ? const Color(0xFFFFF1D5)
                        : Common.background,
                    borderRadius: BorderRadius.circular(10),
                  ),
                  child: Row(
                    children: [
                      Icon(
                        snapshot.approved
                            ? Icons.verified_outlined
                            : Icons.info_outline,
                        color: color,
                      ),
                      const SizedBox(width: 8),
                      Expanded(
                        child: Text(
                          snapshot.statusLabel,
                          style: TextStyle(
                            fontSize: 16,
                            color: color,
                            fontWeight: FontWeight.w700,
                          ),
                        ),
                      ),
                    ],
                  ),
                ),
                const SizedBox(height: 14),
                _field('Accreditation number', item.accreditedNumber),
                const SizedBox(height: 12),
                LayoutBuilder(
                  builder: (context, constraints) {
                    final from = _field('Valid from', item.accreditedStartDate);
                    final until = _field('Valid until', item.accreditedEndDate);
                    return constraints.maxWidth < 260 ||
                            MediaQuery.textScalerOf(context).scale(1) > 1.25
                        ? Column(
                            crossAxisAlignment: CrossAxisAlignment.stretch,
                            children: [from, const SizedBox(height: 10), until],
                          )
                        : Row(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Expanded(child: from),
                              const SizedBox(width: 10),
                              Expanded(child: until),
                            ],
                          );
                  },
                ),
                const Divider(height: 24),
                _field('Directory checked', snapshot.checkedLabel),
                const SizedBox(height: 8),
                Text(
                  snapshot.sourceLabel,
                  style: TextStyle(
                    fontSize: 12,
                    height: 1.4,
                    color: snapshot.isCached || snapshot.checkedAt == null
                        ? const Color(0xFF805400)
                        : Common.grey,
                    fontWeight: FontWeight.w600,
                  ),
                ),
                const SizedBox(height: 12),
                Text(
                  snapshot.disclaimer,
                  style: const TextStyle(
                    color: Common.grey,
                    fontSize: 11,
                    height: 1.5,
                  ),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }

  Widget _field(String label, String value) => Column(
    crossAxisAlignment: CrossAxisAlignment.start,
    children: [
      Text(label, style: Common.label),
      const SizedBox(height: 3),
      Text(
        VerificationSnapshot.valueOrUnavailable(value),
        style: const TextStyle(
          color: Common.ink,
          fontSize: 14,
          fontWeight: FontWeight.w700,
          height: 1.35,
        ),
      ),
    ],
  );
}

class VerificationSharing {
  static const platform = MethodChannel('tertiary_verify/verification_share');

  static Future<void> shareImage(Uint8List png) =>
      platform.invokeMethod<void>('shareImage', {'png': png});

  static Future<void> open(
    BuildContext context, {
    required VerificationSnapshot snapshot,
  }) => showModalBottomSheet<void>(
    context: context,
    isScrollControlled: true,
    useSafeArea: true,
    showDragHandle: true,
    builder: (_) => VerificationShareSheet(snapshot: snapshot),
  );
}

class VerificationShareSheet extends StatefulWidget {
  const VerificationShareSheet({super.key, required this.snapshot});

  final VerificationSnapshot snapshot;

  @override
  State<VerificationShareSheet> createState() => _VerificationShareSheetState();
}

class _VerificationShareSheetState extends State<VerificationShareSheet> {
  final _cardKey = GlobalKey();
  bool _busy = false;
  String? _message;

  Future<void> _share() async {
    if (_busy) return;
    setState(() {
      _busy = true;
      _message = null;
    });
    try {
      await WidgetsBinding.instance.endOfFrame;
      if (!mounted) return;
      final boundary =
          _cardKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null || boundary.size.isEmpty) {
        throw StateError('Verification card is not rendered');
      }
      // Bound raster dimensions even for exceptionally large names or text scaling.
      final ratio = (2048 / boundary.size.longestSide)
          .clamp(0.01, 3)
          .toDouble();
      final image = await boundary.toImage(pixelRatio: ratio);
      Uint8List? png;
      try {
        png = (await image.toByteData(
          format: ui.ImageByteFormat.png,
        ))?.buffer.asUint8List();
      } finally {
        image.dispose();
      }
      if (png == null) throw StateError('Image encoding failed');
      if (!mounted) return;
      await VerificationSharing.shareImage(png);
    } catch (_) {
      if (mounted) {
        setState(
          () => _message =
              'Image sharing is unavailable. You can copy the verification details instead.',
        );
      }
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  Future<void> _copy() async {
    try {
      await Clipboard.setData(ClipboardData(text: widget.snapshot.summary));
      if (mounted) setState(() => _message = 'Verification details copied.');
    } catch (_) {
      if (mounted) {
        setState(
          () => _message = 'Unable to copy the details. Please try again.',
        );
      }
    }
  }

  @override
  Widget build(BuildContext context) => SafeArea(
    child: SingleChildScrollView(
      padding: const EdgeInsets.fromLTRB(20, 0, 20, 20),
      child: Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 440),
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            mainAxisSize: MainAxisSize.min,
            children: [
              const Text('Share verification details', style: Common.heading),
              const SizedBox(height: 5),
              const Text(
                'Share this card with WhatsApp or another app on your device.',
                style: Common.body,
              ),
              const SizedBox(height: 14),
              RepaintBoundary(
                key: _cardKey,
                child: VerificationCard(snapshot: widget.snapshot),
              ),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                key: const ValueKey('share-verification-image'),
                onPressed: _busy ? null : _share,
                icon: _busy
                    ? const SizedBox(
                        width: 18,
                        height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.share_outlined),
                label: Text(_busy ? 'Preparing image...' : 'Share image'),
              ),
              const SizedBox(height: 8),
              OutlinedButton.icon(
                onPressed: _busy ? null : _copy,
                icon: const Icon(Icons.copy_outlined),
                label: const Text('Copy details'),
              ),
              if (_message != null) ...[
                const SizedBox(height: 10),
                Semantics(
                  liveRegion: true,
                  child: Text(_message!, style: Common.body),
                ),
              ],
            ],
          ),
        ),
      ),
    ),
  );
}
