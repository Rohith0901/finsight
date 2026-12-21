import 'package:flutter/material.dart';
import 'package:provider/provider.dart';

import '../state/app_state.dart';
import 'ask_screen.dart';
import 'insights_screen.dart';
import 'overview_screen.dart';
import 'recurring_screen.dart';
import 'review_screen.dart';
import 'settings_screen.dart';
import 'transactions_screen.dart';

class HomeShell extends StatefulWidget {
  const HomeShell({super.key, this.onExport});
  final Future<String> Function()? onExport;

  @override
  State<HomeShell> createState() => _HomeShellState();
}

class _HomeShellState extends State<HomeShell> with WidgetsBindingObserver {
  int _tab = 0;
  int _reviewSeen = 0; // how many shops to review the user has been told about
  static const _titles = ['Overview', 'Transactions', 'Subscriptions', 'Insights'];
  static const _icons = [Icons.dashboard_outlined, Icons.receipt_long_outlined,
      Icons.autorenew, Icons.insights_outlined];

  void _select(int index) => setState(() => _tab = index);

  void _open(Widget screen, String title) => Navigator.of(context).push(
    MaterialPageRoute<void>(builder: (_) => Scaffold(appBar: AppBar(title: Text(title)), body: screen)),
  );

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final state = context.read<AppState>();
      state.watchInbox();
      state.scanInbox(quiet: true);
    });
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    // Catch up from the inbox whenever the app comes back to the foreground.
    if (s == AppLifecycleState.resumed) context.read<AppState>().scanInbox(quiet: true);
  }

  @override
  Widget build(BuildContext context) {
    final state = context.watch<AppState>();
    final toReview = state.toReviewCount;
    if (toReview > _reviewSeen) {
      // New shops arrived: say so once, with a shortcut to the review list.
      final fresh = toReview - _reviewSeen;
      _reviewSeen = toReview;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (!mounted) return;
        ScaffoldMessenger.of(context).showSnackBar(SnackBar(
          content: Text('$fresh new ${fresh == 1 ? 'shop needs' : 'shops need'} a category'),
          action: SnackBarAction(label: 'Review', onPressed: () => openReview(context)),
        ));
      });
    } else if (toReview < _reviewSeen) {
      _reviewSeen = toReview;
    }
    final pages = [
      OverviewScreen(openInsights: () => _select(3), openTransactions: () => _select(1),
          openSettings: () => _open(SettingsScreen(onExport: widget.onExport), 'Settings')),
      const TransactionsScreen(),
      const RecurringScreen(),
      InsightsScreen(openRecurring: () => _select(2)),
    ];
    Widget icon(int index) => index == 1
        ? Badge(isLabelVisible: toReview > 0, label: Text('$toReview'), child: Icon(_icons[index]))
        : Icon(_icons[index]);
    final wide = MediaQuery.sizeOf(context).width >= 850;
    return Scaffold(
      appBar: AppBar(
        title: const Text('FinSight'),
        bottom: state.busy
            ? const PreferredSize(preferredSize: Size.fromHeight(2), child: LinearProgressIndicator())
            : null,
        actions: [
          if (state.status != null && !state.busy)
            IconButton(
              tooltip: state.status,
              icon: const Icon(Icons.info_outline),
              onPressed: () => ScaffoldMessenger.of(context)
                  .showSnackBar(SnackBar(content: Text(state.status!))),
            ),
          IconButton(tooltip: 'Ask FinSight', icon: const Icon(Icons.chat_bubble_outline),
              onPressed: () => _open(const AskScreen(), 'Ask FinSight')),
          IconButton(tooltip: 'Settings', icon: const Icon(Icons.settings_outlined),
              onPressed: () => _open(SettingsScreen(onExport: widget.onExport), 'Settings')),
          const SizedBox(width: 8),
        ],
      ),
      body: Row(children: [
        if (wide)
          NavigationRail(
            extended: true,
            selectedIndex: _tab,
            onDestinationSelected: _select,
            destinations: [
              for (var i = 0; i < _titles.length; i++)
                NavigationRailDestination(icon: icon(i), label: Text(_titles[i])),
            ],
          ),
        Expanded(child: IndexedStack(index: _tab, children: pages)),
      ]),
      bottomNavigationBar: wide ? null : NavigationBar(
        selectedIndex: _tab,
        onDestinationSelected: _select,
        destinations: [
          for (var i = 0; i < _titles.length; i++)
            NavigationDestination(icon: icon(i), label: _titles[i]),
        ],
      ),
    );
  }
}
