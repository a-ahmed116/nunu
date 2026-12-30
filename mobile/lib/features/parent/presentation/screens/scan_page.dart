import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:go_router/go_router.dart';
import 'package:mobile_scanner/mobile_scanner.dart';
import 'package:nunu_native/nunu_native.dart';

import '../../../../core/di/injection.dart';
import '../../../../core/permissions/app_permissions.dart';
import '../../../../core/widgets/camera_blocked_view.dart';
import '../../../session/domain/discovery_repository.dart';
import '../bloc/find_phone_bloc.dart';
import '../bloc/find_phone_event.dart';
import 'scan_view.dart';

class ScanPage extends StatefulWidget {
  const ScanPage({
    super.key,
    this.requestCamera = requestScanCamera,
    this.codes,
  });

  final Future<bool> Function() requestCamera;
  final Stream<String>? codes;

  @override
  State<ScanPage> createState() => _ScanPageState();
}

class _ScanPageState extends State<ScanPage> with WidgetsBindingObserver {
  final _scanner = MobileScannerController(autoStart: false);
  StreamSubscription<String>? _codes;
  var _allowed = false;
  var _refused = false;
  var _taken = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    unawaited(_open());
  }

  Future<void> _open() async {
    final allowed = await widget.requestCamera();
    if (!mounted) return;
    if (!allowed) {
      setState(() => _refused = true);
      return;
    }
    setState(() => _allowed = true);
    final codes = widget.codes;
    if (codes != null) {
      _codes = codes.listen(_onCode);
      return;
    }
    await _scanner.start();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    if (widget.codes != null || !_allowed || _taken) return;
    if (state == AppLifecycleState.resumed) {
      unawaited(_scanner.start());
      return;
    }
    if (state == AppLifecycleState.inactive ||
        state == AppLifecycleState.paused ||
        state == AppLifecycleState.hidden) {
      unawaited(_scanner.stop());
    }
  }

  void _onDetect(BarcodeCapture capture) {
    for (final barcode in capture.barcodes) {
      final raw = barcode.rawValue;
      if (raw != null) _onCode(raw);
    }
  }

  void _onCode(String raw) {
    if (_taken) return;
    final target = getIt<DiscoveryRepository>().parseQr(raw);
    if (target == null) return;
    _taken = true;
    context.read<FindPhoneBloc>().add(FindPhoneEvent.scanJoined(target: target));
    unawaited(_stopAndClose());
  }

  Future<void> _stopAndClose() async {
    await _codes?.cancel();
    _codes = null;
    if (widget.codes == null) {
      await _scanner.stop();
    }
    if (mounted) context.pop();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    unawaited(_codes?.cancel());
    unawaited(_scanner.dispose());
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    if (_refused) {
      return CameraBlockedView(
        kind: CameraBlockedKind.scan,
        onBack: () => context.pop(),
        onOpenSettings: () => getIt<NunuNative>().openAppSettings(),
        onRetry: () {
          setState(() => _refused = false);
          unawaited(_open());
        },
      );
    }
    return ScanView(
      onBack: () => context.pop(),
      preview: _allowed && widget.codes == null
          ? MobileScanner(
              controller: _scanner,
              onDetect: _onDetect,
              useAppLifecycleState: false,
            )
          : null,
    );
  }
}
