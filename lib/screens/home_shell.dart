import 'package:flutter/material.dart';
import '../data/database_helper.dart';
import '../models/sighting.dart';
import '../widgets/glow_background.dart';
import 'dashboard_screen.dart';
import 'sightings_log_screen.dart';
import 'sighting_form_screen.dart';
import 'guide_screen.dart';
import 'profile_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.userId});

  /// The logged-in user's id (null until Login passes it in).
  final int? userId;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> {
  final _db = DatabaseHelper.instance;

  int _currentIndex = 0;
  String _filter = 'All';

  /// The FutureBuilder waits on this. A new future = reload from the database.
  late Future<List<Sighting>> _sightingsFuture;

  /// The last list read from the database. Kept so a deleted card can
  /// disappear straight away, before the database finishes.
  List<Sighting> _sightings = [];

  @override
  void initState() {
    super.initState();
    _sightingsFuture = _loadSightings();
  }

  Future<List<Sighting>> _loadSightings() async {
    final list = await _db.getSightings(userId: widget.userId);
    debugPrint('LOADED ${list.length} sightings from database');
    _sightings = list;
    return list;
  }

  /// Reads the sightings again after any change.
  Future<void> _reload() async {
    final future = _loadSightings();
    setState(() {
      _sightingsFuture = future;
    });
    await future;
    if (mounted) setState(() {});
  }

  // CREATE
  Future<void> _addSighting() async {
    final Sighting? result = await Navigator.push<Sighting>(
      context,
      MaterialPageRoute(builder: (_) => const SightingFormScreen()),
    );
    if (result == null) return;
    await _db.insertSighting(result.copyWith(userId: widget.userId));
    _reload();
  }

  // UPDATE
  Future<void> _editSighting(Sighting old) async {
    final Sighting? result = await Navigator.push<Sighting>(
      context,
      MaterialPageRoute(builder: (_) => SightingFormScreen(sighting: old)),
    );
    if (result == null) return;
    await _db.updateSighting(
        result.copyWith(id: old.id, userId: old.userId ?? widget.userId));
    _reload();
  }

  // DELETE
  Future<void> _deleteSighting(Sighting sighting) async {
    // Remove from the screen first: a swiped card must leave the list
    // straight away, or Flutter throws a Dismissible error.
    setState(() => _sightings.removeWhere((s) => s.id == sighting.id));
    await _db.deleteSighting(sighting.id!);
    _reload();
  }

  // UNDO: put the deleted sighting back with its old id.
  Future<void> _restoreSighting(Sighting sighting, int index) async {
    await _db.insertSighting(sighting);
    _reload();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      body: FutureBuilder<List<Sighting>>(
        future: _sightingsFuture,
        builder: (context, snapshot) {
          // ERROR state
          if (snapshot.hasError) {
            return _ErrorView(
              message: snapshot.error.toString(),
              onRetry: _reload,
            );
          }
          // LOADING state (only the first time; a reload keeps the old
          // data on screen while it waits, so nothing flashes)
          if (!snapshot.hasData) {
            return const _LoadingView();
          }
          // DATA state. The EMPTY state is shown by each tab
          // ("No sightings yet. Tap + to add one.").
          final sightings = _sightings;
          debugPrint('SCREEN shows ${sightings.length} sightings');
          final pages = [
            DashboardScreen(
              sightings: sightings,
              onGroupTap: (group) => setState(() {
                _filter = group;
                _currentIndex = 1;
              }),
            ),
            SightingsLogScreen(
              sightings: sightings,
              onAdd: _addSighting,
              onEdit: _editSighting,
              onDelete: _deleteSighting,
              onRestore: _restoreSighting,
              filter: _filter,
              onFilterChanged: (g) => setState(() => _filter = g),
            ),
            const GuideScreen(),
            ProfileScreen(sightings: sightings),
          ];
          return IndexedStack(index: _currentIndex, children: pages);
        },
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _addSighting,
        shape: const CircleBorder(),
        tooltip: 'Add sighting',
        child: const Icon(Icons.add, size: 30),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerDocked,
      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _currentIndex,
        onTap: (index) => setState(() => _currentIndex = index),
        items: const [
          BottomNavigationBarItem(
              icon: Icon(Icons.home_outlined), activeIcon: Icon(Icons.home), label: 'Home'),
          BottomNavigationBarItem(
              icon: Icon(Icons.list_alt_outlined), activeIcon: Icon(Icons.list_alt), label: 'Log'),
          BottomNavigationBarItem(
              icon: Icon(Icons.menu_book_outlined), activeIcon: Icon(Icons.menu_book), label: 'Guide'),
          BottomNavigationBarItem(
              icon: Icon(Icons.person_outline), activeIcon: Icon(Icons.person), label: 'Profile'),
        ],
      ),
    );
  }
}

class _LoadingView extends StatelessWidget {
  const _LoadingView();

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlowBackground(
      child: Center(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            const CircularProgressIndicator(),
            const SizedBox(height: 16),
            Text('Loading your sightings...', style: theme.textTheme.bodyMedium),
          ],
        ),
      ),
    );
  }
}

class _ErrorView extends StatelessWidget {
  const _ErrorView({required this.message, required this.onRetry});
  final String message;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return GlowBackground(
      child: Center(
        child: Padding(
          padding: const EdgeInsets.all(32),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Icon(Icons.error_outline, size: 48, color: theme.colorScheme.error),
              const SizedBox(height: 12),
              Text('Could not load your sightings',
                  style: theme.textTheme.titleMedium
                      ?.copyWith(fontWeight: FontWeight.w700)),
              const SizedBox(height: 6),
              Text(message,
                  textAlign: TextAlign.center,
                  style: theme.textTheme.bodySmall),
              const SizedBox(height: 16),
              ElevatedButton.icon(
                onPressed: onRetry,
                icon: const Icon(Icons.refresh),
                label: const Text('Try again'),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
