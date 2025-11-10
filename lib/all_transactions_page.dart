import 'package:flutter/material.dart';
import 'package:google_fonts/google_fonts.dart';

class AllTransactionsPage extends StatelessWidget {
  final List<Map<String, dynamic>> transactions;

  const AllTransactionsPage({super.key, required this.transactions});

  void _showNotes(BuildContext context, String notes) {
    showDialog(
      context: context,
      builder: (_) => AlertDialog(
        title: Text(
          "Transaction Notes",
          style: GoogleFonts.poppins(fontWeight: FontWeight.w600),
        ),
        content: Text(
          notes.isNotEmpty ? notes : "No notes",
          style: GoogleFonts.poppins(),
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context),
            child: Text(
              "Close",
              style: GoogleFonts.poppins(color: Colors.blueAccent),
            ),
          ),
        ],
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(
          "All Transactions",
          style: GoogleFonts.poppins(
            fontWeight: FontWeight.w600,
            color: Colors.black,
          ),
        ),
        backgroundColor: Colors.white,
        foregroundColor: Colors.black,
        elevation: 1,
      ),
      body: transactions.isEmpty
          ? Center(
              child: Text(
                "No transactions yet.",
                style: GoogleFonts.poppins(color: Colors.black54),
              ),
            )
          : ListView.builder(
              itemCount: transactions.length,
              itemBuilder: (context, index) {
                final item = transactions[index];
                return ListTile(
                  leading: const Icon(Icons.category, color: Colors.blueAccent),
                  title: Text(
                    item['category'] ?? 'Unknown',
                    style: GoogleFonts.poppins(
                      color: Colors.black,
                      fontWeight: FontWeight.w500,
                    ),
                  ),
                  subtitle: Text(
                    item['date_time'] ??
                        "${item['date']} 00:00", // fallback if time not stored
                    style: GoogleFonts.poppins(
                      color: Colors.black54,
                      fontSize: 12,
                    ),
                  ),
                  trailing: Text(
                    "- ₱ ${item['amount']}",
                    style: GoogleFonts.poppins(
                      color: Colors.redAccent,
                      fontWeight: FontWeight.w600,
                    ),
                  ),
                  onTap: () => _showNotes(context, item['notes'] ?? ''),
                );
              },
            ),
    );
  }
}
