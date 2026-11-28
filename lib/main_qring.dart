import 'main.dart' as app;

// Explicit rollback target. Preserves the QRing backend and its original DB.
Future<void> main() => app.runPicnique(useRwfit: false);
