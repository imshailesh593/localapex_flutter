import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';
import 'package:qr_flutter/qr_flutter.dart';
import 'package:share_plus/share_plus.dart';

import '../theme/app_theme.dart';
import 'neu_widgets.dart';

// The public site the funnel actually lives on. Not built from the API base
// URL: that points at /api/v1 on a host that can differ in local dev, while
// this link is meant for a real customer's phone and must always be the
// production site, matching the fallback the web dashboard itself uses.
const _reviewFunnelOrigin = 'https://localapex.mavericinfotech.in';

Future<void> showReviewLinkSheet(
  BuildContext context, {
  required String slug,
  required String storeName,
}) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    backgroundColor: Colors.transparent,
    builder: (_) => ReviewLinkSheet(slug: slug, storeName: storeName),
  );
}

/// The QR code and link customers use to leave a Google review, with copy
/// and share actions - the same review funnel the Locations page on the web
/// dashboard has had a QR and copy-link button for, just never reachable
/// from the app at all.
class ReviewLinkSheet extends StatefulWidget {
  final String slug;
  final String storeName;
  const ReviewLinkSheet({
    super.key,
    required this.slug,
    required this.storeName,
  });

  @override
  State<ReviewLinkSheet> createState() => _ReviewLinkSheetState();
}

class _ReviewLinkSheetState extends State<ReviewLinkSheet> {
  final _qrKey = GlobalKey();
  bool _copied = false;
  bool _sharingQr = false;

  String get _url => '$_reviewFunnelOrigin/r/${widget.slug}';

  void _toast(String msg) {
    if (!mounted) return;
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg)));
  }

  Future<void> _copyLink() async {
    try {
      await Clipboard.setData(ClipboardData(text: _url));
    } catch (_) {
      _toast('Could not copy the link.');
      return;
    }
    if (!mounted) return;
    setState(() => _copied = true);
    Future.delayed(const Duration(seconds: 2), () {
      if (mounted) setState(() => _copied = false);
    });
  }

  Future<void> _shareLink() async {
    try {
      await Share.share(
        'Leave us a review: $_url',
        subject: '${widget.storeName} — review link',
      );
    } catch (_) {
      _toast('Could not open the share sheet.');
    }
  }

  /// Renders the on-screen QR into a PNG and hands it to the native share
  /// sheet, whose own "Save Image" is the closest mobile equivalent of the
  /// web's direct file download - there is no bare filesystem download on
  /// either platform without picking a destination the user controls anyway.
  Future<void> _shareQr() async {
    setState(() => _sharingQr = true);
    try {
      final boundary =
          _qrKey.currentContext?.findRenderObject() as RenderRepaintBoundary?;
      if (boundary == null) {
        _toast('Could not prepare the QR image. Try again.');
        return;
      }
      final image = await boundary.toImage(pixelRatio: 3);
      final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
      if (bytes == null) {
        _toast('Could not prepare the QR image. Try again.');
        return;
      }

      final dir = await getTemporaryDirectory();
      final file = File('${dir.path}/review-qr-${widget.slug}.png');
      await file.writeAsBytes(
        bytes.buffer.asUint8List(bytes.offsetInBytes, bytes.lengthInBytes),
      );

      await Share.shareXFiles([
        XFile(file.path),
      ], text: '${widget.storeName} — scan to leave a review');
    } catch (_) {
      _toast('Could not share the QR image.');
    } finally {
      if (mounted) setState(() => _sharingQr = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    return Padding(
      padding: EdgeInsets.only(
        bottom: MediaQuery.of(context).viewInsets.bottom,
      ),
      child: Container(
        decoration: const BoxDecoration(
          color: AppColors.base,
          borderRadius: BorderRadius.vertical(top: Radius.circular(24)),
        ),
        padding: const EdgeInsets.fromLTRB(20, 16, 20, 28),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Center(
              child: Container(
                width: 36,
                height: 4,
                decoration: BoxDecoration(
                  color: AppColors.border,
                  borderRadius: BorderRadius.circular(2),
                ),
              ),
            ),
            const SizedBox(height: 16),
            const Text(
              'Review link',
              style: TextStyle(
                fontSize: 17,
                fontWeight: FontWeight.w800,
                color: AppColors.textDark,
              ),
            ),
            const SizedBox(height: 4),
            const Text(
              'Print the QR at your counter, or send the link directly.',
              style: TextStyle(
                fontSize: 12.5,
                color: AppColors.textMuted,
                fontWeight: FontWeight.w500,
              ),
            ),
            const SizedBox(height: 20),

            Center(
              child: RepaintBoundary(
                key: _qrKey,
                child: Container(
                  padding: const EdgeInsets.all(20),
                  decoration: BoxDecoration(
                    gradient: const LinearGradient(
                      begin: Alignment.topLeft,
                      end: Alignment.bottomRight,
                      colors: [AppColors.accentLight, AppColors.accentDark],
                    ),
                    borderRadius: BorderRadius.circular(20),
                  ),
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      Container(
                        padding: const EdgeInsets.all(14),
                        decoration: BoxDecoration(
                          color: Colors.white,
                          borderRadius: BorderRadius.circular(14),
                        ),
                        child: QrImageView(
                          data: _url,
                          size: 200,
                          errorCorrectionLevel: QrErrorCorrectLevel.H,
                          padding: EdgeInsets.zero,
                        ),
                      ),
                      const SizedBox(height: 12),
                      Text(
                        widget.storeName,
                        textAlign: TextAlign.center,
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontSize: 13,
                          fontWeight: FontWeight.w800,
                          color: Colors.white,
                        ),
                      ),
                      const SizedBox(height: 2),
                      const Text(
                        'SCAN · RATE · REVIEW',
                        style: TextStyle(
                          fontSize: 9,
                          fontWeight: FontWeight.w700,
                          color: Colors.white70,
                          letterSpacing: 1.2,
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
            const SizedBox(height: 16),

            NeuInset(
              child: Row(
                children: [
                  Expanded(
                    child: Text(
                      _url,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: const TextStyle(
                        fontSize: 12,
                        fontWeight: FontWeight.w600,
                        color: AppColors.textMuted,
                      ),
                    ),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),

            Row(
              children: [
                Expanded(
                  child: NeuButtonSecondary(
                    label: _copied ? 'Copied' : 'Copy link',
                    onTap: _copyLink,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: NeuButton(label: 'Share link', onTap: _shareLink),
                ),
              ],
            ),
            const SizedBox(height: 10),
            NeuButtonSecondary(
              label: _sharingQr ? 'Preparing…' : 'Share / save QR image',
              onTap: _sharingQr ? null : _shareQr,
            ),
          ],
        ),
      ),
    );
  }
}
