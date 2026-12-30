import 'generated/app_localizations.dart';

String localizeError(AppLocalizations l10n, String key) {
  return switch (key) {
    'unreachable' => l10n.unreachableTitle,
    'camera' => l10n.cameraBlockedTitle,
    'network' => l10n.networkAccessOff,
    'scanInvalid' => l10n.scanInvalid,
    _ => l10n.unreachableTitle,
  };
}
