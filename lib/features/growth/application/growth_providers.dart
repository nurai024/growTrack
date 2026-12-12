import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers/di_providers.dart';
import '../../../data/repositories/growth_repository.dart';
import '../../../domain/growth.dart';

/// Real-data timeline. Auto-dispose keeps the query cheap and refreshes when
/// the user returns to the tab after adding or completing records.
final growthTimelineProvider = FutureProvider.autoDispose<GrowthTimeline>((
  ref,
) {
  return GrowthRepository(ref.watch(databaseProvider)).load();
});
