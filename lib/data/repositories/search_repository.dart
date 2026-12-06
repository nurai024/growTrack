import '../../domain/search.dart';
import '../database/daos/search_dao.dart';

class SearchRepository {
  SearchRepository(this._dao);

  final SearchDao _dao;

  /// Returns grouped-ready matches for [query]. An empty query returns nothing
  /// instead of every row.
  Future<SearchResults> search(String query) async {
    final trimmed = query.trim();
    if (trimmed.isEmpty) {
      return SearchResults(query: '', hits: const []);
    }
    return SearchResults(query: trimmed, hits: await _dao.search(trimmed));
  }
}
