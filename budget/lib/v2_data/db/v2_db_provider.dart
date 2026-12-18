import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../database/tables.dart';

/// Shared Riverpod provider for the local Drift `FinanceDatabase`.
/// Overridden in `main.dart` and unit/widget tests.
final v2DatabaseProvider = Provider<FinanceDatabase?>((ref) => null);
