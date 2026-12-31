// dart format width=120
// ignore_for_file: type=lint
// From the `feedback` repo (dart/). The same in every app, only edited there.

/// Such as Firefox 131 and Windows, from what a browser says about itself. More would only tell people apart.
(String browser, String system) readAgent(String agent) {
  String? version(String name) => RegExp('$name/(\\d+)').firstMatch(agent)?[1];
  // Edge, Opera and Samsung also call themselves Chrome, and Chrome calls itself Safari.
  const browsers = {
    'Edg': 'Edge',
    'EdgA': 'Edge',
    'EdgiOS': 'Edge',
    'OPR': 'Opera',
    'SamsungBrowser': 'Samsung Internet',
    'Firefox': 'Firefox',
    'FxiOS': 'Firefox',
    'CriOS': 'Chrome',
    'Chrome': 'Chrome',
  };
  var browser = 'Browser';
  for (final MapEntry(key: name, value: shown) in browsers.entries) {
    if (version(name) case final v?) {
      browser = '$shown $v';
      break;
    }
  }
  if (browser == 'Browser' && agent.contains('Safari/')) browser = 'Safari ${version('Version') ?? ''}'.trim();
  if (agent.contains('Home Assistant/')) browser = 'Home Assistant App, $browser';
  final system = switch (agent) {
    _ when agent.contains('Android') => 'Android',
    _ when agent.contains('iPhone') => 'iOS',
    _ when agent.contains('iPad') => 'iPadOS',
    _ when agent.contains('Windows') => 'Windows',
    _ when agent.contains('CrOS') => 'ChromeOS',
    // An iPad calls itself a Mac as well.
    _ when agent.contains('Macintosh') => 'macOS',
    _ when agent.contains('Linux') => 'Linux',
    _ => 'Web',
  };
  return (browser, system);
}
