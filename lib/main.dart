import 'package:flutter/material.dart';

void main() => runApp(const PocketProApp());

const navy = Color(0xFF0B1220);
const panel = Color(0xFF151F30);
const lime = Color(0xFFC5F467);
const muted = Color(0xFF91A0B5);

class PocketProApp extends StatelessWidget {
  const PocketProApp({super.key});

  @override
  Widget build(BuildContext context) => MaterialApp(
    title: 'PocketPro',
    debugShowCheckedModeBanner: false,
    theme: ThemeData(
      brightness: Brightness.dark,
      scaffoldBackgroundColor: navy,
      colorScheme: const ColorScheme.dark(primary: lime, surface: panel),
      useMaterial3: true,
    ),
    home: const DashboardPage(),
  );
}

class Entry {
  Entry(this.title, this.category, this.amount, this.income);
  final String title;
  final String category;
  final double amount;
  final bool income;
}

class DashboardPage extends StatefulWidget {
  const DashboardPage({super.key});
  @override
  State<DashboardPage> createState() => _DashboardPageState();
}

class _DashboardPageState extends State<DashboardPage> {
  final entries = <Entry>[
    Entry('Monthly allowance', 'Income', 5000, true),
    Entry('College lunch', 'Food', 120, false),
    Entry('Bus pass', 'Travel', 450, false),
    Entry('Notebook', 'Education', 85, false),
  ];

  double get income => entries.where((e) => e.income).fold(0, (s, e) => s + e.amount);
  double get spent => entries.where((e) => !e.income).fold(0, (s, e) => s + e.amount);
  String money(double value) => '₹' + value.toStringAsFixed(0);

  Future<void> addEntry() async {
    final title = TextEditingController();
    final amount = TextEditingController();
    String category = 'Food';
    bool isIncome = false;
    await showModalBottomSheet<void>(
      context: context,
      isScrollControlled: true,
      backgroundColor: panel,
      builder: (sheetContext) => StatefulBuilder(
        builder: (context, setSheetState) => Padding(
          padding: EdgeInsets.fromLTRB(20, 24, 20, MediaQuery.of(context).viewInsets.bottom + 24),
          child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('Add transaction', style: TextStyle(fontSize: 22, fontWeight: FontWeight.bold)),
            const SizedBox(height: 16),
            TextField(controller: title, decoration: const InputDecoration(labelText: 'Title')),
            TextField(controller: amount, keyboardType: const TextInputType.numberWithOptions(decimal: true), decoration: const InputDecoration(labelText: 'Amount (₹)')),
            SwitchListTile(contentPadding: EdgeInsets.zero, activeColor: lime, title: const Text('This is income'), value: isIncome, onChanged: (v) => setSheetState(() => isIncome = v)),
            DropdownButtonFormField<String>(
              value: category,
              decoration: const InputDecoration(labelText: 'Category'),
              items: ['Food', 'Travel', 'Education', 'Shopping', 'Bills', 'Other'].map((v) => DropdownMenuItem(value: v, child: Text(v))).toList(),
              onChanged: (v) { if (v != null) setSheetState(() => category = v); },
            ),
            const SizedBox(height: 18),
            SizedBox(width: double.infinity, child: FilledButton(
              style: FilledButton.styleFrom(backgroundColor: lime, foregroundColor: navy),
              onPressed: () {
                final value = double.tryParse(amount.text.trim());
                if (title.text.trim().isEmpty || value == null || value <= 0) {
                  ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('Enter a title and valid amount.')));
                  return;
                }
                setState(() => entries.insert(0, Entry(title.text.trim(), isIncome ? 'Income' : category, value, isIncome)));
                Navigator.pop(sheetContext);
              },
              child: const Text('Save transaction'),
            )),
          ]),
        ),
      ),
    );
    title.dispose();
    amount.dispose();
  }

  @override
  Widget build(BuildContext context) {
    const budget = 3000.0;
    final progress = (spent / budget).clamp(0.0, 1.0);
    return Scaffold(
      appBar: AppBar(
        backgroundColor: navy,
        title: const Row(children: [
          Icon(Icons.account_balance_wallet_rounded, color: lime, size: 30),
          SizedBox(width: 10),
          Text('PocketPro', style: TextStyle(fontWeight: FontWeight.w800)),
        ]),
        actions: [IconButton(onPressed: () {}, icon: const Icon(Icons.notifications_none_rounded, color: muted))],
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: addEntry,
        backgroundColor: lime,
        foregroundColor: navy,
        icon: const Icon(Icons.add),
        label: const Text('Add expense'),
      ),
      body: SafeArea(child: ListView(padding: const EdgeInsets.fromLTRB(20, 12, 20, 100), children: [
        const Text('YOUR MONEY, IN CONTROL', style: TextStyle(color: muted, letterSpacing: 1.5, fontSize: 11, fontWeight: FontWeight.bold)),
        const SizedBox(height: 8),
        const Text('Hey, student 👋', style: TextStyle(fontSize: 27, fontWeight: FontWeight.w800)),
        const SizedBox(height: 20),
        Container(
          padding: const EdgeInsets.all(22),
          decoration: BoxDecoration(
            gradient: const LinearGradient(colors: [Color(0xFF263B36), Color(0xFF172B2B)]),
            borderRadius: BorderRadius.circular(24),
            border: Border.all(color: lime.withOpacity(0.22)),
          ),
          child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
            const Text('TOTAL BALANCE', style: TextStyle(color: Color(0xFFB7C6B7), fontSize: 11, letterSpacing: 1.4)),
            const SizedBox(height: 8),
            Text(money(income - spent), style: const TextStyle(fontSize: 36, fontWeight: FontWeight.w800)),
            const SizedBox(height: 18),
            Row(children: [
              Expanded(child: _summary('Income', money(income), lime, Icons.arrow_downward)),
              Expanded(child: _summary('Expenses', money(spent), const Color(0xFFFFA69B), Icons.arrow_upward)),
            ]),
          ]),
        ),
        const SizedBox(height: 24),
        Row(mainAxisAlignment: MainAxisAlignment.spaceBetween, children: [
          const Text('Monthly budget', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
          Text(money(spent) + ' / ' + money(budget), style: const TextStyle(color: muted, fontSize: 12)),
        ]),
        const SizedBox(height: 12),
        ClipRRect(borderRadius: BorderRadius.circular(20), child: LinearProgressIndicator(value: progress, minHeight: 10, backgroundColor: panel, valueColor: const AlwaysStoppedAnimation(lime))),
        const SizedBox(height: 8),
        Text((progress * 100).round().toString() + '% of your monthly budget used', style: const TextStyle(color: muted, fontSize: 12)),
        const SizedBox(height: 26),
        const Text('Recent transactions', style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold)),
        const SizedBox(height: 12),
        ...entries.map(_entryTile),
        const SizedBox(height: 24),
        const Center(child: Text('Developed by Deekshith Gowda', style: TextStyle(color: muted, fontSize: 12))),
      ])),
    );
  }

  Widget _summary(String label, String value, Color color, IconData icon) => Row(children: [
    Icon(icon, color: color, size: 18),
    const SizedBox(width: 7),
    Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
      Text(label, style: const TextStyle(color: muted, fontSize: 11)),
      Text(value, style: const TextStyle(fontWeight: FontWeight.bold)),
    ]),
  ]);

  Widget _entryTile(Entry entry) {
    final color = entry.income ? lime : const Color(0xFFFFA69B);
    return Container(
      margin: const EdgeInsets.only(bottom: 10),
      padding: const EdgeInsets.all(14),
      decoration: BoxDecoration(color: panel, borderRadius: BorderRadius.circular(18)),
      child: Row(children: [
        Icon(entry.income ? Icons.savings_rounded : Icons.receipt_long_rounded, color: color),
        const SizedBox(width: 12),
        Expanded(child: Column(crossAxisAlignment: CrossAxisAlignment.start, children: [
          Text(entry.title, style: const TextStyle(fontWeight: FontWeight.w600)),
          Text(entry.category, style: const TextStyle(color: muted, fontSize: 12)),
        ])),
        Text((entry.income ? '+' : '-') + money(entry.amount), style: TextStyle(color: color, fontWeight: FontWeight.bold)),
      ]),
    );
  }
}
