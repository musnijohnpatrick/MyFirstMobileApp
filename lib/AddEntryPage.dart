import 'dart:io' show File; // For mobile
import 'dart:typed_data'; // For web
import 'dart:convert'; // For Base64 encoding
import 'package:flutter/foundation.dart';
import 'package:flutter/material.dart';
import 'package:image_picker/image_picker.dart';
import 'package:intl/intl.dart';
import 'package:firebase_database/firebase_database.dart';
import 'package:firebase_auth/firebase_auth.dart';

class AddEntryPage extends StatefulWidget {
  final Map<String, String>? existingEntry; // If editing an existing entry

  const AddEntryPage({super.key, this.existingEntry});

  @override
  State<AddEntryPage> createState() => _AddEntryPageState();
}

class _AddEntryPageState extends State<AddEntryPage> {
  final TextEditingController _titleController = TextEditingController();
  final TextEditingController _dateController = TextEditingController();
  final TextEditingController _textController = TextEditingController();

  File? _selectedImageFile; // For mobile
  Uint8List? _selectedImageBytes; // For web
  String? _existingImageBase64; // For editing existing image

  late final DatabaseReference _dbRef;
  late final String userId;

  bool get isEditing => widget.existingEntry != null;

  @override
  void initState() {
    super.initState();
    final now = DateTime.now();
    _dateController.text = _getCurrentDate(now);

    final user = FirebaseAuth.instance.currentUser;
    if (user == null) throw Exception('User not logged in');
    userId = user.uid;

    _dbRef = FirebaseDatabase.instance
        .ref()
        .child('diary_entries')
        .child(userId);

    if (isEditing) {
      final entry = widget.existingEntry!;
      _titleController.text = entry['title'] ?? '';
      _dateController.text = entry['date'] ?? _getCurrentDate(now);
      _textController.text = entry['text'] ?? '';
      _existingImageBase64 = entry['image'];
    }
  }

  String _getCurrentDate(DateTime dt) {
    return DateFormat('yyyy-MM-dd').format(dt);
  }

  Future<void> _saveEntry() async {
    final title = _titleController.text.trim();
    final date = _dateController.text.trim();
    final text = _textController.text.trim();

    if (title.isEmpty || date.isEmpty || text.isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('All fields must be filled!')),
      );
      return;
    }

    // Decide which image to save
    String imageData = '';
    if (_selectedImageBytes != null) {
      imageData = base64Encode(_selectedImageBytes!);
    } else if (_selectedImageFile != null) {
      final bytes = await _selectedImageFile!.readAsBytes();
      imageData = base64Encode(bytes);
    } else if (_existingImageBase64 != null) {
      imageData = _existingImageBase64!;
    }

    final entry = {
      'title': title,
      'date': date,
      'text': text,
      'image': imageData,
    };

    try {
      if (isEditing && widget.existingEntry != null) {
        final key = widget.existingEntry!['key'];
        if (key != null) {
          await _dbRef.child(key).update(entry);
        }
      } else {
        final key = _dbRef.push().key;
        if (key != null) {
          await _dbRef.child(key).set(entry);
        }
      }

      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Diary entry saved successfully!')),
      );
      Navigator.pop(context);
    } catch (e) {
      ScaffoldMessenger.of(
        context,
      ).showSnackBar(SnackBar(content: Text('Error saving entry: $e')));
    }
  }

  Future<void> _pickImage() async {
    final picker = ImagePicker();
    final picked = await picker.pickImage(source: ImageSource.gallery);
    if (picked != null) {
      setState(() {
        if (kIsWeb) {
          picked.readAsBytes().then((bytes) {
            _selectedImageBytes = bytes;
            _selectedImageFile = null;
          });
        } else {
          _selectedImageFile = File(picked.path);
          _selectedImageBytes = null;
        }
        _existingImageBase64 = null; // Clear existing image if replaced
      });
    }
  }

  void _removeImage() {
    setState(() {
      _selectedImageBytes = null;
      _selectedImageFile = null;
      _existingImageBase64 = null;
    });
  }

  Widget _buildImagePreview() {
    if (_selectedImageBytes != null) {
      return Image.memory(_selectedImageBytes!, height: 150, fit: BoxFit.cover);
    } else if (_selectedImageFile != null) {
      return Image.file(_selectedImageFile!, height: 150, fit: BoxFit.cover);
    } else if (_existingImageBase64 != null) {
      return Image.memory(
        base64Decode(_existingImageBase64!),
        height: 150,
        fit: BoxFit.cover,
      );
    }
    return const SizedBox();
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Diary Entry' : 'Add Diary Entry'),
        actions: [
          TextButton(
            onPressed: _saveEntry,
            child: const Text(
              'SAVE',
              style: TextStyle(
                color: Colors.black,
                fontWeight: FontWeight.bold,
              ),
            ),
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
              controller: _titleController,
              decoration: const InputDecoration(hintText: 'Enter title'),
            ),
            const SizedBox(height: 16),
            const Text(
              'Date:',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            TextField(
              controller: _dateController,
              enabled: false,
              decoration: const InputDecoration(),
            ),
            const SizedBox(height: 16),
            const Text(
              'Diary Text:',
              style: TextStyle(fontSize: 18, fontWeight: FontWeight.bold),
            ),
            Expanded(
              child: TextField(
                controller: _textController,
                maxLines: null,
                decoration: const InputDecoration(
                  border: OutlineInputBorder(),
                  alignLabelWithHint: true,
                ),
              ),
            ),
            const SizedBox(height: 16),
            if (_selectedImageBytes != null ||
                _selectedImageFile != null ||
                _existingImageBase64 != null) ...[
              Row(
                mainAxisAlignment: MainAxisAlignment.spaceBetween,
                children: [
                  const Text(
                    'Attached Photo:',
                    style: TextStyle(fontWeight: FontWeight.bold),
                  ),
                  IconButton(
                    onPressed: _removeImage,
                    icon: const Icon(Icons.delete, color: Colors.red),
                  ),
                ],
              ),
              _buildImagePreview(),
            ],
          ],
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _pickImage,
        child: const Icon(Icons.add_a_photo),
      ),
    );
  }
}
