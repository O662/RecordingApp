import 'package:flutter/material.dart';
import 'package:intl/intl.dart';

import '../app_scope.dart';
import '../data/note.dart';
import '../services/transcriber.dart';
import 'day_page.dart';
import 'days_screen.dart';
import 'record_screen.dart';
import 'search_screen.dart';
import 'shortcut_setup_sheet.dart';

/// One page per day; swipe right for earlier days. The last page is today.
class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  /// Page index of today. Earlier days have smaller indexes.
  static const _todayIndex = 100000;

  final _pages = PageController(initialPage: _todayIndex);
  late final AppLifecycleListener _lifecycle;
  late RecordRequests _requests;
  DateTime _today = dateOnly(DateTime.now());
  int _page = _todayIndex;
  bool _recorderOpen = false;

  DateTime _dateAt(int index) => DateTime(_today.year, _today.month, _today.day - (_todayIndex - index));

  int _indexOf(DateTime date) => _todayIndex - daysBetween(date, _today);

  @override
  void initState() {
    super.initState();
    _lifecycle = AppLifecycleListener(onResume: _checkDateChanged);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _requests = AppScope.of(context).recordRequests;
    _requests.removeListener(_onRecordRequest);
    _requests.addListener(_onRecordRequest);
    WidgetsBinding.instance.addPostFrameCallback((_) => _onRecordRequest());
  }

  @override
  void dispose() {
    _requests.removeListener(_onRecordRequest);
    _lifecycle.dispose();
    _pages.dispose();
    super.dispose();
  }

  void _onRecordRequest() {
    if (mounted && _requests.take()) _openRecorder();
  }

  /// Keeps "today" correct if the app stays open past midnight.
  void _checkDateChanged() {
    final now = dateOnly(DateTime.now());
    if (now != _today) {
      final wasOnToday = _page == _todayIndex;
      final shift = daysBetween(_today, now);
      setState(() => _today = now);
      // Stay on today, or on the same date (whose index moved back by [shift]).
      final target = wasOnToday ? _todayIndex : (_page - shift).clamp(0, _todayIndex);
      _pages.jumpToPage(target);
      setState(() => _page = target);
    }
    AppScope.of(context).transcriber.processPending();
  }

  Future<void> _openRecorder() async {
    if (_recorderOpen) return;
    _recorderOpen = true;
    final saved = await Navigator.of(context).push<Note?>(
      MaterialPageRoute(
        fullscreenDialog: true,
        builder: (context) => RecordScreen(onFinished: (note) => Navigator.of(context).pop(note)),
      ),
    );
    _recorderOpen = false;
    if (!mounted) return;
    if (saved != null) {
      _goTo(dateOnly(saved.createdAt), animate: false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('Saved note from ${DateFormat.jm().format(saved.createdAt)}')),
      );
    }
  }

  void _goTo(DateTime date, {bool animate = true}) {
    final index = _indexOf(date).clamp(0, _todayIndex);
    if (animate && (index - _page).abs() < 4) {
      _pages.animateToPage(index, duration: const Duration(milliseconds: 250), curve: Curves.easeOut);
    } else {
      _pages.jumpToPage(index);
    }
  }

  Future<void> _pickDate() async {
    final picked = await showDatePicker(
      context: context,
      initialDate: _dateAt(_page),
      firstDate: DateTime(2000),
      lastDate: _today,
    );
    if (picked != null) _goTo(picked);
  }

  Future<void> _openRoute(Widget screen) async {
    final date = await Navigator.of(context).push<DateTime>(MaterialPageRoute(builder: (_) => screen));
    if (date != null) _goTo(date, animate: false);
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    final date = _dateAt(_page);
    final isToday = _page == _todayIndex;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Day Notes'),
        actions: [
          IconButton(
            tooltip: 'Lock screen shortcut',
            icon: const Icon(Icons.bolt),
            onPressed: () => showShortcutSetupSheet(context),
          ),
          IconButton(
            tooltip: 'Search',
            icon: const Icon(Icons.search),
            onPressed: () => _openRoute(const SearchScreen()),
          ),
          IconButton(
            tooltip: 'All days',
            icon: const Icon(Icons.view_list_outlined),
            onPressed: () => _openRoute(const DaysScreen()),
          ),
          IconButton(
            tooltip: 'Go to date',
            icon: const Icon(Icons.calendar_month_outlined),
            onPressed: _pickDate,
          ),
        ],
      ),
      body: Column(
        children: [
          const _ModelBanner(),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 4),
            child: Row(
              children: [
                IconButton(
                  tooltip: 'Previous day',
                  icon: const Icon(Icons.chevron_left),
                  onPressed: () => _goTo(_dateAt(_page - 1)),
                ),
                Expanded(
                  child: InkWell(
                    borderRadius: BorderRadius.circular(8),
                    onTap: _pickDate,
                    child: Padding(
                      padding: const EdgeInsets.symmetric(vertical: 6),
                      child: Column(
                        children: [
                          Text(friendlyDayTitle(date, now: _today), style: theme.textTheme.titleLarge),
                          Text(
                            DateFormat.yMMMMd().format(date),
                            style: theme.textTheme.bodyMedium?.copyWith(color: theme.colorScheme.onSurfaceVariant),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
                IconButton(
                  tooltip: 'Next day',
                  icon: const Icon(Icons.chevron_right),
                  onPressed: isToday ? null : () => _goTo(_dateAt(_page + 1)),
                ),
              ],
            ),
          ),
          if (!isToday)
            TextButton.icon(
              onPressed: () => _goTo(_today),
              icon: const Icon(Icons.today, size: 18),
              label: const Text('Back to today'),
            ),
          const Divider(height: 1),
          Expanded(
            child: PageView.builder(
              controller: _pages,
              itemCount: _todayIndex + 1,
              onPageChanged: (i) => setState(() => _page = i),
              itemBuilder: (context, i) {
                final d = _dateAt(i);
                return DayPage(key: ValueKey(dayKeyOf(d)), date: d);
              },
            ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton.large(
        tooltip: 'Record a note',
        onPressed: _openRecorder,
        backgroundColor: const Color(0xFFE53935),
        foregroundColor: Colors.white,
        child: const Icon(Icons.mic, size: 40),
      ),
      floatingActionButtonLocation: FloatingActionButtonLocation.centerFloat,
    );
  }
}

/// Offers the one-time speech model download and shows its progress.
class _ModelBanner extends StatelessWidget {
  const _ModelBanner();

  @override
  Widget build(BuildContext context) {
    final t = AppScope.of(context).transcriber;
    return ListenableBuilder(
      listenable: t,
      builder: (context, _) {
        final theme = Theme.of(context);
        switch (t.state) {
          case ModelState.checking:
          case ModelState.ready:
            return const SizedBox.shrink();
          case ModelState.downloading:
            return Container(
              width: double.infinity,
              color: theme.colorScheme.secondaryContainer,
              padding: const EdgeInsets.all(12),
              child: const Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text('Downloading the speech model… You can keep recording meanwhile.'),
                  SizedBox(height: 8),
                  LinearProgressIndicator(),
                ],
              ),
            );
          case ModelState.missing:
          case ModelState.error:
            final failed = t.state == ModelState.error;
            return MaterialBanner(
              leading: Icon(failed ? Icons.error_outline : Icons.download),
              content: Text(
                failed
                    ? 'Download failed. Check your connection and try again.'
                    : 'To turn speech into text, download the speech model once '
                        '(about ${Transcriber.modelSizeMb} MB, Wi-Fi recommended). '
                        'Everything stays on your phone.',
              ),
              actions: [
                TextButton(onPressed: t.downloadModel, child: Text(failed ? 'Retry' : 'Download')),
              ],
            );
        }
      },
    );
  }
}
