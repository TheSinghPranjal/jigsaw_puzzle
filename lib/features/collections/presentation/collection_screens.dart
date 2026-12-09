import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';

import '../../../app/theme/app_theme.dart';
import '../../../core/database/app_database.dart';
import '../../../core/services/app_services.dart';
import '../../../core/widgets/common.dart';
import '../../../data/levels/level_catalog.dart';

class ExploreScreen extends ConsumerStatefulWidget {
  const ExploreScreen({super.key});
  @override
  ConsumerState<ExploreScreen> createState() => _ExploreScreenState();
}

class _ExploreScreenState extends ConsumerState<ExploreScreen> {
  String _query = '';
  String _filter = 'All';

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(visibleCatalogProvider);
    final progress = ref.watch(progressProvider).valueOrNull ?? const <int, ProgressRow>{};
    final unlocks = ref.watch(unlocksProvider);
    int doneIn(PuzzleCollection c) => catalog.levelsOf(c).where((l) => progress[l.id]?.completed ?? false).length;
    int totalIn(PuzzleCollection c) => catalog.levelsOf(c).length;
    bool lockedIn(PuzzleCollection c) => !catalog.levelsOf(c).any(unlocks.isPlayable);

    bool matches(PuzzleCollection c) {
      final done = doneIn(c);
      return switch (_filter) {
        'In progress' => done > 0 && done < totalIn(c),
        'Completed' => done == totalIn(c),
        'Locked' => lockedIn(c),
        _ => true,
      };
    }

    final q = _query.trim().toLowerCase();
    final results = q.isEmpty ? const <PuzzleLevel>[] : catalog.levels.where((l) => l.title.toLowerCase().contains(q) || '${l.id}' == q).take(30).toList();
    final shown = catalog.collections.where(matches).toList();

    return SafeArea(
      child: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 4),
            child: Row(children: [
              Expanded(child: Text('Explore', style: context.text.headlineSmall)),
              TextButton.icon(onPressed: () => context.go('/explore/map'), icon: const Icon(Icons.map_rounded, size: 18), label: const Text('Chapter map')),
            ]),
          ),
        ),
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
            child: TextField(
              onChanged: (v) => setState(() => _query = v),
              decoration: InputDecoration(hintText: 'Search puzzles or a level number', prefixIcon: const Icon(Icons.search_rounded), filled: true, fillColor: context.tokens.card, isDense: true, border: OutlineInputBorder(borderRadius: BorderRadius.circular(AppTokens.radiusM), borderSide: BorderSide.none)),
            ),
          ),
        ),
        if (q.isNotEmpty)
          SliverPadding(
            padding: const EdgeInsets.all(16),
            sliver: results.isEmpty
                ? SliverToBoxAdapter(child: Center(child: Text('No puzzles match "$_query"', style: context.text.bodySmall)))
                : SliverGrid.builder(gridDelegate: levelGridDelegate(context), itemCount: results.length, itemBuilder: (_, i) => LevelTile(results[i])),
          )
        else ...[
          SliverToBoxAdapter(
            child: SizedBox(
              height: 42,
              child: ListView(scrollDirection: Axis.horizontal, padding: const EdgeInsets.symmetric(horizontal: 16), children: [
                for (final f in const ['All', 'In progress', 'Completed', 'Locked'])
                  Padding(padding: const EdgeInsets.only(right: 6), child: ChoiceChip(label: Text(f), selected: _filter == f, showCheckmark: false, onSelected: (_) => setState(() => _filter = f))),
              ]),
            ),
          ),
          if (shown.isEmpty)
            SliverFillRemaining(hasScrollBody: false, child: Center(child: Text('Nothing here yet', style: context.text.bodySmall))),
          SliverPadding(
            padding: const EdgeInsets.fromLTRB(16, 10, 16, 20),
            sliver: SliverList.separated(
              itemCount: shown.length,
              separatorBuilder: (_, _) => const SizedBox(height: 14),
              itemBuilder: (_, i) => _CollectionCard(shown[i], done: doneIn(shown[i]), total: totalIn(shown[i]), locked: lockedIn(shown[i])),
            ),
          ),
        ],
      ]),
    );
  }
}

class _CollectionCard extends StatelessWidget {
  const _CollectionCard(this.c, {required this.done, required this.total, required this.locked});
  final PuzzleCollection c;
  final int done, total;
  final bool locked;

  @override
  Widget build(BuildContext context) => GestureDetector(
        key: ValueKey('collection-${c.id}'),
        onTap: () => context.go('/explore/collection/${c.id}'),
        child: AppCard(
          padding: const EdgeInsets.all(8),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            AspectRatio(
              aspectRatio: 16 / 9,
              child: Stack(fit: StackFit.expand, children: [
                Art(c.cover, dim: locked, cacheWidth: 720),
                if (locked) const Center(child: CircleAvatar(backgroundColor: Color(0xAA2A2438), child: Icon(Icons.lock_rounded, color: Colors.white))),
              ]),
            ),
            Padding(
              padding: const EdgeInsets.all(8),
              child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
                Row(children: [
                  if (c.orientation == LevelOrientation.portrait) ...[Icon(Icons.stay_current_portrait_rounded, size: 18, color: context.tokens.primary), const SizedBox(width: 4)],
                  Expanded(child: Text(c.title, style: context.text.titleLarge?.copyWith(fontSize: 18))),
                ]),
                const SizedBox(height: 3),
                Text(c.description, style: context.text.bodySmall),
                const SizedBox(height: 9),
                Row(children: [
                  Expanded(child: ProgressBar(value: total == 0 ? 0 : done / total)),
                  const SizedBox(width: 10),
                  Text('$done / $total · ${total == 0 ? 0 : (done * 100 / total).round()}%', style: context.text.labelSmall),
                ]),
              ]),
            ),
          ]),
        ),
      );
}

class CollectionScreen extends ConsumerWidget {
  const CollectionScreen({super.key, required this.id});
  final String id;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final catalog = ref.watch(catalogProvider);
    final c = catalog.collection(id);
    final levels = catalog.levelsOf(c);
    final progress = ref.watch(progressProvider).valueOrNull ?? const <int, ProgressRow>{};
    final done = levels.where((l) => progress[l.id]?.completed ?? false).length;
    final unlocks = ref.watch(unlocksProvider);
    final locked = levels.where((l) => !unlocks.isPlayable(l)).length;
    final chapters = <int, List<PuzzleLevel>>{};
    for (final l in levels) {
      (chapters[l.tier] ??= []).add(l);
    }
    return Scaffold(
      appBar: AppBar(title: Text(c.title, maxLines: 1, overflow: TextOverflow.ellipsis)),
      body: CustomScrollView(slivers: [
        SliverToBoxAdapter(
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
            child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
              AspectRatio(aspectRatio: 16 / 9, child: Art(c.cover, cacheWidth: 900)),
              const SizedBox(height: 10),
              Text(c.description, style: context.text.bodyMedium),
              const SizedBox(height: 10),
              ProgressBar(value: levels.isEmpty ? 0 : done / levels.length),
              const SizedBox(height: 5),
              Text('$done of ${levels.length} complete · $locked locked', style: context.text.bodySmall),
            ]),
          ),
        ),
        for (final ch in chapters.values) ...[
          SliverToBoxAdapter(
            child: Padding(
              padding: const EdgeInsets.fromLTRB(16, 14, 16, 8),
              child: Text('Chapter ${ch.first.tier} · ${ch.first.pieceCount} pieces', style: context.text.titleMedium),
            ),
          ),
          SliverPadding(
            padding: const EdgeInsets.symmetric(horizontal: 16),
            sliver: SliverGrid.builder(gridDelegate: levelGridDelegate(context), itemCount: ch.length, itemBuilder: (_, i) => LevelTile(ch[i])),
          ),
        ],
        const SliverToBoxAdapter(child: SizedBox(height: 24)),
      ]),
    );
  }
}

/// Every listed level by 10-level chapter, instead of one enormous map.
class ChapterMapScreen extends ConsumerStatefulWidget {
  const ChapterMapScreen({super.key});
  @override
  ConsumerState<ChapterMapScreen> createState() => _ChapterMapScreenState();
}

class _ChapterMapScreenState extends ConsumerState<ChapterMapScreen> {
  int? _tier;

  @override
  Widget build(BuildContext context) {
    final catalog = ref.watch(visibleCatalogProvider);
    final unlocks = ref.watch(unlocksProvider);
    final filter = ref.watch(settingsProvider).orientationFilter;
    final currentId = unlocks.current[filter == OrientationFilter.portrait ? LevelOrientation.portrait : LevelOrientation.landscape];
    final currentTier = currentId == null ? 1 : ref.watch(catalogProvider).level(currentId).tier;
    final tier = _tier ?? currentTier;
    final levels = catalog.levels.where((l) => l.tier == tier).toList();
    final openTiers = {for (final l in catalog.levels) if (unlocks.isPlayable(l)) l.tier};
    final t = context.tokens;
    return Scaffold(
      appBar: AppBar(title: const Text('Chapter map')),
      body: Column(children: [
        SizedBox(
          height: 74,
          child: ListView.builder(
            scrollDirection: Axis.horizontal,
            padding: const EdgeInsets.symmetric(horizontal: 12),
            controller: ScrollController(initialScrollOffset: ((tier - 3) * 64).clamp(0, 50.0 * 64).toDouble()),
            itemCount: 50,
            itemBuilder: (context, i) {
              final n = i + 1;
              final sel = n == tier;
              final open = openTiers.contains(n);
              return GestureDetector(
                onTap: () => setState(() => _tier = n),
                child: Container(
                  width: 58,
                  margin: const EdgeInsets.symmetric(horizontal: 3, vertical: 8),
                  decoration: BoxDecoration(color: sel ? t.primary : t.card, borderRadius: BorderRadius.circular(14), boxShadow: AppTokens.softShadow),
                  child: Column(mainAxisAlignment: MainAxisAlignment.center, children: [
                    open
                        ? Text('$n', style: context.text.titleMedium?.copyWith(color: sel ? Colors.white : t.text))
                        : Icon(Icons.lock_rounded, size: 16, color: sel ? Colors.white : t.textSecondary),
                    Text('${n * 10}p', style: context.text.labelSmall?.copyWith(color: sel ? Colors.white70 : t.textSecondary, fontSize: 10)),
                  ]),
                ),
              );
            },
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(16, 4, 16, 8),
          child: Align(alignment: Alignment.centerLeft, child: Text(levels.isEmpty ? 'No puzzles in chapter $tier yet' : '${levels.length} puzzles · ${levels.first.pieceCount} pieces · ${levels.first.difficulty}', style: context.text.titleSmall)),
        ),
        Expanded(child: GridView.builder(padding: const EdgeInsets.fromLTRB(16, 0, 16, 16), gridDelegate: levelGridDelegate(context), itemCount: levels.length, itemBuilder: (_, i) => LevelTile(levels[i]))),
      ]),
    );
  }
}
