/// Which experience the shell locked onto for this install.
enum RouteMode {
  /// Returning user, gray/WebView mode was previously chosen.
  portal,

  /// Returning user, native game mode was locked in.
  arcade,

  /// First launch — no decision yet.
  unset;

  static RouteMode decode(String? raw) {
    switch (raw) {
      case 'portal':
        return RouteMode.portal;
      case 'arcade':
        return RouteMode.arcade;
      default:
        return RouteMode.unset;
    }
  }

  String encode() => name;
}
