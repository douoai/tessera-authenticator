import 'package:drift/drift.dart';
import 'package:drift_flutter/drift_flutter.dart';

import 'app_database.dart';

/// Opens the production database in the app's private support directory.
///
/// Android backup and device transfer are disabled in the manifest, so this
/// file never leaves the device through the OS backup pipeline.
AppDatabase openAppDatabase() {
  final QueryExecutor executor = driftDatabase(name: 'tessera');
  return AppDatabase(executor);
}
