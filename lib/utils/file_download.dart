// Picks the right implementation at build time:
//  - browsers (dart.library.js_interop) -> file_download_web.dart
//  - phones and desktop                 -> file_download_stub.dart (never called)
export 'file_download_stub.dart'
    if (dart.library.js_interop) 'file_download_web.dart';
