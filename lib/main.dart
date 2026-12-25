import 'dart:convert';
import 'dart:math' show cos, sin;
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() => runApp(const PocketProApp());

const navy = Color(0xFF0B1220);
const panel = Color(0xFF151F30);
Color lime = const Color(0xFFC5F467);
const muted = Color(0xFF91A0B5);
const coral = Color(0xFFFFA69B);
const categories = ['Food', 'Travel', 'Education', 'Shopping', 'Bills', 'Health', 'Other'];
const incomeSources = ['Pocket Money', 'Salary', 'Scholarship', 'Freelance', 'Gift', 'Other'];

class Entry {
  Entry({required this.title, required this.category, required this.amount, required this.income, DateTime? date})
      : date = date ?? DateTime.now();
  final String title, category;
  final double amount;
  final bool income;
  final DateTime date;
  Map<String, dynamic> toJson() => {'title': title, 'category': category, 'amount': amount, 'income': income, 'date': date.toIso8601String()};
  factory Entry.fromJson(Map<String, dynamic> j) => Entry(
    title: j['title'], category: j['category'], amount: (j['amount'] as num).toDouble(),
    income: j['income'], date: DateTime.tryParse(j['date'] ?? '') ?? DateTime.now());
}

class PocketProApp extends StatelessWidget {
  const PocketProApp({super.key});
  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'PocketPro', debugShowCheckedModeBanner: false,
    theme: ThemeData(brightness: Brightness.dark, scaffoldBackgroundColor: navy,
      colorScheme: ColorScheme.dark(primary: lime, surface: panel), useMaterial3: true,
      appBarTheme: const AppBarTheme(centerTitle: false, elevation: 0, scrolledUnderElevation: 0),
      inputDecorationTheme: InputDecorationTheme(filled: true, fillColor: navy,
        border: OutlineInputBorder(borderRadius: BorderRadius.circular(14), borderSide: BorderSide.none))),
    home: const PocketProHome());
}

class PocketProHome extends StatefulWidget {
  const PocketProHome({super.key});
  @override
  State<PocketProHome> createState() => _PocketProHomeState();
}

class _PocketProHomeState extends State<PocketProHome> {
  final entries = <Entry>[];
  int tab = 0;
  bool loading = true;
  String search = '';
  double goalTarget = 10000, goalSaved = 0;
  String profileName = '', savingsCycle = 'Monthly';
  DateTime? birthDate;

  @override
  void initState() { super.initState(); _load(); }

  Future<void> _load() async {
    final p = await SharedPreferences.getInstance();
    final raw = p.getString('entries');
    if (raw != null) {
      try {
        final saved = (jsonDecode(raw) as List).map((e) => Entry.fromJson(e));
        // Remove the original demo transactions from older PocketPro versions.
        const demo = <String, double>{
          'Monthly allowance': 5000,
          'College lunch': 120,
          'Bus pass': 450,
          'Notebook': 85,
        };
        entries.addAll(saved.where((e) =>
          !(demo[e.title] == e.amount &&
            ((e.title == 'Monthly allowance' && e.income) ||
             (e.title != 'Monthly allowance' && !e.income)))));
      } catch (_) {}
    }
    if (!mounted) return;
    setState(() {
      goalTarget = p.getDouble('goalTarget') ?? 10000;
      goalSaved = p.getDouble('goalSaved') ?? 0;
      final savedAccent = p.getInt('accentColor');
      if (savedAccent != null) lime = Color(savedAccent);
      profileName = p.getString('profileName') ?? '';
      savingsCycle = p.getString('savingsCycle') ?? 'Monthly';
      final dob = p.getString('birthDate');
      birthDate = dob == null ? null : DateTime.tryParse(dob);
      loading = false;
    });
    await _save();
    if (profileName.isEmpty || birthDate == null) {
      await _profileSetup();
    }
    await _processSavingsCycle();
  }

  Future<void> _save() async {
    final p = await SharedPreferences.getInstance();
    await p.setString('entries', jsonEncode(entries.map((e) => e.toJson()).toList()));
    await p.setDouble('goalTarget', goalTarget);
    await p.setDouble('goalSaved', goalSaved);
    await p.setString('profileName', profileName);
    await p.setString('savingsCycle', savingsCycle);
    if (birthDate != null) await p.setString('birthDate', birthDate!.toIso8601String());
  }

  double get income => entries.where((e) => e.income).fold(0, (s, e) => s + e.amount);
  double get spent => entries.where((e) => !e.income).fold(0, (s, e) => s + e.amount);
  String money(double n) => '₹${n.toStringAsFixed(0)}';

  DateTime _cycleStart(DateTime date) => savingsCycle == 'Weekly'
      ? DateTime(date.year, date.month, date.day - (date.weekday - 1))
      : DateTime(date.year, date.month, 1);

  Future<void> _chooseTheme() async {
    const choices = <String, Color>{
      'Lime green': Color(0xFFC5F467),
      'Ocean blue': Color(0xFF64C7FF),
      'Violet': Color(0xFFB69CFF),
      'Sunset orange': Color(0xFFFFB36B),
      'Rose pink': Color(0xFFFF8FB1),
    };
    String selected = choices.entries.firstWhere((e) => e.value.toARGB32() == lime.toARGB32(),
      orElse: () => choices.entries.first).key;
    await showDialog<void>(context: context, builder: (ctx) => StatefulBuilder(
      builder: (ctx, setDialog) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Customise your theme'),
        content: Column(mainAxisSize: MainAxisSize.min, children: choices.entries.map((entry) =>
          RadioListTile<String>(value: entry.key, groupValue: selected, activeColor: entry.value,
            title: Text(entry.key), secondary: CircleAvatar(backgroundColor: entry.value, radius: 12),
            onChanged: (v) => setDialog(() => selected = v ?? selected))).toList()),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
          FilledButton(onPressed: () async {
            setState(() => lime = choices[selected]!);
            final prefs = await SharedPreferences.getInstance();
            await prefs.setInt('accentColor', lime.toARGB32());
            if (ctx.mounted) Navigator.pop(ctx);
          }, child: const Text('Apply theme')),
        ],
      )));
  }

  Future<void> _profileSetup() async {
    final name = TextEditingController(text: profileName);
    DateTime selectedDob = birthDate ?? DateTime(2005, 1, 1);
    String cycle = savingsCycle;
    await showDialog<void>(context: context, barrierDismissible: false, builder: (ctx) =>
      StatefulBuilder(builder: (ctx, setDialog) => AlertDialog(
        backgroundColor: panel,
        title: const Text('Welcome to PocketPro!'),
        content: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, children: [
          TextField(controller: name, textCapitalization: TextCapitalization.words, decoration: const InputDecoration(labelText: 'Your name')),
          const SizedBox(height: 12),
          ListTile(contentPadding: EdgeInsets.zero, title: const Text('Date of birth'),
            subtitle: Text('${selectedDob.day}/${selectedDob.month}/${selectedDob.year}'),
            trailing: Icon(Icons.calendar_month),
            onTap: () async {
              final picked = await showDatePicker(context: ctx, initialDate: selectedDob,
                firstDate: DateTime(1940), lastDate: DateTime.now());
              if (picked != null) setDialog(() => selectedDob = picked);
            }),
          const SizedBox(height: 8),
          DropdownButtonFormField<String>(initialValue: cycle,
            decoration: const InputDecoration(labelText: 'Savings cycle'),
            items: const ['Weekly', 'Monthly'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
            onChanged: (v) { if (v != null) setDialog(() => cycle = v); }),
          const SizedBox(height: 8),
          const Text('At the end of each cycle, PocketPro will move any positive leftover from that cycle into your savings.', style: const TextStyle(color: muted, fontSize: 12)),
        ])),
        actions: [FilledButton(onPressed: () async {
          if (name.text.trim().isEmpty) return;
          setState(() { profileName = name.text.trim(); birthDate = selectedDob; savingsCycle = cycle; });
          final prefs = await SharedPreferences.getInstance();
          await prefs.setString('lastSavingsCycleStart', _cycleStart(DateTime.now()).toIso8601String());
          await _save();
          if (ctx.mounted) Navigator.pop(ctx);
        }, child: const Text('Continue'))],
      )));
    name.dispose();
  }

  Future<void> _processSavingsCycle() async {
    final prefs = await SharedPreferences.getInstance();
    final currentStart = _cycleStart(DateTime.now());
    final stored = prefs.getString('lastSavingsCycleStart');
    if (stored == null) {
      await prefs.setString('lastSavingsCycleStart', currentStart.toIso8601String());
      return;
    }
    final previousStart = DateTime.tryParse(stored);
    if (previousStart == null || !currentStart.isAfter(previousStart)) return;
    final cycleEntries = entries.where((e) =>
      !e.date.isBefore(previousStart) && e.date.isBefore(currentStart));
    final cycleIncome = cycleEntries.where((e) => e.income).fold<double>(0, (s, e) => s + e.amount);
    final cycleExpenses = cycleEntries.where((e) => !e.income).fold<double>(0, (s, e) => s + e.amount);
    final leftover = cycleIncome - cycleExpenses;
    if (leftover > 0) {
      setState(() => goalSaved += leftover);
    }
    await prefs.setString('lastSavingsCycleStart', currentStart.toIso8601String());
    await _save();
    if (leftover > 0 && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text('${money(leftover)} leftover moved to savings!')));
    }
  }

  Future<void> _editEntry({Entry? old, int? index}) async {
    final title = TextEditingController(text: old?.title ?? '');
    final amount = TextEditingController(text: old == null ? '' : old.amount.toStringAsFixed(0));
    bool isIncome = old?.income ?? false;
    String category = old?.category ?? (isIncome ? 'Pocket Money' : 'Food');
    if (isIncome && !incomeSources.contains(category)) category = 'Other';
    if (!isIncome && !categories.contains(category)) category = 'Food';
    await showModalBottomSheet<void>(context: context, isScrollControlled: true, backgroundColor: panel,
      builder: (sheet) => StatefulBuilder(builder: (context, setSheet) => Padding(
        padding: EdgeInsets.fromLTRB(20, 22, 20, MediaQuery.of(context).viewInsets.bottom + 22),
        child: SingleChildScrollView(child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(old == null ? 'Add transaction' : 'Edit transaction', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
          const SizedBox(height: 14),
          TextField(controller: title, decoration: const InputDecoration(labelText: 'Title')),
          const SizedBox(height: 10),
          TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Amount (₹)')),
          SwitchListTile(contentPadding: EdgeInsets.zero, activeThumbColor: lime, title: const Text('This is income'), value: isIncome, onChanged: (v) => setSheet(() { isIncome = v; category = v ? incomeSources.first : categories.first; })),
          DropdownButtonFormField<String>(key: ValueKey(isIncome), initialValue: category,
            decoration: InputDecoration(labelText: isIncome ? 'Income source' : 'Expense category'),
            items: (isIncome ? incomeSources : categories).map((c) => DropdownMenuItem(value: c, child: Text(c))).toList(),
            onChanged: (v) { if (v != null) setSheet(() => category = v); }),
          const SizedBox(height: 16),
          SizedBox(width: double.infinity, child: FilledButton(
            style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: navy),
            onPressed: () async {
              final n = double.tryParse(amount.text.trim());
              if (title.text.trim().isEmpty || n == null || n <= 0) {
                ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a title and valid amount.')));
                return;
              }
              final wasNew = index == null;
              setState(() {
                final item = Entry(title: title.text.trim(), category: category,
                  amount: n, income: isIncome, date: old?.date);
                if (wasNew) { entries.insert(0, item); } else { entries[index!] = item; }
              });
              await _save();
              if (sheet.mounted) Navigator.pop(sheet);
              if (mounted) {
                final addingMoney = isIncome;
                await _showMoneyAnimation(n, addingMoney);
                final message = wasNew
                    ? (addingMoney ? ' cha-ching! ${money(n)} added. Your wallet just got a glow-up 💸' : ' ${money(n)} spent. The money has left the chat 🫡')
                    : 'Transaction updated. Keeping the money lore accurate ✨';
                ScaffoldMessenger.of(this.context)
                  ..hideCurrentSnackBar()
                  ..showSnackBar(SnackBar(
                    behavior: SnackBarBehavior.floating,
                    backgroundColor: addingMoney ? const Color(0xFF24453F) : const Color(0xFF493039),
                    duration: const Duration(seconds: 3),
                    content: Row(children: [
                      Icon(addingMoney ? Icons.trending_up_rounded : Icons.trending_down_rounded,
                        color: addingMoney ? lime : coral),
                      const SizedBox(width: 10),
                      Expanded(child: Text(message.trim())),
                    ]),
                  ));
              }
            }, child: Text(old == null ? 'Save transaction' : 'Update transaction'))),
        ])))));
    title.dispose(); amount.dispose();
  }

  Future<void> _showMoneyAnimation(double amount, bool isIncome) async {
    if (!mounted) return;
    await showGeneralDialog<void>(
      context: context,
      barrierDismissible: true,
      barrierLabel: 'Money animation',
      barrierColor: Colors.black.withValues(alpha: .58),
      transitionDuration: const Duration(milliseconds: 260),
      pageBuilder: (dialogContext, animation, secondaryAnimation) {
        Future.delayed(const Duration(milliseconds: 1350), () {
          if (dialogContext.mounted && Navigator.of(dialogContext).canPop()) {
            Navigator.of(dialogContext).pop();
          }
        });
        return Center(
          child: Material(
            color: Colors.transparent,
            child: TweenAnimationBuilder<double>(
              tween: Tween(begin: .65, end: 1),
              duration: const Duration(milliseconds: 420),
              curve: Curves.elasticOut,
              builder: (context, scale, child) => Transform.scale(scale: scale, child: child),
              child: Container(
                margin: const EdgeInsets.all(28),
                padding: const EdgeInsets.symmetric(horizontal: 30, vertical: 28),
                decoration: BoxDecoration(
                  color: panel,
                  borderRadius: BorderRadius.circular(28),
                  border: Border.all(color: (isIncome ? lime : coral).withValues(alpha: .55)),
                  boxShadow: [BoxShadow(color: (isIncome ? lime : coral).withValues(alpha: .18), blurRadius: 35)],
                ),
                child: Column(mainAxisSize: MainAxisSize.min, children: [
                  SizedBox(height: 88, width: 150, child: Stack(alignment: Alignment.center, children: [
                    Icon(isIncome ? Icons.account_balance_wallet_rounded : Icons.shopping_bag_rounded,
                      size: 62, color: isIncome ? lime : coral),
                    ...List.generate(6, (i) => TweenAnimationBuilder<double>(
                      tween: Tween(begin: 0, end: 1),
                      duration: Duration(milliseconds: 500 + i * 45),
                      builder: (context, t, child) {
                        final angle = (i * 60) * 3.14159 / 180;
                        return Transform.translate(
                          offset: Offset(cos(angle) * 48 * t, sin(angle) * 38 * t),
                          child: Opacity(opacity: 1 - t * .35, child: Icon(
                            isIncome ? Icons.currency_rupee_rounded : Icons.circle,
                            size: isIncome ? 20 : 12, color: isIncome ? lime : coral)),
                        );
                      },
                    )),
                  ])),
                  const SizedBox(height: 12),
                  Text(isIncome ? 'MONEY IN!' : 'MONEY OUT!',
                    style: TextStyle(color: isIncome ? lime : coral, fontSize: 13,
                      fontWeight: FontWeight.w900, letterSpacing: 2)),
                  const SizedBox(height: 8),
                  TweenAnimationBuilder<double>(
                    tween: Tween(begin: 0, end: amount),
                    duration: const Duration(milliseconds: 850),
                    curve: Curves.easeOutCubic,
                    builder: (context, value, child) => Text(
                      '${isIncome ? '+' : '-'}${money(value)}',
                      style: const TextStyle(fontSize: 32, fontWeight: FontWeight.w900)),
                  ),
                  const SizedBox(height: 5),
                  Text(isIncome ? 'Your wallet just got heavier ✨' : 'Transaction saved successfully',
                    style: const TextStyle(color: muted, fontSize: 12)),
                ]),
              ),
            ),
          ),
        );
      },
      transitionBuilder: (context, animation, secondaryAnimation, child) =>
        FadeTransition(opacity: animation, child: child),
    );
  }

  Future<void> _delete(int i) async {
    final ok = await showDialog<bool>(context: context, builder: (c) => AlertDialog(
      backgroundColor: panel, title: const Text('Delete transaction?'),
      content: Text('Remove "${entries[i].title}" from history?'),
      actions: [
        TextButton(onPressed: () => Navigator.pop(c, false), child: const Text('Cancel')),
        FilledButton(onPressed: () => Navigator.pop(c, true), child: const Text('Delete')),
      ]));
    if (ok == true) { setState(() => entries.removeAt(i)); await _save(); }
  }

  Future<void> _editNumber(String heading, String label, double current, ValueChanged<double> update) async {
    final c = TextEditingController(text: current.toStringAsFixed(0));
    await showDialog<void>(context: context, builder: (ctx) => AlertDialog(
      backgroundColor: panel, title: Text(heading),
      content: TextField(controller: c, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: InputDecoration(labelText: label)),
      actions: [
        TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('Cancel')),
        FilledButton(style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: navy), onPressed: () async {
          final n = double.tryParse(c.text.trim());
          if (n == null || n <= 0) return;
          setState(() => update(n)); await _save();
          if (ctx.mounted) Navigator.pop(ctx);
        }, child: const Text('Save')),
      ]));
    c.dispose();
  }

  @override
  Widget build(BuildContext context) => Scaffold(
    appBar: AppBar(backgroundColor: navy, title: Row(children: [
      Icon(Icons.account_balance_wallet_rounded, color: lime, size: 30), SizedBox(width: 10),
      Text('PocketPro', style: TextStyle(fontWeight: FontWeight.w800))]),
      actions: [IconButton(tooltip: 'Customise theme', onPressed: _chooseTheme, icon: Icon(Icons.palette_outlined, color: lime)), IconButton(tooltip: 'Profile and savings settings', onPressed: _profileSetup, icon: Icon(Icons.settings, color: muted)), IconButton(onPressed: () => showAboutDialog(context: context, applicationName: 'PocketPro', applicationLegalese: 'Developed by Deekshith Gowda'), icon: Icon(Icons.info_outline, color: muted))]),
    body: loading ? Center(child: CircularProgressIndicator(color: lime)) :
      Center(child: ConstrainedBox(constraints: const BoxConstraints(maxWidth: 920),
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 420),
          switchInCurve: Curves.easeOutCubic,
          switchOutCurve: Curves.easeInCubic,
          transitionBuilder: (child, animation) => FadeTransition(
            opacity: animation,
            child: SlideTransition(
              position: Tween<Offset>(begin: const Offset(0.035, 0), end: Offset.zero)
                  .animate(animation),
              child: child,
            ),
          ),
          child: KeyedSubtree(
            key: ValueKey(tab),
            child: [ _home(), _insights(), _goals() ][tab],
          ),
        ))),
    bottomNavigationBar: NavigationBar(backgroundColor: const Color(0xFF111B2B), indicatorColor: lime.withValues(alpha: .18),
      selectedIndex: tab, onDestinationSelected: (v) => setState(() => tab = v),
      destinations: const [
        NavigationDestination(icon: Icon(Icons.home_rounded), label: 'Home'),
        NavigationDestination(icon: Icon(Icons.bar_chart_rounded), label: 'Insights'),
        NavigationDestination(icon: Icon(Icons.flag_rounded), label: 'Goals'),
      ]),
    floatingActionButton: tab == 0 ? FloatingActionButton.extended(
      onPressed: () => _editEntry(), backgroundColor: lime, foregroundColor: navy,
      icon: Icon(Icons.add), label: const Text('Add transaction')) : null);

  bool get _isBirthday => birthDate != null && birthDate!.day == DateTime.now().day && birthDate!.month == DateTime.now().month;

  Widget _home() {
    final shown = entries.where((e) => e.title.toLowerCase().contains(search.toLowerCase()) || e.category.toLowerCase().contains(search.toLowerCase())).toList();
    return ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 90), children: [
      Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        const Text('YOUR MONEY, YOUR RULES', style: TextStyle(color: muted, letterSpacing: 1.5, fontSize: 10, fontWeight: FontWeight.bold)),
        const SizedBox(height: 7),
        Text('Hey, ${profileName.isEmpty ? 'there' : profileName} 👋', style: TextStyle(fontSize: 25, fontWeight: FontWeight.w800)),
        const SizedBox(height: 4),
        Text(_isBirthday ? 'Happy birthday! 🎂 Main character energy today.' : 'Your money, minus the plot twists. Stay iconic.', style: TextStyle(color: muted, fontSize: 12)),
      ]),
      const SizedBox(height: 20),
      Container(padding: const EdgeInsets.all(22), decoration: BoxDecoration(
        gradient: const LinearGradient(begin: Alignment.topLeft, end: Alignment.bottomRight, colors: [Color(0xFF24453F), Color(0xFF142A30), Color(0xFF172238)]),
        borderRadius: BorderRadius.circular(26), border: Border.all(color: lime.withValues(alpha: .24)),
        boxShadow: [BoxShadow(color: lime.withValues(alpha: .06), blurRadius: 28, offset: const Offset(0, 12))]),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          const Text('TOTAL BALANCE', style: const TextStyle(color: Color(0xFFB7C6B7), fontSize: 11, letterSpacing: 1.4)),
          const SizedBox(height: 8),
          AnimatedSwitcher(duration: const Duration(milliseconds: 550),
            switchInCurve: Curves.easeOutBack, switchOutCurve: Curves.easeIn,
            transitionBuilder: (child, animation) => FadeTransition(
              opacity: animation,
              child: ScaleTransition(scale: Tween<double>(begin: .82, end: 1).animate(animation), child: child)),
            child: Text(money(income - spent), key: ValueKey(income - spent),
              style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800))),
          const SizedBox(height: 18), Row(children: [
            Expanded(child: _summary('Income', money(income), lime, Icons.arrow_downward)),
            Expanded(child: _summary('Expenses', money(spent), coral, Icons.arrow_upward)),
          ]),
        ])),
      const SizedBox(height: 22),
      Row(children: [
        Expanded(child: _stat('Income', money(income), lime, Icons.south_west_rounded)),
        const SizedBox(width: 12),
        Expanded(child: _stat('Spent', money(spent), coral, Icons.north_east_rounded)),
      ]),

      const SizedBox(height: 24), const Text('Transactions', style: const TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
      const SizedBox(height: 10),
      TextField(onChanged: (v) => setState(() => search = v), decoration: const InputDecoration(prefixIcon: Icon(Icons.search), hintText: 'Search transactions')),
      const SizedBox(height: 12),
      if (shown.isEmpty) Center(child: Padding(padding: const EdgeInsets.all(24), child: Text(entries.isEmpty ? 'No transactions yet. Your wallet is living off-grid 🌱' : 'No matches. Try another search 🔎', textAlign: TextAlign.center, style: const TextStyle(color: muted)))),
      ...shown.map((e) => _entryTile(e, entries.indexOf(e))),
      const SizedBox(height: 20), const Center(child: Text('Developed by Deekshith Gowda', style: TextStyle(color: muted, fontSize: 12))),
    ]);
  }

  Widget _insights() {
    final totals = <String, double>{};
    for (final e in entries.where((e) => !e.income)) { totals[e.category] = (totals[e.category] ?? 0) + e.amount; }
    final sorted = totals.entries.toList()..sort((a, b) => b.value.compareTo(a.value));
    final max = sorted.isEmpty ? 1.0 : sorted.first.value;
    return ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Spending insights', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6), const Text('The receipts never lie. 👀', style: TextStyle(color: muted)),
      const SizedBox(height: 20),
      _card('Last 7 days', _weeklySpending()),
      const SizedBox(height: 16),
      Row(children: [
        Expanded(child: _stat('Income', money(income), lime, Icons.south_west)),
        const SizedBox(width: 12),
        Expanded(child: _stat('Spent', money(spent), coral, Icons.north_east)),
      ]),
      const SizedBox(height: 20),
      _card('Expenses by category', sorted.isEmpty ? const Text('Add expenses to see your breakdown.', style: const TextStyle(color: muted)) :
        Column(children: sorted.map((item) {
          final pct = spent == 0 ? 0 : (item.value / spent * 100).round();
          return Padding(padding: const EdgeInsets.only(bottom: 17), child: Column(children: [
            Row(children: [Expanded(child: Text(item.key, style: TextStyle(fontWeight: FontWeight.w600))),
              Text('${money(item.value)} · $pct%', style: TextStyle(color: muted, fontSize: 12))]),
            const SizedBox(height: 8), ClipRRect(borderRadius: BorderRadius.circular(20), child: LinearProgressIndicator(
              value: (item.value / max).clamp(0.0, 1.0).toDouble(), minHeight: 9, backgroundColor: navy, valueColor: AlwaysStoppedAnimation(lime))),
          ]));
        }).toList())),
      const SizedBox(height: 16), _card('Money summary', Column(children: [
        _line('Income received', money(income), lime), _line('Expenses recorded', money(spent), coral),
        const Divider(color: muted), _line('Current balance', money(income - spent), Colors.white)])),
    ]);
  }

  Widget _goals() {
    final progress = (goalSaved / goalTarget).clamp(0.0, 1.0).toDouble();
    return ListView(padding: const EdgeInsets.all(20), children: [
      const Text('Savings goals', style: const TextStyle(fontSize: 26, fontWeight: FontWeight.w800)),
      const SizedBox(height: 6), const Text('Future you is already saying thank you. ✨', style: TextStyle(color: muted)),
      const SizedBox(height: 22),
      Container(padding: const EdgeInsets.all(22), decoration: BoxDecoration(
        gradient: const LinearGradient(colors: [Color(0xFF263B36), Color(0xFF172B2B)]),
        borderRadius: BorderRadius.circular(24), border: Border.all(color: lime.withValues(alpha: .22))),
        child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Icon(Icons.flag_rounded, color: lime, size: 32), const SizedBox(height: 14),
          const Text('MY SAVINGS TARGET', style: const TextStyle(color: muted, fontSize: 11, letterSpacing: 1.3)),
          const SizedBox(height: 8), Text(money(goalTarget), style: TextStyle(fontSize: 34, fontWeight: FontWeight.w800)),
          const SizedBox(height: 18), Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
            Text('${money(goalSaved)} saved', style: TextStyle(color: lime, fontWeight: FontWeight.bold)),
            Text('${(progress * 100).round()}%', style: TextStyle(color: muted))]),
          const SizedBox(height: 10), ClipRRect(borderRadius: BorderRadius.circular(20), child: LinearProgressIndicator(
            value: progress, minHeight: 11, backgroundColor: navy, valueColor: AlwaysStoppedAnimation(lime))),
          const SizedBox(height: 10), Text('${money((goalTarget - goalSaved).clamp(0, double.infinity).toDouble())} to go', style: TextStyle(color: muted, fontSize: 12)),
          const SizedBox(height: 18),
          OutlinedButton.icon(onPressed: () => _editNumber('Savings goal', 'Target amount (₹)', goalTarget, (v) => goalTarget = v),
            icon: Icon(Icons.edit_outlined), label: const Text('Edit target'),
            style: OutlinedButton.styleFrom(foregroundColor: lime, side: BorderSide(color: lime))),
          TextButton.icon(onPressed: () => _editNumber('Update savings', 'Amount saved (₹)', goalSaved, (v) => goalSaved = v),
            icon: Icon(Icons.savings_outlined), label: const Text('Update saved amount')),
        ])),
      const SizedBox(height: 18), _card('A quick tip', const Text(
        'Try setting aside a small amount whenever you receive your allowance. Consistency matters more than the size of the first deposit.',
        style: TextStyle(color: muted, height: 1.5))),
      const SizedBox(height: 20), const Center(child: Text('Developed by Deekshith Gowda', style: TextStyle(color: muted, fontSize: 12))),
    ]);
  }


  Widget _weeklySpending() {
    final now = DateTime.now();
    final days = List.generate(7, (i) => DateTime(now.year, now.month, now.day).subtract(Duration(days: 6 - i)));
    final values = days.map((day) => entries.where((e) => !e.income &&
      e.date.year == day.year && e.date.month == day.month && e.date.day == day.day)
      .fold<double>(0, (sum, e) => sum + e.amount)).toList();
    final peak = values.fold<double>(1, (a, b) => a > b ? a : b);
    const labels = ['M', 'T', 'W', 'T', 'F', 'S', 'S'];
    return SizedBox(height: 132, child: Row(crossAxisAlignment: CrossAxisAlignment.end,
      mainAxisAlignment: MainAxisAlignment.spaceAround, children: List.generate(7, (i) {
        final h = values[i] == 0 ? 5.0 : 76 * values[i] / peak;
        return Column(mainAxisAlignment: MainAxisAlignment.end, children: [
          Text(values[i] == 0 ? '—' : money(values[i]), style: TextStyle(color: muted, fontSize: 9)),
          const SizedBox(height: 7),
          Container(width: 24, height: h, decoration: BoxDecoration(
            color: i == 6 ? lime : lime.withValues(alpha: .42),
            borderRadius: BorderRadius.circular(8))),
          const SizedBox(height: 8),
          Text(labels[days[i].weekday - 1], style: TextStyle(color: muted, fontSize: 11)),
        ]);
      })));
  }

  Widget _summary(String label, String value, Color color, IconData icon) => Row(children: [
    Icon(icon, color: color, size: 18), const SizedBox(width: 7),
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: TextStyle(color: muted, fontSize: 11)),
      Text(value, style: TextStyle(fontWeight: FontWeight.bold))])]);

  Widget _entryTile(Entry e, int i) => TweenAnimationBuilder<double>(
    key: ValueKey('${e.title}-${e.date.toIso8601String()}-${e.amount}'),
    tween: Tween<double>(begin: 0, end: 1),
    duration: Duration(milliseconds: 280 + (i.clamp(0, 6) * 55)),
    curve: Curves.easeOutCubic,
    builder: (context, value, child) => Opacity(
      opacity: value,
      child: Transform.translate(
        offset: Offset(0, 14 * (1 - value)),
        child: child,
      ),
    ),
    child: Container(margin: const EdgeInsets.only(bottom: 10),
    padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
    decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(17)),
    child: Row(children: [
      Icon(e.income ? Icons.savings_rounded : Icons.receipt_long_rounded, color: e.income ? lime : coral),
      const SizedBox(width: 10), Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
        Text(e.title, style: TextStyle(fontWeight: FontWeight.w600)),
        Text('${e.income ? 'Source: ' : ''}${e.category} · ${e.date.day}/${e.date.month}', style: TextStyle(color: muted, fontSize: 11))])),
      Text('${e.income ? '+' : '-'}${money(e.amount)}', style: TextStyle(color: e.income ? lime : coral, fontWeight: FontWeight.bold)),
      PopupMenuButton<String>(color: panel, icon: Icon(Icons.more_vert, color: muted, size: 19),
        onSelected: (v) { if (v == 'edit') _editEntry(old: e, index: i); if (v == 'delete') _delete(i); },
        itemBuilder: (_) => const [PopupMenuItem(value: 'edit', child: Text('Edit')), PopupMenuItem(value: 'delete', child: Text('Delete'))]),
    ])));

  Widget _stat(String title, String value, Color color, IconData icon) => Container(padding: const EdgeInsets.all(16),
    decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(18)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Icon(icon, color: color), const SizedBox(height: 12),
      Text(title, style: TextStyle(color: muted, fontSize: 12)),
      Text(value, style: TextStyle(fontSize: 20, fontWeight: FontWeight.bold))]));

  Widget _card(String title, Widget child) => Container(padding: const EdgeInsets.all(18),
    decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(20)),
    child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(title, style: TextStyle(fontSize: 17, fontWeight: FontWeight.bold)),
      const SizedBox(height: 18), child]));

  Widget _line(String title, String value, Color color) => Padding(padding: const EdgeInsets.symmetric(vertical: 7),
    child: Row(children: [Expanded(child: Text(title, style: TextStyle(color: muted))),
      Text(value, style: TextStyle(color: color, fontWeight: FontWeight.bold))]));
}
