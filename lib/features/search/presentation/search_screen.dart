import 'dart:async';

import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../../core/navigation/app_navigation.dart';
import '../../../core/router/routes.dart';
import '../../../core/theme/app_spacing.dart';
import '../../../core/utils/app_date.dart';
import '../../../core/utils/formatters.dart';
import '../../../domain/search.dart';
import '../../../shared/widgets/app_page.dart';
import '../../../shared/widgets/app_widgets.dart';
import '../../../shared/widgets/glass_card.dart';
import '../../../shared/widgets/state_views.dart';
import '../application/search_providers.dart';

/// Global search over everything the user has written: tasks, subtasks,
/// journal entries, habits, long-term goals and milestones.
class SearchScreen extends ConsumerStatefulWidget {
  const SearchScreen({super.key});

  @override
  ConsumerState<SearchScreen> createState() => _SearchScreenState();
}

class _SearchScreenState extends ConsumerState<SearchScreen> {
  static const Duration _debounce = Duration(milliseconds: 250);

  final TextEditingController _controller = TextEditingController();
  final FocusNode _focusNode = FocusNode();
  Timer? _timer;
  String _query = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) _focusNode.requestFocus();
    });
  }

  @override
  void dispose() {
    _timer?.cancel();
    _controller.dispose();
    _focusNode.dispose();
    super.dispose();
  }

  void _onChanged(String value) {
    _timer?.cancel();
    _timer = Timer(_debounce, () {
      if (!mounted) return;
      setState(() => _query = value.trim());
    });
  }

  void _clear() {
    _timer?.cancel();
    _controller.clear();
    setState(() => _query = '');
    _focusNode.requestFocus();
  }

  @override
  Widget build(BuildContext context) {
    final results = _query.isEmpty
        ? null
        : ref.watch(searchResultsProvider(_query));

    return AppPage(
      title: 'Search',
      subtitle: 'Tasks, journal, habits, goals and milestones',
      onBack: () => Navigator.of(context).maybePop(),
      actions: [
        if (_query.isNotEmpty)
          IconButton(
            tooltip: 'Clear search',
            onPressed: _clear,
            icon: const Icon(Icons.close_rounded),
          ),
      ],
      child: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(
              AppSpacing.lg,
              0,
              AppSpacing.lg,
              AppSpacing.md,
            ),
            child: TextField(
              controller: _controller,
              focusNode: _focusNode,
              textInputAction: TextInputAction.search,
              onChanged: _onChanged,
              onSubmitted: (value) {
                _timer?.cancel();
                setState(() => _query = value.trim());
              },
              decoration: InputDecoration(
                hintText: 'Search your notes and plans',
                prefixIcon: const Icon(Icons.search_rounded),
                suffixIcon: _controller.text.isEmpty
                    ? null
                    : IconButton(
                        tooltip: 'Clear',
                        onPressed: _clear,
                        icon: const Icon(Icons.close_rounded),
                      ),
                filled: true,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(AppSpacing.radiusLg),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
          Expanded(
            child: results == null
                ? const EmptyView(
                    icon: Icons.search_rounded,
                    title: 'Search everything',
                    message:
                        'Look through task titles and notes, subtasks, every '
                        'journal field, habits, goals and milestones. All '
                        'searches stay on this device.',
                  )
                : results.when(
                    loading: () =>
                        const LoadingView(label: 'Searching your records'),
                    error: (error, _) => ErrorView(
                      message: error.toString(),
                      onRetry: () => ref.invalidate(
                        searchResultsProvider(_query),
                      ),
                    ),
                    data: (data) => data.isEmpty
                        ? EmptyView(
                            icon: Icons.search_off_rounded,
                            title: 'No matches for "${data.query}"',
                            message:
                                'Try a shorter word, or check a different '
                                'spelling.',
                          )
                        : _ResultsList(results: data),
                  ),
          ),
        ],
      ),
    );
  }
}

class _ResultsList extends StatelessWidget {
  const _ResultsList({required this.results});

  final SearchResults results;

  @override
  Widget build(BuildContext context) {
    final groups = results.grouped;
    final entries = groups.entries.toList();
    return ListView(
      padding: const EdgeInsets.fromLTRB(
        AppSpacing.lg,
        0,
        AppSpacing.lg,
        AppSpacing.xxl,
      ),
      children: [
        Text(
          '${results.total} result${results.total == 1 ? '' : 's'}',
          style: Theme.of(context).textTheme.bodySmall,
        ),
        const SizedBox(height: AppSpacing.sm),
        for (final group in entries) ...[
          SectionHeader(
            group.key.label,
            padding: const EdgeInsets.only(
              top: AppSpacing.md,
              bottom: AppSpacing.sm,
            ),
          ),
          GlassCard(
            padding: EdgeInsets.zero,
            child: Column(
              children: [
                for (var index = 0; index < group.value.length; index++) ...[
                  _HitTile(hit: group.value[index]),
                  if (index < group.value.length - 1)
                    const Divider(height: 1),
                ],
              ],
            ),
          ),
        ],
      ],
    );
  }
}

class _HitTile extends StatelessWidget {
  const _HitTile({required this.hit});

  final SearchHit hit;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final icon = switch (hit.category) {
      SearchCategory.task => Icons.checklist_rounded,
      SearchCategory.subtask => Icons.subdirectory_arrow_right_rounded,
      SearchCategory.journal => Icons.menu_book_rounded,
      SearchCategory.habit => Icons.repeat_rounded,
      SearchCategory.goal => Icons.flag_rounded,
      SearchCategory.milestone => Icons.emoji_flags_rounded,
    };
    final detail = [
      if (hit.context.isNotEmpty) hit.context,
      if (hit.date != null)
        hit.category == SearchCategory.journal
            ? Formatters.dayMonthYear(hit.date!)
            : Formatters.dayMonth(hit.date!),
      if (hit.snippet.isNotEmpty) hit.snippet,
    ].join(' · ');

    return ListTile(
      contentPadding: const EdgeInsets.symmetric(
        horizontal: AppSpacing.md,
        vertical: AppSpacing.xs,
      ),
      leading: Icon(icon, color: theme.colorScheme.primary),
      title: Text(
        hit.title,
        maxLines: 1,
        overflow: TextOverflow.ellipsis,
      ),
      subtitle: detail.isEmpty
          ? null
          : Text(
              detail,
              maxLines: 2,
              overflow: TextOverflow.ellipsis,
              style: theme.textTheme.bodySmall,
            ),
      trailing: const Icon(Icons.chevron_right_rounded),
      onTap: () => _open(context),
    );
  }

  void _open(BuildContext context) {
    switch (hit.category) {
      case SearchCategory.task:
        AppNavigation.push(context, Routes.taskDetail(hit.id));
      case SearchCategory.subtask:
        AppNavigation.push(
          context,
          Routes.taskDetail(hit.parentId ?? hit.id),
        );
      case SearchCategory.journal:
        AppNavigation.push(
          context,
          Routes.journalEntry(hit.date ?? AppDate.today()),
        );
      case SearchCategory.habit:
        AppNavigation.push(context, Routes.habitDetail(hit.id));
      case SearchCategory.goal:
        AppNavigation.push(context, Routes.goalDetail(hit.id));
      case SearchCategory.milestone:
        if (hit.parentId != null) {
          AppNavigation.push(context, Routes.goalDetail(hit.parentId!));
        }
    }
  }
}
