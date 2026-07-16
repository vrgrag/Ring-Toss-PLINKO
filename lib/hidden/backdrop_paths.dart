/// Centralised asset paths for the hidden gray-flow backdrops. Ring Toss
/// uses a project-specific folder segment so the on-disk layout is
/// distinct from every other gray-flow build in the ecosystem.
class BackdropPaths {
  BackdropPaths._();

  static const String _pack = 'assets/ring_neon_backdrop_pack';

  static const String verticalLoading =
      '$_pack/Vertical_Loading_Screen.webp';
  static const String horizontalLoading =
      '$_pack/Horizontal_Loading_Screen.webp';

  static const String verticalNoWifi =
      '$_pack/Vertical_Nowifi_Screen.webp';
  static const String horizontalNoWifi =
      '$_pack/Horizontal_Nowifi_Screen.webp';

  static const String verticalNotify =
      '$_pack/Vertical_Notifications_Screen.webp';
  static const String horizontalNotify =
      '$_pack/Horizontal_Notifications_Screen.webp';

  static const List<String> preloadOnBoot = <String>[
    verticalLoading,
    horizontalLoading,
    verticalNoWifi,
    horizontalNoWifi,
    verticalNotify,
    horizontalNotify,
  ];
}
