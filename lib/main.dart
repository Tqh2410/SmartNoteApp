import 'dart:convert';
import 'dart:ui';

import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_staggered_grid_view/flutter_staggered_grid_view.dart';
import 'package:image_picker/image_picker.dart';
import 'package:shared_preferences/shared_preferences.dart';

void main() {
  runApp(const SmartNoteApp());
}

class SmartNoteApp extends StatelessWidget {
  const SmartNoteApp({super.key});

  @override
  Widget build(BuildContext context) {
    return MaterialApp(
      debugShowCheckedModeBanner: false,
      title: 'Smart Note',
      theme: ThemeData(
        colorScheme: ColorScheme.fromSeed(seedColor: Colors.deepPurple),
        useMaterial3: true,
        scaffoldBackgroundColor: const Color(0xFFF5F5F5),
      ),
      home: const HomeScreen(),
    );
  }
}

class Note {
  final String id;
  String title;
  String content;
  DateTime lastModified;
  List<Attachment> attachments;

  Note({
    required this.id,
    required this.title,
    required this.content,
    required this.lastModified,
    required this.attachments,
  });

  factory Note.createNew() {
    final now = DateTime.now();
    return Note(
      id: now.microsecondsSinceEpoch.toString(),
      title: '',
      content: '',
      lastModified: now,
      attachments: <Attachment>[],
    );
  }

  factory Note.fromJson(Map<String, dynamic> json) {
    final List<dynamic>? attachmentsJson =
        json['attachments'] as List<dynamic>?;
    return Note(
      id: json['id'] as String,
      title: json['title'] as String? ?? '',
      content: json['content'] as String? ?? '',
      lastModified: DateTime.parse(json['lastModified'] as String),
      attachments: attachmentsJson == null
          ? <Attachment>[]
          : attachmentsJson
                .map((e) => Attachment.fromJson(e as Map<String, dynamic>))
                .toList(),
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'title': title,
      'content': content,
      'lastModified': lastModified.toIso8601String(),
      'attachments': attachments.map((a) => a.toJson()).toList(),
    };
  }
}

enum AttachmentType { image, file }

class Attachment {
  final String id;
  final String name;
  final String path;
  final AttachmentType type;
  final String? base64Data;

  const Attachment({
    required this.id,
    required this.name,
    required this.path,
    required this.type,
    this.base64Data,
  });

  factory Attachment.fromJson(Map<String, dynamic> json) {
    final String typeString = json['type'] as String? ?? 'file';
    final AttachmentType type = typeString == 'image'
        ? AttachmentType.image
        : AttachmentType.file;
    return Attachment(
      id: json['id'] as String,
      name: json['name'] as String? ?? '',
      path: json['path'] as String? ?? '',
      type: type,
      base64Data: json['base64Data'] as String?,
    );
  }

  Map<String, dynamic> toJson() {
    return {
      'id': id,
      'name': name,
      'path': path,
      'type': type == AttachmentType.image ? 'image' : 'file',
      'base64Data': base64Data,
    };
  }
}

class HomeScreen extends StatefulWidget {
  const HomeScreen({super.key});

  @override
  State<HomeScreen> createState() => _HomeScreenState();
}

class _HomeScreenState extends State<HomeScreen> {
  static const String _storageKey = 'notes';

  static const List<Color> _cardColors = [
    Color(0xFFFFF3E0), // soft orange
    Color(0xFFE3F2FD), // soft blue
    Color(0xFFF3E5F5), // soft purple
    Color(0xFFE8F5E9), // soft green
    Color(0xFFFFEBEE), // soft red
  ];

  List<Note> _notes = [];
  String _searchQuery = '';
  bool _isLoading = true;

  @override
  void initState() {
    super.initState();
    _loadNotes();
  }

  Future<void> _loadNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final jsonString = prefs.getString(_storageKey);
    if (jsonString != null && jsonString.isNotEmpty) {
      try {
        final List<dynamic> decoded = jsonDecode(jsonString) as List<dynamic>;
        _notes = decoded
            .map((e) => Note.fromJson(e as Map<String, dynamic>))
            .toList();
      } catch (_) {
        _notes = [];
      }
    }
    setState(() {
      _isLoading = false;
    });
  }

  Future<void> _saveNotes() async {
    final prefs = await SharedPreferences.getInstance();
    final listJson = _notes.map((e) => e.toJson()).toList();
    final jsonString = jsonEncode(listJson);
    await prefs.setString(_storageKey, jsonString);
  }

  List<Note> get _filteredNotes {
    if (_searchQuery.trim().isEmpty) {
      return _notes;
    }
    final query = _searchQuery.toLowerCase();
    return _notes
        .where(
          (n) =>
              n.title.toLowerCase().contains(query) ||
              n.content.toLowerCase().contains(query),
        )
        .toList();
  }

  Future<void> _openNewNote() async {
    final newNote = Note.createNew();
    final result = await Navigator.push<Note>(
      context,
      MaterialPageRoute(
        builder: (_) => NoteEditScreen(note: newNote, isNew: true),
      ),
    );

    if (!mounted) return;

    if (result != null &&
        (result.title.trim().isNotEmpty ||
            result.content.trim().isNotEmpty ||
            result.attachments.isNotEmpty)) {
      setState(() {
        _notes.insert(0, result);
      });
      await _saveNotes();
    }
  }

  Future<void> _openExistingNote(Note note) async {
    final result = await Navigator.push<Note>(
      context,
      MaterialPageRoute(
        builder: (_) => NoteEditScreen(note: note, isNew: false),
      ),
    );

    if (!mounted) return;

    if (result != null) {
      setState(() {
        final index = _notes.indexWhere((n) => n.id == result.id);
        if (index != -1) {
          _notes[index] = result;
        }
      });
      await _saveNotes();
    }
  }

  Future<void> _deleteNoteById(String id) async {
    setState(() {
      _notes.removeWhere((n) => n.id == id);
    });
    await _saveNotes();
  }

  String _formatDateTime(DateTime dt) {
    String two(int v) => v.toString().padLeft(2, '0');
    final d = two(dt.day);
    final m = two(dt.month);
    final y = dt.year.toString();
    final h = two(dt.hour);
    final min = two(dt.minute);
    return '$d/$m/$y $h:$min';
  }

  Color _colorForNote(Note note) {
    final index = note.id.hashCode.abs() % _cardColors.length;
    return _cardColors[index];
  }

  bool _noteHasImage(Note note) {
    return note.attachments.any((a) => a.type == AttachmentType.image);
  }

  bool _noteHasFile(Note note) {
    return note.attachments.any((a) => a.type == AttachmentType.file);
  }

  @override
  Widget build(BuildContext context) {
    final filtered = _filteredNotes;

    return Scaffold(
      extendBodyBehindAppBar: true,
      appBar: AppBar(
        title: const Text('Smart Note - Triệu Quang Hoàng - 2351060449'),
        centerTitle: true,
        elevation: 0,
        backgroundColor: Colors.transparent,
        flexibleSpace: Container(
          decoration: const BoxDecoration(
            gradient: LinearGradient(
              colors: [Color(0xFF5B86E5), Color(0xFF36D1DC)],
              begin: Alignment.topLeft,
              end: Alignment.bottomRight,
            ),
          ),
        ),
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openNewNote,
        child: const Icon(Icons.add),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFFF5F7FA), Color(0xFFE4ECF5)],
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
          ),
        ),
        child: SafeArea(
          child: Column(
            children: [
              Padding(
                padding: const EdgeInsets.all(12.0),
                child: ClipRRect(
                  borderRadius: BorderRadius.circular(24),
                  child: BackdropFilter(
                    filter: ImageFilter.blur(sigmaX: 10, sigmaY: 10),
                    child: Container(
                      decoration: BoxDecoration(
                        color: Colors.white.withOpacity(0.85),
                        borderRadius: BorderRadius.circular(24),
                        border: Border.all(
                          color: Colors.black.withOpacity(0.05),
                          width: 1,
                        ),
                      ),
                      child: TextField(
                        decoration: const InputDecoration(
                          hintText: 'Tìm kiếm ghi chú...',
                          prefixIcon: Icon(Icons.search, color: Colors.grey),
                          border: InputBorder.none,
                          contentPadding: EdgeInsets.symmetric(
                            vertical: 12,
                            horizontal: 16,
                          ),
                        ),
                        style: const TextStyle(color: Colors.black87),
                        cursorColor: Colors.black87,
                        onChanged: (value) {
                          setState(() {
                            _searchQuery = value;
                          });
                        },
                      ),
                    ),
                  ),
                ),
              ),
              Expanded(
                child: _isLoading
                    ? const Center(child: CircularProgressIndicator())
                    : filtered.isEmpty
                    ? _buildEmptyState()
                    : Padding(
                        padding: const EdgeInsets.symmetric(
                          horizontal: 8,
                          vertical: 4,
                        ),
                        child: MasonryGridView.count(
                          crossAxisCount: 2,
                          mainAxisSpacing: 8,
                          crossAxisSpacing: 8,
                          itemCount: filtered.length,
                          itemBuilder: (context, index) {
                            final note = filtered[index];
                            return _buildDismissibleNoteCard(note);
                          },
                        ),
                      ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _buildEmptyState() {
    return Center(
      child: Column(
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Opacity(
            opacity: 0.3,
            child: Icon(
              Icons.note_alt_outlined,
              size: 120,
              color: Colors.deepPurple.shade300,
            ),
          ),
          const SizedBox(height: 16),
          Text(
            'Bạn chưa có ghi chú nào!',
            textAlign: TextAlign.center,
            style: TextStyle(
              color: Colors.deepPurple.shade400,
              fontWeight: FontWeight.w600,
            ),
          ),
        ],
      ),
    );
  }

  Widget _buildDismissibleNoteCard(Note note) {
    return Dismissible(
      key: ValueKey(note.id),
      direction: DismissDirection.endToStart,
      background: Container(
        decoration: BoxDecoration(
          color: Colors.red,
          borderRadius: BorderRadius.circular(16),
        ),
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.symmetric(horizontal: 20),
        child: const Icon(Icons.delete, color: Colors.white),
      ),
      confirmDismiss: (direction) async {
        final shouldDelete = await showDialog<bool>(
          context: context,
          builder: (context) {
            return AlertDialog(
              title: const Text('Xác nhận xóa'),
              content: const Text(
                'Bạn có chắc chắn muốn xóa ghi chú này không?',
              ),
              actions: [
                TextButton(
                  onPressed: () => Navigator.of(context).pop(false),
                  child: const Text('Hủy'),
                ),
                TextButton(
                  onPressed: () => Navigator.of(context).pop(true),
                  child: const Text('OK'),
                ),
              ],
            );
          },
        );
        if (shouldDelete == true) {
          await _deleteNoteById(note.id);
          return true;
        }
        return false;
      },
      child: GestureDetector(
        onTap: () => _openExistingNote(note),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(16),
          child: BackdropFilter(
            filter: ImageFilter.blur(sigmaX: 8, sigmaY: 8),
            child: Container(
              decoration: BoxDecoration(
                color: _colorForNote(note).withOpacity(0.95),
                borderRadius: BorderRadius.circular(16),
                border: Border.all(
                  color: Colors.black.withOpacity(0.05),
                  width: 1,
                ),
              ),
              child: Padding(
                padding: const EdgeInsets.all(12.0),
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    if (note.title.trim().isNotEmpty) ...[
                      Text(
                        note.title.trim(),
                        maxLines: 1,
                        overflow: TextOverflow.ellipsis,
                        style: const TextStyle(
                          fontWeight: FontWeight.bold,
                          fontSize: 16,
                          color: Colors.black87,
                        ),
                      ),
                      const SizedBox(height: 8),
                    ],
                    Builder(
                      builder: (context) {
                        final hasText = note.content.trim().isNotEmpty;
                        final firstImageAttachment = note.attachments
                            .firstWhere(
                              (a) => a.type == AttachmentType.image,
                              orElse: () => const Attachment(
                                id: '',
                                name: '',
                                path: '',
                                type: AttachmentType.image,
                              ),
                            );

                        // Nếu không có nội dung text nhưng có ảnh thì hiển thị ảnh làm nội dung
                        if (!hasText && firstImageAttachment.id.isNotEmpty) {
                          if (firstImageAttachment.base64Data == null ||
                              firstImageAttachment.base64Data!.isEmpty) {
                            return const SizedBox.shrink();
                          }
                          return ClipRRect(
                            borderRadius: BorderRadius.circular(12),
                            child: AspectRatio(
                              aspectRatio: 4 / 3,
                              child: Image.memory(
                                base64Decode(firstImageAttachment.base64Data!),
                                fit: BoxFit.cover,
                                errorBuilder: (context, _, __) {
                                  return Container(
                                    color: Colors.grey.shade300,
                                    alignment: Alignment.center,
                                    child: const Icon(
                                      Icons.broken_image,
                                      color: Colors.grey,
                                    ),
                                  );
                                },
                              ),
                            ),
                          );
                        }

                        return Text(
                          hasText ? note.content.trim() : '(Không có nội dung)',
                          maxLines: 3,
                          overflow: TextOverflow.ellipsis,
                          style: const TextStyle(color: Colors.black87),
                        );
                      },
                    ),
                    const SizedBox(height: 12),
                    Row(
                      mainAxisAlignment: MainAxisAlignment.spaceBetween,
                      children: [
                        if (note.attachments.isNotEmpty)
                          Row(
                            children: [
                              if (_noteHasImage(note))
                                const Icon(
                                  Icons.image,
                                  size: 16,
                                  color: Colors.black54,
                                ),
                              if (_noteHasFile(note)) ...[
                                const SizedBox(width: 4),
                                const Icon(
                                  Icons.attach_file,
                                  size: 16,
                                  color: Colors.black54,
                                ),
                              ],
                              const SizedBox(width: 4),
                              Text(
                                '${note.attachments.length}',
                                style: TextStyle(
                                  fontSize: 11,
                                  color: Colors.black.withOpacity(0.6),
                                ),
                              ),
                            ],
                          ),
                        Text(
                          _formatDateTime(note.lastModified),
                          style: TextStyle(
                            fontSize: 11,
                            color: Colors.black.withOpacity(0.6),
                            fontWeight: FontWeight.w500,
                          ),
                        ),
                      ],
                    ),
                  ],
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}

class NoteEditScreen extends StatefulWidget {
  final Note note;
  final bool isNew;

  const NoteEditScreen({super.key, required this.note, required this.isNew});

  @override
  State<NoteEditScreen> createState() => _NoteEditScreenState();
}

class _NoteEditScreenState extends State<NoteEditScreen> {
  late final TextEditingController _titleController;
  late final TextEditingController _contentController;
  late final ImagePicker _imagePicker;
  late List<Attachment> _attachments;

  @override
  void initState() {
    super.initState();
    _titleController = TextEditingController(text: widget.note.title);
    _contentController = TextEditingController(text: widget.note.content);
    _imagePicker = ImagePicker();
    _attachments = List<Attachment>.from(widget.note.attachments);
  }

  @override
  void dispose() {
    _titleController.dispose();
    _contentController.dispose();
    super.dispose();
  }

  Future<bool> _handleWillPop() async {
    _autoSaveAndPop();
    return false;
  }

  void _autoSaveAndPop() {
    final title = _titleController.text;
    final content = _contentController.text;

    if (title.trim().isEmpty &&
        content.trim().isEmpty &&
        _attachments.isEmpty &&
        widget.isNew) {
      Navigator.of(context).pop<Note?>(null);
      return;
    }

    final updatedNote = Note(
      id: widget.note.id,
      title: title,
      content: content,
      lastModified: DateTime.now(),
      attachments: _attachments,
    );

    Navigator.of(context).pop<Note>(updatedNote);
  }

  String _fileNameFromPath(String path) {
    if (path.isEmpty) return '';
    final normalized = path.replaceAll('\\', '/');
    final int slashIndex = normalized.lastIndexOf('/');
    if (slashIndex == -1) return normalized;
    return normalized.substring(slashIndex + 1);
  }

  Future<void> _pickImage() async {
    final XFile? image = await _imagePicker.pickImage(
      source: ImageSource.gallery,
    );
    if (image == null) return;

    final String name = _fileNameFromPath(image.path);
    final String base64Data = base64Encode(await image.readAsBytes());
    final Attachment attachment = Attachment(
      id: DateTime.now().microsecondsSinceEpoch.toString(),
      name: name.isEmpty ? 'Ảnh đính kèm' : name,
      path: image.path,
      type: AttachmentType.image,
      base64Data: base64Data,
    );

    setState(() {
      _attachments.add(attachment);
    });
  }

  Future<void> _pickFiles() async {
    final FilePickerResult? result = await FilePicker.platform.pickFiles(
      allowMultiple: true,
      type: FileType.any,
      withData: true,
    );
    if (result == null) return;

    final List<Attachment> newAttachments = [];
    for (final PlatformFile file in result.files) {
      final String path = file.path ?? '';
      String? base64Data;
      if (file.bytes != null && file.bytes!.isNotEmpty) {
        base64Data = base64Encode(file.bytes!);
      }
      newAttachments.add(
        Attachment(
          id: DateTime.now().microsecondsSinceEpoch.toString(),
          name: file.name,
          path: path,
          type: AttachmentType.file,
          base64Data: base64Data,
        ),
      );
    }

    if (newAttachments.isEmpty) return;

    setState(() {
      _attachments.addAll(newAttachments);
    });
  }

  void _removeAttachment(String id) {
    setState(() {
      _attachments.removeWhere((a) => a.id == id);
    });
  }

  @override
  Widget build(BuildContext context) {
    return WillPopScope(
      onWillPop: _handleWillPop,
      child: Scaffold(
        appBar: AppBar(
          title: Text(widget.isNew ? 'Ghi chú mới' : 'Chỉnh sửa ghi chú'),
          leading: IconButton(
            icon: const Icon(Icons.arrow_back),
            onPressed: _autoSaveAndPop,
          ),
          actions: [
            IconButton(
              tooltip: 'Đính kèm ảnh',
              icon: const Icon(Icons.image_outlined),
              onPressed: _pickImage,
            ),
            IconButton(
              tooltip: 'Đính kèm file',
              icon: const Icon(Icons.attach_file),
              onPressed: _pickFiles,
            ),
          ],
        ),
        body: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16.0),
            child: Column(
              children: [
                TextField(
                  controller: _titleController,
                  decoration: const InputDecoration(
                    hintText: 'Tiêu đề',
                    border: InputBorder.none,
                  ),
                  style: const TextStyle(
                    fontSize: 20,
                    fontWeight: FontWeight.bold,
                  ),
                  textInputAction: TextInputAction.next,
                ),
                const SizedBox(height: 8),
                Expanded(
                  child: Column(
                    children: [
                      Expanded(
                        child: TextField(
                          controller: _contentController,
                          decoration: const InputDecoration(
                            hintText: 'Nội dung ghi chú...',
                            border: InputBorder.none,
                          ),
                          keyboardType: TextInputType.multiline,
                          maxLines: null,
                          expands: true,
                        ),
                      ),
                      const SizedBox(height: 8),
                      if (_attachments.isNotEmpty)
                        Align(
                          alignment: Alignment.centerLeft,
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              // Hàng ảnh preview
                              if (_attachments.any(
                                (a) => a.type == AttachmentType.image,
                              )) ...[
                                const Text(
                                  'Ảnh đính kèm',
                                  style: TextStyle(fontWeight: FontWeight.w600),
                                ),
                                const SizedBox(height: 4),
                                SizedBox(
                                  height: 80,
                                  child: ListView(
                                    scrollDirection: Axis.horizontal,
                                    children: _attachments
                                        .where(
                                          (a) => a.type == AttachmentType.image,
                                        )
                                        .map(
                                          (a) => Padding(
                                            padding: const EdgeInsets.only(
                                              right: 8,
                                            ),
                                            child: Stack(
                                              children: [
                                                AspectRatio(
                                                  aspectRatio: 1,
                                                  child: ClipRRect(
                                                    borderRadius:
                                                        BorderRadius.circular(
                                                          12,
                                                        ),
                                                    child: Builder(
                                                      builder: (context) {
                                                        if (a.base64Data ==
                                                                null ||
                                                            a
                                                                .base64Data!
                                                                .isEmpty) {
                                                          return Container(
                                                            color: Colors
                                                                .grey
                                                                .shade300,
                                                            alignment: Alignment
                                                                .center,
                                                            child: const Icon(
                                                              Icons
                                                                  .image_outlined,
                                                              color:
                                                                  Colors.grey,
                                                            ),
                                                          );
                                                        }
                                                        try {
                                                          final bytes =
                                                              base64Decode(
                                                                a.base64Data!,
                                                              );
                                                          return Image.memory(
                                                            bytes,
                                                            fit: BoxFit.cover,
                                                            errorBuilder: (context, _, __) {
                                                              return Container(
                                                                color: Colors
                                                                    .grey
                                                                    .shade300,
                                                                alignment:
                                                                    Alignment
                                                                        .center,
                                                                child: const Icon(
                                                                  Icons
                                                                      .broken_image,
                                                                  color: Colors
                                                                      .grey,
                                                                ),
                                                              );
                                                            },
                                                          );
                                                        } catch (_) {
                                                          return Container(
                                                            color: Colors
                                                                .grey
                                                                .shade300,
                                                            alignment: Alignment
                                                                .center,
                                                            child: const Icon(
                                                              Icons
                                                                  .broken_image,
                                                              color:
                                                                  Colors.grey,
                                                            ),
                                                          );
                                                        }
                                                      },
                                                    ),
                                                  ),
                                                ),
                                                Positioned(
                                                  top: 2,
                                                  right: 2,
                                                  child: GestureDetector(
                                                    onTap: () =>
                                                        _removeAttachment(a.id),
                                                    child: Container(
                                                      decoration:
                                                          const BoxDecoration(
                                                            color:
                                                                Colors.black54,
                                                            shape:
                                                                BoxShape.circle,
                                                          ),
                                                      padding:
                                                          const EdgeInsets.all(
                                                            2,
                                                          ),
                                                      child: const Icon(
                                                        Icons.close,
                                                        size: 14,
                                                        color: Colors.white,
                                                      ),
                                                    ),
                                                  ),
                                                ),
                                              ],
                                            ),
                                          ),
                                        )
                                        .toList(),
                                  ),
                                ),
                                const SizedBox(height: 8),
                              ],
                              // Hàng chip cho tất cả file/ảnh
                              SingleChildScrollView(
                                scrollDirection: Axis.horizontal,
                                child: Row(
                                  children: _attachments
                                      .map(
                                        (a) => Padding(
                                          padding: const EdgeInsets.only(
                                            right: 8,
                                          ),
                                          child: Chip(
                                            avatar: Icon(
                                              a.type == AttachmentType.image
                                                  ? Icons.image
                                                  : Icons.insert_drive_file,
                                              size: 18,
                                            ),
                                            label: Text(
                                              a.name,
                                              overflow: TextOverflow.ellipsis,
                                            ),
                                            deleteIcon: const Icon(
                                              Icons.close,
                                              size: 16,
                                            ),
                                            onDeleted: () =>
                                                _removeAttachment(a.id),
                                          ),
                                        ),
                                      )
                                      .toList(),
                                ),
                              ),
                            ],
                          ),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}
