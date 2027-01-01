/// What only a browser can do. On phones each of these does nothing.
library;

export 'browser_web.dart' if (dart.library.io) 'browser_none.dart';
