import 'package:flutter/material.dart';
import 'package:flutter_svg/flutter_svg.dart';

import '../data/database_helper.dart';
import '../widgets/glass_card.dart';
import '../widgets/glow_background.dart';

/// One pollinator group shown in the guide.
class PollinatorGroup {
  const PollinatorGroup({
    required this.code,
    required this.name,
    required this.malayName,
    required this.drawing,
    required this.tint,
    required this.examples,
    required this.tips,
    this.diagram,
  });

  final String code;       // database group key (Bee, Fly, ...)
  final String name;
  final String malayName;
  final String drawing;     // illustration in the circle
  final Color tint;         // circle background colour
  final String examples;    // common species in Malaysia
  final List<String> tips;  // how to recognise
  final String? diagram;    // labelled body diagram (bees)

  factory PollinatorGroup.fromMap(Map<String, Object?> row) {
    return PollinatorGroup(
      code: row['name'] as String,
      name: row['label'] as String,
      malayName: row['malay_name'] as String,
      drawing: row['drawing'] as String,
      tint: Color(row['tint'] as int),
      examples: row['examples'] as String,
      tips: (row['tips'] as String).split('\n'),
      diagram: row['diagram'] as String?,
    );
  }
}

class GuideScreen extends StatefulWidget {
  const GuideScreen({super.key});

  @override
  State<GuideScreen> createState() => _GuideScreenState();
}

class _GuideScreenState extends State<GuideScreen> {
  late Future<List<PollinatorGroup>> _groupsFuture;

  @override
  void initState() {
    super.initState();
    _groupsFuture = _loadGroups();
  }

  Future<List<PollinatorGroup>> _loadGroups() async {
    final rows = await DatabaseHelper.instance.getGroups();
    return rows.map(PollinatorGroup.fromMap).toList();
  }

  void _retry() {
    setState(() {
      _groupsFuture = _loadGroups();
    });
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      body: GlowBackground(
        child: SafeArea(
          child: FutureBuilder<List<PollinatorGroup>>(
            future: _groupsFuture,
            builder: (context, snapshot) {
              if (snapshot.connectionState != ConnectionState.done) {
                return const Center(child: CircularProgressIndicator());
              }
              if (snapshot.hasError) {
                return Center(
                  child: Column(
                    mainAxisSize: MainAxisSize.min,
                    children: [
                      const Text('Could not load the pollinator guide.'),
                      TextButton(onPressed: _retry, child: const Text('Try again')),
                    ],
                  ),
                );
              }
              final groups = snapshot.data ?? [];
              if (groups.isEmpty) {
                return const Center(child: Text('No pollinator groups found.'));
              }
              final bees = groups.where((g) => g.code == 'Bee').toList();
              final flies = groups.where((g) => g.code == 'Fly').toList();
              return ListView(
                padding: const EdgeInsets.fromLTRB(24, 16, 24, 100),
                children: [
                  Padding(
                    padding: const EdgeInsets.only(bottom: 20),
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('Pollinator Guide',
                            style: theme.textTheme.headlineSmall
                                ?.copyWith(fontWeight: FontWeight.w700)),
                        const SizedBox(height: 6),
                        Text(
                          'Who visits Malaysian flowers? Tap a group to learn more.',
                          style: theme.textTheme.bodyMedium,
                        ),
                      ],
                    ),
                  ),
                  if (bees.isNotEmpty && flies.isNotEmpty)
                    _TipCard(bee: bees.first, fly: flies.first),
                  for (final group in groups)
                    Padding(
                      padding: const EdgeInsets.only(bottom: 14),
                      child: _GroupCard(group: group),
                    ),
                ],
              );
            },
          ),
        ),
      ),
    );
  }
}

/// Bee vs hoverfly, side by side with the drawings.
class _TipCard extends StatelessWidget {
  const _TipCard({required this.bee, required this.fly});
  final PollinatorGroup bee;
  final PollinatorGroup fly;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return Container(
      margin: const EdgeInsets.only(bottom: 20),
      padding: const EdgeInsets.all(16),
      decoration: BoxDecoration(
        color: scheme.secondary.withValues(alpha: 0.18),
        borderRadius: BorderRadius.circular(20),
        border: Border.all(color: scheme.secondary.withValues(alpha: 0.5)),
      ),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Row(
            children: [
              Icon(Icons.lightbulb_outline, color: scheme.primary),
              const SizedBox(width: 10),
              Text('Bee or hoverfly?',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(fontWeight: FontWeight.w700)),
            ],
          ),
          const SizedBox(height: 12),
          Row(
            children: [
              Expanded(
                child: _Compare(
                  asset: bee.drawing,
                  title: bee.code,
                  text: bee.tips.take(1).join(', '),
                ),
              ),
              const SizedBox(width: 12),
              Expanded(
                child: _Compare(
                  asset: fly.drawing,
                  title: 'Hoverfly',
                  text: fly.tips.take(2).join('. '),
                ),
              ),
            ],
          ),
        ],
      ),
    );
  }
}

class _Compare extends StatelessWidget {
  const _Compare({required this.asset, required this.title, required this.text});
  final String asset;
  final String title;
  final String text;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Container(
      padding: const EdgeInsets.all(10),
      decoration: BoxDecoration(
        color: Colors.white.withValues(alpha: 0.75),
        borderRadius: BorderRadius.circular(16),
      ),
      child: Column(
        children: [
          SizedBox(height: 56, child: SvgPicture.asset(asset)),
          const SizedBox(height: 6),
          Text(title,
              style: theme.textTheme.labelLarge
                  ?.copyWith(fontWeight: FontWeight.w700)),
          const SizedBox(height: 2),
          Text(text,
              textAlign: TextAlign.center, style: theme.textTheme.bodySmall),
        ],
      ),
    );
  }
}

class _GroupCard extends StatelessWidget {
  const _GroupCard({required this.group});
  final PollinatorGroup group;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final scheme = theme.colorScheme;

    return GlassCard(
      padding: EdgeInsets.zero,
      // Material: ExpansionTile needs one to draw its ripple
      child: Material(
        type: MaterialType.transparency,
        child: Theme(
          // removes the lines ExpansionTile draws when open
          data: theme.copyWith(dividerColor: Colors.transparent),
          child: ExpansionTile(
            tilePadding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
            childrenPadding: const EdgeInsets.fromLTRB(16, 0, 16, 16),
            expandedCrossAxisAlignment: CrossAxisAlignment.start,
            leading: Container(
              width: 52,
              height: 52,
              padding: const EdgeInsets.all(6),
              decoration: BoxDecoration(
                color: group.tint,
                shape: BoxShape.circle,
              ),
              child: SvgPicture.asset(group.drawing),
            ),
            title: Text(group.name,
                style: theme.textTheme.titleMedium
                    ?.copyWith(fontWeight: FontWeight.w600)),
            subtitle: Text(group.malayName,
                style: theme.textTheme.bodySmall
                    ?.copyWith(fontStyle: FontStyle.italic)),
            children: [
              // Labelled body diagram (only groups that have one)
              if (group.diagram != null) ...[
                Container(
                  padding: const EdgeInsets.all(8),
                  decoration: BoxDecoration(
                    color: Colors.white.withValues(alpha: 0.8),
                    borderRadius: BorderRadius.circular(16),
                  ),
                  child: AspectRatio(
                    aspectRatio: 340 / 220,
                    child: SvgPicture.asset(
                      group.diagram!,
                      semanticsLabel: 'Labelled diagram of ${group.name} body parts',
                    ),
                  ),
                ),
                const SizedBox(height: 14),
              ],
              Text('Common in Malaysia',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(color: scheme.primary)),
              const SizedBox(height: 4),
              Text(group.examples, style: theme.textTheme.bodySmall),
              const SizedBox(height: 12),
              Text('How to recognise',
                  style: theme.textTheme.titleSmall
                      ?.copyWith(color: scheme.primary)),
              const SizedBox(height: 4),
              for (final tip in group.tips)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 3),
                  child: Row(
                    children: [
                      Icon(Icons.check_circle_outline,
                          size: 18, color: scheme.secondary),
                      const SizedBox(width: 8),
                      Expanded(
                          child: Text(tip, style: theme.textTheme.bodySmall)),
                    ],
                  ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}