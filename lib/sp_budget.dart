import 'package:flutter/material.dart';
import 'package:fl_chart/fl_chart.dart';
import 'package:google_fonts/google_fonts.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'add_transaction_page.dart';
import 'all_transactions_page.dart';

class SPBudgetPage extends StatefulWidget {
  const SPBudgetPage({super.key});

  @override
  State<SPBudgetPage> createState() => _SPBudgetPageState();
}

class _SPBudgetPageState extends State<SPBudgetPage> {
  double totalBalance = 0;
  List<Map<String, dynamic>> transactions = [];

  late final String userId;
  late final DatabaseReference dbRef;
  late final DatabaseReference balanceRef;

  @override
  void initState() {
    super.initState();

    // Get logged-in user
    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception("User not logged in");
    userId = user.uid;

    dbRef = FirebaseDatabase.instance
        .ref()
        .child('budget_entries')
        .child(userId);
    balanceRef = FirebaseDatabase.instance
        .ref()
        .child('total_balance')
        .child(userId);

    // Listen to total balance
    balanceRef.onValue.listen((event) {
      final value = event.snapshot.value;
      setState(() {
        totalBalance = value != null
            ? double.tryParse(value.toString()) ?? 0
            : 0;
      });
    });

    // Listen to transactions
    dbRef.onValue.listen((event) {
      final data = event.snapshot.value as Map<dynamic, dynamic>?;
      if (data != null) {
        final List<Map<String, dynamic>> loaded = data.entries.map((e) {
          final val = e.value as Map<dynamic, dynamic>;
          return {
            'key': e.key,
            'title': val['title'] ?? '',
            'amount': val['amount'] ?? 0,
            'category': val['category'] ?? '',
            'notes': val['notes'] ?? '',
            'date_time':
                val['date_time'] ??
                "${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year} ${DateTime.now().hour}:${DateTime.now().minute}",
          };
        }).toList();
        setState(() {
          transactions = loaded.reversed.toList();
        });
      } else {
        setState(() {
          transactions = [];
        });
      }
    });
  }

  Future<void> _editBalance(bool isAdd) async {
    final controller = TextEditingController();
    showDialog(
      context: context,
      builder: (context) => AlertDialog(
        title: Text(
          isAdd ? "Add Balance" : "Edit Total Balance",
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        content: TextField(
          controller: controller,
          keyboardType: TextInputType.number,
          decoration: InputDecoration(
            hintText: isAdd ? "Enter amount to add" : "Enter new balance",
          ),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: const Text("Cancel"),
          ),
          ElevatedButton(
            onPressed: () {
              final value = double.tryParse(controller.text) ?? 0;
              if (isAdd) {
                balanceRef.set(totalBalance + value);
                // Add as a budget transaction (track only)
                _addTransaction({
                  "title": "Budget Added",
                  "amount": value,
                  "category": "Budget",
                  "notes": "Added balance",
                  "date_time":
                      "${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year} ${DateTime.now().hour}:${DateTime.now().minute}",
                }, subtractFromBalance: false);
              } else {
                balanceRef.set(value);
                // Track as budget edit
                _addTransaction({
                  "title": "Budget Edited",
                  "amount": value,
                  "category": "Budget",
                  "notes": "Edited balance",
                  "date_time":
                      "${DateTime.now().day}/${DateTime.now().month}/${DateTime.now().year} ${DateTime.now().hour}:${DateTime.now().minute}",
                }, subtractFromBalance: false);
              }
              Navigator.pop(context);
            },
            child: const Text("Save"),
          ),
        ],
      ),
    );
  }

  Future<void> _addTransaction(
    Map<String, dynamic> transaction, {
    bool subtractFromBalance = true,
  }) async {
    final key = dbRef.push().key;
    if (key != null) {
      await dbRef.child(key).set(transaction);
      if (subtractFromBalance && (transaction['category'] != "Budget")) {
        balanceRef.set(totalBalance - transaction['amount']);
      }
    }
  }

  Map<String, double> _calculateMonthlyCategoryTotals() {
    final Map<String, double> categoryTotals = {};
    final now = DateTime.now();
    final categories = ["Food", "Transport", "Bills", "Shopping", "Other"];

    for (var t in transactions) {
      if (!categories.contains(t['category'])) continue; // ignore Budget
      final dateTimeStr = t['date_time'] ?? '';
      final parts = dateTimeStr.split(' ')[0].split('/');
      if (parts.length == 3) {
        final month = int.tryParse(parts[1]) ?? 0;
        final year = int.tryParse(parts[2]) ?? 0;
        if (month == now.month && year == now.year) {
          final category = t['category'] ?? 'Other';
          categoryTotals[category] =
              (categoryTotals[category] ?? 0) + t['amount'];
        }
      }
    }

    return categoryTotals;
  }

  @override
  Widget build(BuildContext context) {
    final monthlyCategoryTotals = _calculateMonthlyCategoryTotals();
    final defaultCategories = [
      "Food",
      "Transport",
      "Bills",
      "Shopping",
      "Other",
    ];
    final categoryTotalsComplete = Map.fromIterable(
      defaultCategories,
      key: (e) => e,
      value: (e) => monthlyCategoryTotals[e] ?? 0.0,
    );

    final totalSpent = categoryTotalsComplete.values.reduce(
      (a, b) => a + b == 0 ? 1 : a + b,
    );

    return Scaffold(
      backgroundColor: Colors.white,
      body: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(20.0),
          child: SingleChildScrollView(
            child: Column(
              children: [
                // Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    IconButton(
                      icon: const Icon(
                        Icons.home,
                        color: Colors.black,
                        size: 28,
                      ),
                      onPressed: () => Navigator.pop(context),
                    ),
                    Column(
                      children: [
                        Text(
                          "₱ ${totalBalance.toStringAsFixed(0)}",
                          style: GoogleFonts.poppins(
                            fontSize: 24,
                            fontWeight: FontWeight.w600,
                          ),
                        ),
                        Text(
                          "Total Balance",
                          style: GoogleFonts.poppins(
                            color: Colors.black54,
                            fontSize: 13,
                          ),
                        ),
                      ],
                    ),
                    PopupMenuButton<String>(
                      icon: const Icon(Icons.more_horiz, color: Colors.black),
                      onSelected: (value) {
                        if (value == 'edit') _editBalance(false);
                        if (value == 'add') _editBalance(true);
                      },
                      itemBuilder: (context) => [
                        const PopupMenuItem(
                          value: 'edit',
                          child: Text("Edit Budget"),
                        ),
                        const PopupMenuItem(
                          value: 'add',
                          child: Text("Add Budget"),
                        ),
                      ],
                    ),
                  ],
                ),
                const SizedBox(height: 30),

                // Pie Chart
                Align(
                  alignment: Alignment.centerLeft,
                  child: Text(
                    "Report this month",
                    style: GoogleFonts.poppins(
                      fontSize: 16,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                ),
                const SizedBox(height: 15),
                SizedBox(
                  height: 200,
                  child: PieChart(
                    PieChartData(
                      sections: categoryTotalsComplete.entries.map((e) {
                        final color =
                            Colors.primaries[defaultCategories.indexOf(e.key) %
                                Colors.primaries.length];
                        final percent = (totalSpent == 0
                            ? 0
                            : (e.value / totalSpent) * 100);
                        return PieChartSectionData(
                          color: color,
                          value: e.value,
                          radius: 60,
                          title: e.value == 0
                              ? ""
                              : "${percent.toStringAsFixed(1)}%",
                          titleStyle: GoogleFonts.poppins(
                            color: Colors.white,
                            fontWeight: FontWeight.w600,
                            fontSize: 13,
                          ),
                        );
                      }).toList(),
                      centerSpaceRadius: 35,
                      borderData: FlBorderData(show: false),
                    ),
                  ),
                ),
                const SizedBox(height: 15),

                // Legend
                Column(
                  children: categoryTotalsComplete.entries.map((e) {
                    final color =
                        Colors.primaries[defaultCategories.indexOf(e.key) %
                            Colors.primaries.length];
                    final percent = (totalSpent == 0
                        ? 0
                        : (e.value / totalSpent) * 100);
                    return Padding(
                      padding: const EdgeInsets.symmetric(vertical: 4),
                      child: Row(
                        children: [
                          Container(
                            width: 16,
                            height: 16,
                            decoration: BoxDecoration(
                              color: color,
                              shape: BoxShape.circle,
                            ),
                          ),
                          const SizedBox(width: 10),
                          Expanded(
                            child: Text(
                              e.key,
                              style: GoogleFonts.poppins(
                                fontSize: 14,
                                fontWeight: FontWeight.w500,
                                color: Colors.black87,
                              ),
                            ),
                          ),
                          Text(
                            "₱ ${e.value.toStringAsFixed(0)} (${percent.toStringAsFixed(1)}%)",
                            style: GoogleFonts.poppins(
                              fontSize: 13,
                              fontWeight: FontWeight.w600,
                              color: Colors.black87,
                            ),
                          ),
                        ],
                      ),
                    );
                  }).toList(),
                ),
                const SizedBox(height: 30),

                // Recent Transactions Header
                Row(
                  mainAxisAlignment: MainAxisAlignment.spaceBetween,
                  children: [
                    Text(
                      "Recent transactions",
                      style: GoogleFonts.poppins(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                      ),
                    ),
                    if (transactions.length > 4)
                      TextButton(
                        onPressed: () => Navigator.push(
                          context,
                          MaterialPageRoute(
                            builder: (context) =>
                                AllTransactionsPage(transactions: transactions),
                          ),
                        ),
                        child: Text(
                          "See all",
                          style: GoogleFonts.poppins(
                            color: Colors.blueAccent,
                            fontSize: 13,
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 15),

                // Recent Transactions (max 4)
                transactions.isEmpty
                    ? Text(
                        "No transactions yet.",
                        style: GoogleFonts.poppins(
                          color: Colors.black54,
                          fontSize: 14,
                        ),
                      )
                    : ListView.builder(
                        itemCount: transactions.length > 4
                            ? 4
                            : transactions.length,
                        shrinkWrap: true,
                        physics: const NeverScrollableScrollPhysics(),
                        itemBuilder: (context, index) {
                          final item = transactions[index];
                          return ListTile(
                            leading: Icon(
                              item['category'] == "Budget"
                                  ? Icons.attach_money
                                  : Icons.category,
                              color: item['category'] == "Budget"
                                  ? Colors.green
                                  : Colors.blueAccent,
                            ),
                            title: Text(
                              item['category'] ?? 'Unknown',
                              style: GoogleFonts.poppins(
                                fontWeight: FontWeight.w500,
                              ),
                            ),
                            subtitle: Text(
                              item['date_time'] ?? '',
                              style: GoogleFonts.poppins(
                                color: Colors.black54,
                                fontSize: 12,
                              ),
                            ),
                            trailing: Text(
                              "${item['category'] == "Budget" ? "+" : "-"} ₱ ${item['amount']}",
                              style: GoogleFonts.poppins(
                                color: item['category'] == "Budget"
                                    ? Colors.green
                                    : Colors.redAccent,
                                fontWeight: FontWeight.w600,
                              ),
                            ),
                          );
                        },
                      ),
              ],
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: Colors.blueAccent,
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(
              builder: (context) => AddTransactionPage(
                onSave: (transaction) => _addTransaction(transaction),
              ),
            ),
          );
        },
        child: const Icon(Icons.add, size: 30),
      ),
    );
  }
}
