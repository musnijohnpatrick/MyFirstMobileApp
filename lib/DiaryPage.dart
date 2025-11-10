import 'dart:async';
import 'dart:convert'; // For Base64 decoding
import 'package:flutter/material.dart';
import 'AddEntryPage.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';

class DiaryPage extends StatefulWidget {
  const DiaryPage({super.key});

  @override
  State<DiaryPage> createState() => _DiaryPageState();
}

class _DiaryPageState extends State<DiaryPage> {
  late final String userId;
  List<Map<String, String>> _diaryEntries = [];
  List<Map<String, String>> _filteredEntries = [];
  final TextEditingController _searchController = TextEditingController();

  late final DatabaseReference _dbRef;
  late StreamSubscription<DatabaseEvent> _dbSubscription;

  @override
  void initState() {
    super.initState();

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('User not logged in');
    userId = user.uid;

    _dbRef = FirebaseDatabase.instance
        .ref()
        .child('diary_entries')
        .child(userId);
    _filteredEntries = _diaryEntries;

    // Listen for changes in Firebase Realtime Database
    _dbSubscription = _dbRef.onValue.listen((event) {
      final data = event.snapshot.value as Map<dynamic, dynamic>?;

      if (!mounted) return;

      if (data != null) {
        final entries = data.entries
            .map<Map<String, String>>((e) {
              final value = e.value as Map<dynamic, dynamic>;
              return {
                'key': e.key ?? '',
                'title': value['title'] ?? '',
                'date': value['date'] ?? '',
                'text': value['text'] ?? '',
                'image': value['image'] ?? '', // Base64 string
              };
            })
            .toList()
            .reversed
            .toList(); // newest first

        // Remove duplicates
        final uniqueEntries = <String, Map<String, String>>{};
        for (var entry in entries) {
          uniqueEntries[entry['key']!] = entry;
        }

        setState(() {
          _diaryEntries = uniqueEntries.values.toList();
          _filteredEntries = _applySearch(_searchController.text);
        });
      } else {
        setState(() {
          _diaryEntries = [];
          _filteredEntries = [];
        });
      }
    });

    _searchController.addListener(() {
      if (!mounted) return;
      setState(() {
        _filteredEntries = _applySearch(_searchController.text);
      });
    });
  }

  @override
  void dispose() {
    _dbSubscription.cancel();
    _searchController.dispose();
    super.dispose();
  }

  List<Map<String, String>> _applySearch(String query) {
    if (query.isEmpty) return _diaryEntries;
    return _diaryEntries
        .where(
          (entry) =>
              entry['title']!.toLowerCase().contains(query.toLowerCase()),
        )
        .toList();
  }

  void _editEntry(Map<String, String> entry, Map<String, String> updatedEntry) {
    final key = entry['key'];
    if (key != null && key.isNotEmpty) {
      _dbRef.child(key).update(updatedEntry);
    }
  }

  void _deleteEntry(Map<String, String> entry) {
    final key = entry['key'];
    if (key != null && key.isNotEmpty) {
      _dbRef.child(key).remove();
    }
  }

  void _showEntryScreen(Map<String, String> entry) {
    final titleController = TextEditingController(text: entry['title']);
    final textController = TextEditingController(text: entry['text']);

    Navigator.push(
      context,
      MaterialPageRoute(
        builder: (context) => Scaffold(
          appBar: AppBar(
            title: const Text('View / Edit Entry'),
            actions: [
              IconButton(
                icon: const Icon(Icons.delete),
                onPressed: () {
                  _deleteEntry(entry);
                  Navigator.pop(context);
                },
              ),
              IconButton(
                icon: const Icon(Icons.save),
                onPressed: () {
                  final updatedEntry = {
                    'title': titleController.text,
                    'text': textController.text,
                    'date': entry['date']!,
                    'image': entry['image'] ?? '',
                  };
                  _editEntry(entry, updatedEntry);
                  Navigator.pop(context);
                },
              ),
            ],
          ),
          body: Padding(
            padding: const EdgeInsets.all(16),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text(
                  'Title:',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                TextField(
                  controller: titleController,
                  decoration: const InputDecoration(hintText: 'Enter title'),
                ),
                const SizedBox(height: 16),
                const Text(
                  'Date:',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                TextField(
                  controller: TextEditingController(text: entry['date']),
                  enabled: false,
                ),
                const SizedBox(height: 16),
                const Text(
                  'Diary Text:',
                  style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
                ),
                Expanded(
                  child: SingleChildScrollView(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        TextField(
                          controller: textController,
                          maxLines: null,
                          decoration: const InputDecoration(
                            border: OutlineInputBorder(),
                            alignLabelWithHint: true,
                          ),
                        ),
                        const SizedBox(height: 16),
                        if (entry['image'] != null &&
                            entry['image']!.isNotEmpty) ...[
                          const Text(
                            'Attached Photo:',
                            style: TextStyle(fontWeight: FontWeight.bold),
                          ),
                          const SizedBox(height: 8),
                          Image.memory(
                            base64Decode(entry['image']!),
                            height: 150,
                            fit: BoxFit.cover,
                          ),
                        ],
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        centerTitle: true,
        title: Row(
          mainAxisSize: MainAxisSize.min,
          children: [
            Image.asset('images/logo.png', height: 70),
            const Text(
              'DIARY',
              style: TextStyle(fontSize: 30, fontWeight: FontWeight.bold),
            ),
          ],
        ),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(60),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 12),
            child: TextField(
              controller: _searchController,
              decoration: InputDecoration(
                hintText: 'Search diary title/s...',
                prefixIcon: const Icon(Icons.search),
                filled: true,
                fillColor: Colors.transparent,
                contentPadding: const EdgeInsets.symmetric(
                  vertical: 0,
                  horizontal: 20,
                ),
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(30),
                  borderSide: BorderSide.none,
                ),
              ),
            ),
          ),
        ),
      ),
      body: Stack(
        children: [
          Container(
            decoration: const BoxDecoration(
              image: DecorationImage(
                image: AssetImage('images/bg-diary.png'),
                fit: BoxFit.cover,
              ),
            ),
          ),
          Padding(
            padding: const EdgeInsets.all(16.0),
            child: _filteredEntries.isEmpty
                ? const Center(
                    child: Text(
                      'No diary entries found.',
                      style: TextStyle(fontSize: 20, color: Color(0xFF032B4E)),
                    ),
                  )
                : ListView.builder(
                    itemCount: _filteredEntries.length,
                    itemBuilder: (context, index) {
                      final entry = _filteredEntries[index];
                      return Container(
                        margin: const EdgeInsets.symmetric(vertical: 8),
                        decoration: BoxDecoration(
                          border: Border.all(
                            color: const Color(0xFF032B4E),
                            width: 2.0,
                          ),
                          color: Colors.white.withOpacity(0.9),
                        ),
                        child: ListTile(
                          onTap: () => _showEntryScreen(entry),
                          title: Text(
                            entry['title']!,
                            style: const TextStyle(
                              fontSize: 30,
                              fontWeight: FontWeight.bold,
                            ),
                          ),
                          subtitle: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(
                                entry['date']!,
                                style: const TextStyle(
                                  fontSize: 20,
                                  color: Colors.grey,
                                ),
                              ),
                              const SizedBox(height: 10),
                              Text(
                                entry['text']!,
                                style: const TextStyle(fontSize: 20),
                              ),
                              if (entry['image'] != null &&
                                  entry['image']!.isNotEmpty) ...[
                                const SizedBox(height: 10),
                                Image.memory(
                                  base64Decode(entry['image']!),
                                  height: 150,
                                  fit: BoxFit.cover,
                                ),
                              ],
                            ],
                          ),
                        ),
                      );
                    },
                  ),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        backgroundColor: const Color(0xFF032B4E),
        foregroundColor: Colors.white,
        onPressed: () async {
          await Navigator.push(
            context,
            MaterialPageRoute(builder: (_) => const AddEntryPage()),
          );
        },
        child: const Icon(Icons.add),
      ),
    );
  }
}
