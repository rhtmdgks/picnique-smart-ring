import 'package:flutter/foundation.dart'
    show defaultTargetPlatform, TargetPlatform, kIsWeb;
import '../../integrations/rwfit/ring_backend.dart';
import '../../core/enum/data_type.dart';
import '../../util/BLEUtil.dart';
import 'dart:async';

import 'package:flutter/widgets.dart';
import 'package:picnique_rosary_healthcare_smartring/core/data/tab_item.dart';
import 'package:picnique_rosary_healthcare_smartring/providers/ring.dart';
import '../../widgets/picnique_ui.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_data_refresh_notifier.dart';
import 'package:picnique_rosary_healthcare_smartring/services/health_live_metrics.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_background_sync.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_connection_coordinator.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_pending_import.dart';
import 'package:picnique_rosary_healthcare_smartring/services/ring_live_activity.dart';
import 'package:picnique_rosary_healthcare_smartring/widgets/bottom_nav_bar.dart';
import 'package:provider/provider.dart';

final mainRouteObserver = RouteObserver<PageRoute<dynamic>>();

class MainScreenLayout extends StatefulWidget {
  const MainScreenLayout({super.key, this.onSignOut});

  final Future<void> Function()? onSignOut;

  @override
  State<MainScreenLayout> createState() => _MainScreenLayoutState();
}

class _MainScreenLayoutState extends State<MainScreenLayout>
    with WidgetsBindingObserver, RouteAware {
  int currentIndex = 0;
  static const _healthcareIndex = 1;
  PageRoute<dynamic>? _route;
  RingSyncController? _sync;
  bool _rwfitWasBusy = false;
  int _historyRevision = 0;
  void _onRwfitChanged() {
    final session = RingBackend.rwfit;
    if (!mounted || session == null) return;
    final committed = session.historyRevision != _historyRevision;
    _historyRevision = session.historyRevision;
    if ((_rwfitWasBusy || committed) && !session.busy) {
      final refresh = context.read<HealthDataRefreshNotifier>();
      for (final type in DataType.values) {
        refresh.notifyChanged(type);
      }
    }
    _rwfitWasBusy = session.busy;
  }

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) => _startCoordinator());
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final route = ModalRoute.of(context);
    if (route is PageRoute<dynamic> && route != _route) {
      mainRouteObserver.unsubscribe(this);
      _route = route;
      mainRouteObserver.subscribe(this, route);
    }
  }

  @override
  void didPopNext() {
    if (currentIndex == _healthcareIndex) _requestHealthcareRefresh();
  }

  void _requestHealthcareRefresh() {
    scheduleMicrotask(() {
      if (mounted) _sync?.requestHealthcareEntryRefresh();
    });
  }

  Future<void> _startCoordinator() async {
    if (!mounted) return;
    if (RingBackend.isRwfit) {
      final session = RingBackend.rwfit!;
      _historyRevision = session.historyRevision;
      session.addListener(_onRwfitChanged);
      _sync = context.read<RingSyncController>();
      final state = WidgetsBinding.instance.lifecycleState;
      final foreground = state == null || state == AppLifecycleState.resumed;
      _sync!.setForeground(foreground);
      session.setForeground(foreground);
      unawaited(_loadCachedVitals());
      _sync!.requestStartupRefresh();
      return;
    }
    await RingConnectionCoordinator.instance.start(
      ring: context.read<Ring>(),
      liveActivity: context.read<RingLiveActivity>(),
      sync: context.read<RingSyncController>(),
      healthRefresh: context.read<HealthDataRefreshNotifier>(),
      liveMetrics: context.read<HealthLiveMetrics>(),
    );
  }

  Future<void> _loadCachedVitals() async {
    final metrics = context.read<HealthLiveMetrics>();
    try {
      final (heart, oxygen, stress) = await (
        BleRepository.recentHeartSamples(limit: 1),
        BleRepository.getLatestSpO2(),
        BleRepository.getLatestStress(),
      ).wait;
      if (mounted)
        metrics.hydrate(
          heartRate: heart.firstOrNull?.bpm,
          spo2: oxygen,
          stress: stress,
        );
    } catch (_) {
      // A later healthcare entry can retry loading cached values.
    }
  }

  @override
  void dispose() {
    mainRouteObserver.unsubscribe(this);
    WidgetsBinding.instance.removeObserver(this);
    RingBackend.rwfit?.removeListener(_onRwfitChanged);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    final foreground = state == AppLifecycleState.resumed;
    RingBackend.rwfit?.setForeground(foreground);
    _sync?.setForeground(foreground);
    if (state == AppLifecycleState.resumed && !RingBackend.isRwfit) {
      unawaited(
        RingPendingImport.importAll(
          refreshNotifier: context.read<HealthDataRefreshNotifier>(),
        ),
      );
    }
  }

  void onTapItem(int selectedIndex) {
    if (selectedIndex == currentIndex) return;
    setState(() {
      currentIndex = selectedIndex;
    });
    if (selectedIndex == _healthcareIndex) _requestHealthcareRefresh();
  }

  @override
  Widget build(BuildContext context) {
    final tab = tabItems[currentIndex];
    final glass = !kIsWeb && defaultTargetPlatform == TargetPlatform.iOS;
    return PicPage(
      floatingFooter: glass,
      header: PicHeading(
        tab.title,
        back: false,
        titleWeight: tab.title == '설정' ? FontWeight.w600 : FontWeight.w700,
        action: widget.onSignOut == null
            ? null
            : PicAction('로그아웃', onPressed: widget.onSignOut),
      ),
      body: tab.screen,
      footer: BottomNavBar(index: currentIndex, onTap: onTapItem, glass: glass),
    );
  }
}
