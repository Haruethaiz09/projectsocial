import 'dart:io';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:firebase_storage/firebase_storage.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:image_picker/image_picker.dart';
import '../../../pages/presentation/cubits/page_cubit.dart';

class CreatePagePage extends StatefulWidget {
  const CreatePagePage({super.key});

  @override
  State<CreatePagePage> createState() => _CreatePagePageState();
}

class _CreatePagePageState extends State<CreatePagePage> {
  final _name = TextEditingController();
  final _desc = TextEditingController();
  final _form = GlobalKey<FormState>();
  final _picker = ImagePicker();
  XFile? _picked;
  bool _submitting = false;

  @override
  void dispose() {
    _name.dispose();
    _desc.dispose();
    super.dispose();
  }

  Future<String?> _uploadCover() async {
    if (_picked == null) return '';
    final ref = FirebaseStorage.instance
        .ref()
        .child('page_covers/${DateTime.now().millisecondsSinceEpoch}_${_picked!.name}');
    final task = await ref.putFile(File(_picked!.path));
    return await task.ref.getDownloadURL();
  }

  Future<void> _submit() async {
    if (!_form.currentState!.validate()) return;
    setState(() => _submitting = true);

    try {
      final ownerId = FirebaseAuth.instance.currentUser!.uid;
      final url = await _uploadCover() ?? '';
      final id = await context.read<PageCubit>().create(
            ownerId: ownerId,
            name: _name.text.trim(),
            description: _desc.text.trim(),
            coverImageUrl: url,
          );
      if (!mounted) return;
      if (id != null) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('เพจถูกสร้างแล้ว')),
        );
        Navigator.pop(context);
      }
    } catch (e) {
      if (!mounted) return;
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text('สร้างไม่สำเร็จ: $e')),
      );
    } finally {
      if (mounted) setState(() => _submitting = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Scaffold(
      appBar: AppBar(title: const Text('Create Page')),
      body: Form(
        key: _form,
        child: ListView(
          padding: const EdgeInsets.all(16),
          children: [
            // cover picker
            GestureDetector(
              onTap: () async {
                final x = await _picker.pickImage(
                    source: ImageSource.gallery, imageQuality: 85);
                if (x != null) setState(() => _picked = x);
              },
              child: Container(
                height: 160,
                decoration: BoxDecoration(
                  color: theme.colorScheme.surfaceVariant,
                  borderRadius: BorderRadius.circular(12),
                  image: _picked != null
                      ? DecorationImage(
                          image: FileImage(File(_picked!.path)),
                          fit: BoxFit.cover,
                        )
                      : null,
                ),
                child: _picked == null
                    ? Center(
                        child: Icon(Icons.photo, size: 48, color: theme.colorScheme.primary),
                      )
                    : null,
              ),
            ),
            const SizedBox(height: 16),
            TextFormField(
              controller: _name,
              decoration: const InputDecoration(labelText: 'Page name'),
              validator: (v) =>
                  (v == null || v.trim().isEmpty) ? 'Page name' : null,
            ),
            const SizedBox(height: 12),
            TextFormField(
              controller: _desc,
              minLines: 3,
              maxLines: 6,
              decoration: const InputDecoration(labelText: 'Description'),
            ),
            const SizedBox(height: 20),
            SizedBox(
              width: double.infinity,
              child: ElevatedButton.icon(
                icon: _submitting
                    ? const SizedBox(
                        width: 18, height: 18,
                        child: CircularProgressIndicator(strokeWidth: 2),
                      )
                    : const Icon(Icons.check),
                label: Text(_submitting ? 'กำลังบันทึก…' : 'Create Page'),
                onPressed: _submitting ? null : _submit,
              ),
            ),
          ],
        ),
      ),
    );
  }
}
