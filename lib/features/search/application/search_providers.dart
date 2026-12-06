import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../data/providers/di_providers.dart';
import '../../../domain/search.dart';

/// Results for one query. The screen debounces keystrokes so this provider is
/// only read for settled text, and auto-dispose keeps old queries from piling
/// up in memory.
final searchResultsProvider =
    FutureProvider.autoDispose.family<SearchResults, String>((ref, query) {
      return ref.watch(searchRepositoryProvider).search(query);
    });
