// Gene - Dec, 25, 2026: conditional crash report HTTPS transport (native dart:io vs web stub)
export 'crash_transport_io.dart'
    if (dart.library.js_interop) 'crash_transport_stub.dart';
