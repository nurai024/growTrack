import 'dart:convert';

import 'package:dio/dio.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../core/constants/app_constants.dart';
import '../../core/errors/app_exception.dart';
import '../api/quote_api.dart';
import '../api/models/quote_response.dart';

/// A motivational quote plus its cache status.
class DailyQuote {
  const DailyQuote({
    required this.text,
    required this.author,
    required this.fetchedAt,
    this.fromCache = false,
  });

  final String text;
  final String author;
  final DateTime fetchedAt;
  final bool fromCache;

  DailyQuote asCached() => DailyQuote(
        text: text,
        author: author,
        fetchedAt: fetchedAt,
        fromCache: true,
      );

  Map<String, dynamic> toJson() => {
        'text': text,
        'author': author,
        'fetchedAt': fetchedAt.toIso8601String(),
      };

  static DailyQuote? fromJson(Map<String, dynamic> json) {
    final text = json['text'];
    final author = json['author'];
    final fetchedAt = json['fetchedAt'];
    if (text is! String || author is! String || fetchedAt is! String) {
      return null;
    }
    final parsed = DateTime.tryParse(fetchedAt);
    if (parsed == null) return null;
    return DailyQuote(text: text, author: author, fetchedAt: parsed);
  }
}

/// Fetches a quote from the REST API and caches the last successful response in
/// SharedPreferences so the dashboard keeps working offline.
class QuoteRepository {
  QuoteRepository(this._api, this._prefs);

  final QuoteApi _api;
  final SharedPreferences _prefs;

  DailyQuote? cachedQuote() {
    final raw = _prefs.getString(AppConstants.prefCachedQuote);
    if (raw == null) return null;
    try {
      final decoded = jsonDecode(raw);
      if (decoded is Map<String, dynamic>) {
        return DailyQuote.fromJson(decoded)?.asCached();
      }
    } on FormatException {
      return null;
    }
    return null;
  }

  /// Returns fresh data when online. When the request fails but a cached quote
  /// exists, the cached quote is returned with [DailyQuote.fromCache] set.
  Future<DailyQuote> fetchQuote() async {
    try {
      final response = await _api.getRandomQuote();
      final quote = _fromResponse(response);
      await _prefs.setString(
        AppConstants.prefCachedQuote,
        jsonEncode(quote.toJson()),
      );
      return quote;
    } on DioException catch (error) {
      final cached = cachedQuote();
      if (cached != null) return cached;
      throw _mapError(error);
    }
  }

  DailyQuote _fromResponse(QuoteResponse response) {
    final text = response.quote.trim();
    if (text.isEmpty) {
      throw const AppException('The quote service returned an empty result.');
    }
    return DailyQuote(
      text: text,
      author: response.author.trim().isEmpty ? 'Unknown' : response.author.trim(),
      fetchedAt: DateTime.now(),
    );
  }

  AppException _mapError(DioException error) {
    return switch (error.type) {
      DioExceptionType.connectionError ||
      DioExceptionType.connectionTimeout ||
      DioExceptionType.receiveTimeout ||
      DioExceptionType.sendTimeout =>
        const NetworkException('Could not reach the quote service.'),
      DioExceptionType.badResponse => ServerException(
          'Quote service responded with ${error.response?.statusCode ?? 'an error'}.',
        ),
      _ => const ServerException('Could not load a quote right now.'),
    };
  }
}
