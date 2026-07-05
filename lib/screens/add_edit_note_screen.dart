import 'dart:ui';
import 'package:flutter/material.dart';
import '../models/note.dart';
import '../services/note_service.dart';

// Local glass surface helper (kept inline to avoid a new shared file).
class GlassPanel extends StatelessWidget {
  final Widget child;
  final EdgeInsetsGeometry? padding;
  final double radius;
  final double opacity;

  const GlassPanel({
    super.key,
    required this.child,
    this.padding,
    this.radius = 24,
    this.opacity = 0.16,
  });

  @override
  Widget build(BuildContext context) {
    return ClipRRect(
      borderRadius: BorderRadius.circular(radius),
      child: BackdropFilter(
        filter: ImageFilter.blur(sigmaX: 16, sigmaY: 16),
        child: Container(
          padding: padding,
          decoration: BoxDecoration(
            color: Colors.white.withOpacity(opacity),
            borderRadius: BorderRadius.circular(radius),
            border: Border.all(color: Colors.white.withOpacity(0.25)),
          ),
          child: child,
        ),
      ),
    );
  }
}

class AddEditNoteScreen extends StatefulWidget {
  final Note? note;

  const AddEditNoteScreen({super.key, this.note});

  @override
  State<AddEditNoteScreen> createState() => _AddEditNoteScreenState();
}

class _AddEditNoteScreenState extends State<AddEditNoteScreen> {
  final _formKey = GlobalKey<FormState>();
  final _titleController = TextEditingController();
  final _descriptionController = TextEditingController();
  final NoteService _noteService = NoteService();

  // Guards against multiple button clicks while a save is in progress.
  bool _isSaving = false;

  @override
  void initState() {
    super.initState();
    if (widget.note != null) {
      _titleController.text = widget.note!.title;
      _descriptionController.text = widget.note!.description;
    }
  }

  @override
  void dispose() {
    _titleController.dispose();
    _descriptionController.dispose();
    super.dispose();
  }

  // Shows an animated SnackBar via the current ScaffoldMessenger.
  void _showSnack(String message, {Color background = Colors.green}) {
    ScaffoldMessenger.of(context)
      ..hideCurrentSnackBar()
      ..showSnackBar(
        SnackBar(
          content: Text(message),
          backgroundColor: background,
          behavior: SnackBarBehavior.floating,
          duration: const Duration(seconds: 2),
        ),
      );
  }

  Future<void> _saveNote() async {
    // Ignore extra taps while a save is in progress.
    if (_isSaving) return;
    if (!_formKey.currentState!.validate()) return;

    setState(() => _isSaving = true);

    final title = _titleController.text.trim();
    final description = _descriptionController.text.trim();
    final isEditing = widget.note != null;

    String? error;
    bool timedOut = false;
    bool popped = false;

    // Watchdog: bound the network call so the spinner can never hang forever.
    Future.delayed(const Duration(seconds: 8), () {
      if (!mounted) return;
      timedOut = true;
    });

    try {
      if (isEditing) {
        final updatedNote = Note(
          id: widget.note!.id,
          title: title,
          description: description,
          createdAt: widget.note!.createdAt,
        );
        // 5-second hard timeout so the await never blocks indefinitely.
        await _noteService
            .updateNote(widget.note!.id!, updatedNote)
            .timeout(const Duration(seconds: 5));
      } else {
        final newNote = Note(title: title, description: description);
        await _noteService
            .addNote(newNote)
            .timeout(const Duration(seconds: 5));
      }
    } catch (e) {
      error = e.toString();
    }

    if (!mounted) return;

    // Always leave the page — the home screen reflects the real data and
    // the spinner is no longer needed.
    if (!popped) {
      popped = true;
      // Bounce loading state off the screen, then pop.
      setState(() => _isSaving = false);
      if (timedOut && error == null) {
        error = 'Connection slow. Note may not have been saved.';
      }
      if (error != null) {
        _showSnack(error, background: Colors.redAccent);
      }
      Navigator.pop(context, error == null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final isEditing = widget.note != null;

    return Scaffold(
      appBar: AppBar(
        title: Text(isEditing ? 'Edit Note' : 'Add New Note'),
        backgroundColor: const Color(0xFF7B3F00),
      ),
      body: Container(
        decoration: const BoxDecoration(
          gradient: LinearGradient(
            colors: [Color(0xFF7B3F00), Color(0xFFC08552), Color(0xFF5D2A42)],
            begin: Alignment.topLeft,
            end: Alignment.bottomRight,
          ),
        ),
        // Fade + slide the glass form panel in on arrival.
        child: Center(
          child: TweenAnimationBuilder<double>(
            tween: Tween(begin: 0, end: 1),
            duration: const Duration(milliseconds: 450),
            curve: Curves.easeOutCubic,
            builder: (context, value, child) => Opacity(
              opacity: value,
              child: Transform.translate(
                offset: Offset(0, (1 - value) * 24),
                child: child,
              ),
            ),
            // SingleChildScrollView prevents overflow when the keyboard is
            // open or the description field grows long.
            child: SingleChildScrollView(
              padding: const EdgeInsets.all(20.0),
              child: GlassPanel(
                padding: const EdgeInsets.all(20),
                child: Form(
                  key: _formKey,
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _titleController,
                        decoration: const InputDecoration(
                          labelText: 'Title',
                          border: OutlineInputBorder(),
                          filled: true,
                          fillColor: Colors.white,
                        ),
                        validator: (value) => (value == null ||
                                value.trim().isEmpty)
                            ? 'Please enter title'
                            : null,
                      ),
                      const SizedBox(height: 20),
                      TextFormField(
                        controller: _descriptionController,
                        maxLines: 8,
                        decoration: const InputDecoration(
                          labelText: 'Description',
                          border: OutlineInputBorder(),
                          filled: true,
                          fillColor: Colors.white,
                        ),
                        validator: (value) => (value == null ||
                                value.trim().isEmpty)
                            ? 'Please enter description'
                            : null,
                      ),
                      const SizedBox(height: 30),
                      SizedBox(
                        width: double.infinity,
                        height: 55,
                        child: ElevatedButton(
                          // Disable the button while a save is in progress.
                          onPressed: _isSaving ? null : _saveNote,
                          style: ElevatedButton.styleFrom(
                            backgroundColor: const Color(0xFF5D2A42),
                          ),
                          child: _isSaving
                              ? const SizedBox(
                                  height: 24,
                                  width: 24,
                                  child: CircularProgressIndicator(
                                    color: Colors.white,
                                    strokeWidth: 2.5,
                                  ),
                                )
                              : Text(
                                  isEditing ? 'Update Note' : 'Add Note',
                                  style: const TextStyle(
                                    fontSize: 18,
                                    color: Colors.white,
                                  ),
                                ),
                        ),
                      ),
                    ],
                  ),
                ),
              ),
            ),
          ),
        ),
      ),
    );
  }
}