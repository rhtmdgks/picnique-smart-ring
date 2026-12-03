import 'package:flutter/widgets.dart';
import 'package:shadcn_flutter/shadcn_flutter.dart' as sh;
import '../integrations/apple_health/ring_apple_health_service.dart';
import '../integrations/apple_health/apple_health_copy.dart';
import '../l10n/picnique_locale.dart';
import '../widgets/picnique_ui.dart';

class AppleHealthScreen extends StatefulWidget {
  const AppleHealthScreen({
    super.key,
    this.service = const RingAppleHealthService(),
  });
  final RingAppleHealthService service;
  @override
  State<AppleHealthScreen> createState() => _AppleHealthScreenState();
}

class _AppleHealthScreenState extends State<AppleHealthScreen>
    with WidgetsBindingObserver {
  AppleHealthStatus? status;
  AppleHealthText? notice;
  bool busy = false;
  int revision = 0;
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    _refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (state == AppLifecycleState.resumed && !busy) _refresh();
  }

  Future<void> _refresh() async {
    final rev = ++revision;
    try {
      final result = await widget.service.status();
      if (mounted && rev == revision) {
        setState(() {
          status = result;
          notice = null;
        });
      }
    } catch (_) {
      if (mounted && rev == revision) {
        setState(() {
          status = null;
          notice = AppleHealthText.error;
        });
      }
    }
  }

  Future<void> _act(bool send) async {
    if (busy) return;
    revision++;
    setState(() {
      busy = true;
      notice = null;
    });
    try {
      if (send) {
        final result = await widget.service.exportLatest();
        notice = switch (result) {
          AppleHealthExport.synced => AppleHealthText.synced,
          AppleHealthExport.noSamples => AppleHealthText.empty,
          AppleHealthExport.noRing => AppleHealthText.noRing,
          AppleHealthExport.noPermission => AppleHealthText.noPermission,
        };
        status = await widget.service.status();
      } else {
        status = await widget.service.authorize();
      }
    } catch (_) {
      notice = AppleHealthText.error;
      try {
        status = await widget.service.status();
      } catch (_) {
        status = null;
      }
    } finally {
      if (mounted) setState(() => busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final copy =
        appleHealthCopy[PicniqueStrings.of(context).code] ??
        appleHealthCopy['en']!;
    String t(AppleHealthText key) => copy[key.index];
    final s = status;
    String permission(String code) => t(switch (code) {
      'authorized' => AppleHealthText.allowed,
      'denied' => AppleHealthText.denied,
      _ => AppleHealthText.unknown,
    });
    return PicPage(
      header: PicHeading(t(AppleHealthText.title)),
      body: ListView(
        padding: pageInsets,
        children: [
          PicPanel(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const PicIcon(sh.LucideIcons.heartPulse, size: 32),
                const SizedBox(height: 12),
                Text(
                  t(AppleHealthText.description),
                  style: bodyStyle.copyWith(color: inkColor),
                ),
                if (s?.available == true) ...[
                  const SizedBox(height: 16),
                  for (final item in [
                    (AppleHealthText.hr, s!.hr),
                    (AppleHealthText.oxygen, s.bo),
                  ])
                    Padding(
                      padding: const EdgeInsets.symmetric(vertical: 5),
                      child: Row(
                        children: [
                          Expanded(
                            child: Text(
                              t(item.$1),
                              style: bodyStyle.copyWith(color: inkColor),
                            ),
                          ),
                          const SizedBox(width: 8),
                          Flexible(
                            child: Text(
                              permission(item.$2),
                              style: detailStyle,
                              textAlign: TextAlign.end,
                            ),
                          ),
                        ],
                      ),
                    ),
                ],
              ],
            ),
          ),
          const SizedBox(height: 12),
          if (s?.available == true) ...[
            if (s!.hr == 'unknown' || s.bo == 'unknown')
              PicAction(
                t(AppleHealthText.connect),
                key: const Key('health-connect'),
                primary: true,
                centerContent: true,
                onPressed: busy ? null : () => _act(false),
              ),
            if (s.mayWrite)
              PicAction(
                t(AppleHealthText.export),
                key: const Key('health-export'),
                primary: true,
                centerContent: true,
                onPressed: busy ? null : () => _act(true),
              ),
            if (s.hr != 'unknown' || s.bo != 'unknown')
              Padding(
                padding: const EdgeInsets.symmetric(vertical: 12),
                child: Text(t(AppleHealthText.manage), style: detailStyle),
              ),
          ] else if (s != null)
            Text(t(AppleHealthText.unavailable), style: detailStyle),
          if (busy || (s == null && notice == null))
            const Center(child: sh.CircularProgressIndicator()),
          if (notice != null)
            Semantics(
              liveRegion: true,
              child: Text(
                t(notice!),
                style: bodyStyle.copyWith(color: inkColor),
              ),
            ),
          if (s == null && notice != null)
            PicAction(t(AppleHealthText.retry), onPressed: _refresh),
        ],
      ),
    );
  }
}
