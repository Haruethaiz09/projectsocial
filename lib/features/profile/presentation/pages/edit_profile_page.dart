// lib/features/profile/presentation/pages/edit_profile_page.dart
import 'dart:io';
import 'dart:typed_data';
import 'package:cached_network_image/cached_network_image.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:file_picker/file_picker.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:projectsocial/features/profile/domain/entities/profile_user.dart';
import 'package:projectsocial/features/profile/presentation/cubits/profile_cubit.dart';
import 'package:projectsocial/features/profile/presentation/cubits/profile_states.dart';
import 'package:projectsocial/features/auth/presentation/components/my_text_field.dart';

class EditProfilePage extends StatefulWidget {
  final ProfileUser user;

  const EditProfilePage({
    super.key,
    required this.user,
  });

  @override
  State<EditProfilePage> createState() => _EditProfilePage();
}

class _EditProfilePage extends State<EditProfilePage> {
  // image pick
  PlatformFile? imagePickedFile;     // mobile
  Uint8List? webImage;               // web

  // bio
  final bioTextController = TextEditingController();

  // privacy switch (ค่าเริ่มจาก user ปัจจุบัน)
  bool _isPrivate = false;

  @override
    void initState() {
    super.initState();
    bioTextController.text = '';
    _isPrivate = widget.user.isPrivate;
}

  @override
  void dispose() {
    bioTextController.dispose();
    super.dispose();
  }

  Future<void> pickImage() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: kIsWeb,
    );

    if (result != null) {
      setState(() {
        imagePickedFile = result.files.first;
        if (kIsWeb) {
          webImage = imagePickedFile!.bytes;
        }
      });
    }
  }

  // save
  void updateProfile() {
    final profileCubit = context.read<ProfileCubit>();

    final String uid = widget.user.uid;

    final String? newBio = bioTextController.text.trim().isNotEmpty
        ? bioTextController.text.trim()
        : null;

    final imageMobilePath = kIsWeb ? null : imagePickedFile?.path;
    final imageWebBytes = kIsWeb ? imagePickedFile?.bytes : null;

    // ส่งเฉพาะค่าที่มีการเปลี่ยนแปลง
    final bool? newIsPrivate =
        (_isPrivate != (widget.user.isPrivate)) ? _isPrivate : null;

    if (imagePickedFile != null || newBio != null || newIsPrivate != null) {
      profileCubit.updateProfile(
        uid: uid,
        newBio: newBio,
        newIsPrivate: newIsPrivate,   // ✅ ส่งค่า privacy
        imageMobilePath: imageMobilePath,
        imageWebBytes: imageWebBytes,
      );
    } else {
      Navigator.pop(context);
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<ProfileCubit, ProfileState>(
      listener: (context, state) {
        if (state is ProfileLoaded) {
          // เซฟเสร็จ -> กลับ
          Navigator.pop(context);
        }
        if (state is ProfileError) {
          ScaffoldMessenger.of(context)
              .showSnackBar(SnackBar(content: Text(state.message)));
        }
      },
      builder: (context, state) {
        if (state is ProfileLoading) {
          return const Scaffold(
            body: Center(
              child: Column(
                mainAxisAlignment: MainAxisAlignment.center,
                children: [
                  CircularProgressIndicator(),
                  SizedBox(height: 12),
                  Text('Uploading...'),
                ],
              ),
            ),
          );
        }
        return _buildEditPage();
      },
    );
  }

  Widget _buildEditPage() {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Edit Profile'),
        centerTitle: true,
        foregroundColor: Theme.of(context).colorScheme.primary,
        actions: [
          IconButton(
            onPressed: updateProfile,
            icon: const Icon(Icons.upload),
            tooltip: 'Save',
          ),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.only(bottom: 24),
        children: [
          const SizedBox(height: 16),

          // avatar
          Center(
            child: Container(
              height: 200,
              width: 200,
              clipBehavior: Clip.hardEdge,
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.secondary,
                shape: BoxShape.circle,
              ),
              child: (!kIsWeb && imagePickedFile != null)
                  ? Image.file(
                      File(imagePickedFile!.path!),
                      fit: BoxFit.cover,
                    )
                  : (kIsWeb && webImage != null)
                      ? Image.memory(
                          webImage!,
                          fit: BoxFit.cover,
                        )
                      : CachedNetworkImage(
                          imageUrl: widget.user.profileImageUrl,
                          placeholder: (_, __) =>
                              const Center(child: CircularProgressIndicator()),
                          errorWidget: (_, __, ___) => Icon(
                            Icons.person,
                            size: 72,
                            color: Theme.of(context).colorScheme.primary,
                          ),
                          imageBuilder: (_, img) =>
                              Image(image: img, fit: BoxFit.cover),
                        ),
            ),
          ),

          const SizedBox(height: 16),

          // pick image
          Center(
            child: FilledButton.icon(
              onPressed: pickImage,
              icon: const Icon(Icons.photo),
              label: const Text('Pick Image'),
            ),
          ),

          const SizedBox(height: 24),

          // privacy switch
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: SwitchListTile(
              title: const Text('โปรไฟล์ส่วนตัว'),
              subtitle: const Text('อนุมัติคำขอก่อนจึงจะติดตามคุณได้'),
              value: _isPrivate,
              onChanged: (v) => setState(() => _isPrivate = v),
              secondary: Icon(_isPrivate ? Icons.lock : Icons.public),
              contentPadding: EdgeInsets.zero,
            ),
          ),

          const Divider(height: 32),

          // bio
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: Text('Bio',
                style: Theme.of(context).textTheme.titleMedium),
          ),
          const SizedBox(height: 8),
          Padding(
            padding: const EdgeInsets.symmetric(horizontal: 16.0),
            child: MyTextField(
              controller: bioTextController,
              hintText: widget.user.bio.isEmpty ? 'เขียนเกี่ยวกับตัวคุณ...' : widget.user.bio,
              obscureText: false,
            ),
          ),
        ],
      ),
    );
  }
}
