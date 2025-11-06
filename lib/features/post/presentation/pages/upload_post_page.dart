import 'dart:io' show File;
import 'dart:typed_data';
import 'package:file_picker/file_picker.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:projectsocial/features/auth/domain/entities/app_user.dart';
import 'package:projectsocial/features/auth/presentation/components/my_text_field.dart';
import 'package:projectsocial/features/auth/presentation/cubits/auth_cubit.dart';
import 'package:projectsocial/features/post/domain/entities/post.dart';
import 'package:projectsocial/features/post/presentation/cubits/post_cubit.dart';
import 'package:projectsocial/features/post/presentation/cubits/post_states.dart';

class UploadPostPage extends StatefulWidget {
  const UploadPostPage({super.key});

  @override
  State<UploadPostPage> createState() => _UploadPostPageState();
}

class _UploadPostPageState extends State<UploadPostPage> {
  // สถานะชนิดสื่อที่เลือก: 'none' | 'image' | 'video'
  String _mediaType = 'none';

  // ไฟล์ที่เลือก (ใช้ได้ทั้งรูป/วิดีโอ)
  PlatformFile? _pickedFile;

  // bytes (เว็บเท่านั้น)
  Uint8List? _webBytes;

  // แคปชัน
  final textController = TextEditingController();

  // ผู้ใช้ปัจจุบัน
  AppUser? currentUser;

  @override
  void initState() {
    super.initState();
    final authCubit = context.read<AuthCubit>();
    currentUser = authCubit.currentUser;
  }

  @override
  void dispose() {
    textController.dispose();
    super.dispose();
  }

  // เลือกรูป
  Future<void> _pickImage() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.image,
      withData: kIsWeb,
    );
    if (result != null) {
      setState(() {
        _pickedFile = result.files.first;
        _webBytes = kIsWeb ? _pickedFile!.bytes : null;
        _mediaType = 'image';
      });
    }
  }

  // เลือกวิดีโอ
  Future<void> _pickVideo() async {
    final result = await FilePicker.platform.pickFiles(
      type: FileType.video,
      withData: kIsWeb,
    );
    if (result != null) {
      setState(() {
        _pickedFile = result.files.first;
        _webBytes = kIsWeb ? _pickedFile!.bytes : null;
        _mediaType = 'video';
      });
    }
  }

  // ล้างสื่อที่เลือก
  void _clearMedia() {
    setState(() {
      _pickedFile = null;
      _webBytes = null;
      _mediaType = 'none';
    });
  }

  // อัปโหลดโพสต์
  void _uploadPost() {
    final postCubit = context.read<PostCubit>();

    // อนุญาต "ข้อความล้วน" ได้ แต่กันโพสต์ว่างเปล่า
    if (_mediaType == 'none' && textController.text.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('พิมพ์ข้อความก่อนโพสต์ หรือแนบสื่อ')),
      );
      return;
    }

    // สร้าง Post (uid/username จะถูกเติมซ้ำใน PostCubit จาก FirebaseAuth)
    final newPost = Post(
  id: DateTime.now().millisecondsSinceEpoch.toString(),
  userId: '',
  userName: '',
  text: textController.text.trim(),
  mediaUrl: '',
  mediaType: _mediaType,
  thumbnailUrl: null,
  timestamp: DateTime.now(),
  likes: const [],
  comments: const [],
  reactions: const {},
);

    // ส่งตามชนิดสื่อ
    if (_mediaType == 'image') {
      if (kIsWeb) {
        postCubit.createPost(
          newPost,
          mediaType: 'image',
          imageBytes: _webBytes,
        );
      } else {
        postCubit.createPost(
          newPost,
          mediaType: 'image',
          imagePath: _pickedFile?.path,
        );
      }
    } else if (_mediaType == 'video') {
      if (kIsWeb) {
        postCubit.createPost(
          newPost,
          mediaType: 'video',
          videoBytes: _webBytes,
          videoFileName: _pickedFile?.name ?? 'video_${newPost.id}.mp4',
        );
      } else {
        postCubit.createPost(
          newPost,
          mediaType: 'video',
          videoPath: _pickedFile?.path,
        );
      }
    } else {
      // ข้อความล้วน
      postCubit.createPost(newPost, mediaType: 'none');
    }
  }

  @override
  Widget build(BuildContext context) {
    return BlocConsumer<PostCubit, PostState>(
      listener: (context, state) {
        if (state is PostsLoaded) {
          Navigator.pop(context);
        } else if (state is PostsError) {
          ScaffoldMessenger.of(context).showSnackBar(
            SnackBar(content: Text(state.message)),
          );
        }
      },
      builder: (context, state) {
        final uploading = state is PostsUploading || state is PostsLoading;

        return Scaffold(
          appBar: AppBar(
            title: const Text('Create Post'),
            centerTitle: true,
            actions: [
              IconButton(
                onPressed: uploading ? null : _uploadPost,
                icon: const Icon(Icons.upload),
              ),
            ],
          ),
          body: uploading
              ? const Center(child: CircularProgressIndicator())
              : SingleChildScrollView(
                  padding: const EdgeInsets.all(16),
                  child: Column(
                    children: [
                      // พรีวิวสื่อ
                      if (_mediaType == 'image' && _pickedFile != null)
                        Padding(
                          padding: const EdgeInsets.only(bottom: 12),
                          child: kIsWeb
                              ? Image.memory(_webBytes!, height: 260)
                              : Image.file(File(_pickedFile!.path!), height: 260),
                        ),
                      if (_mediaType == 'video' && _pickedFile != null)
                        Container(
                          height: 180,
                          width: double.infinity,
                          margin: const EdgeInsets.only(bottom: 12),
                          decoration: BoxDecoration(
                            color: Colors.black12,
                            borderRadius: BorderRadius.circular(8),
                          ),
                          child: Center(
                            child: Column(
                              mainAxisSize: MainAxisSize.min,
                              children: [
                                const Icon(Icons.videocam, size: 48),
                                Text(_pickedFile!.name,
                                    overflow: TextOverflow.ellipsis),
                              ],
                            ),
                          ),
                        ),

                      // ปุ่มเลือกสื่อ
                      Row(
                        mainAxisAlignment: MainAxisAlignment.center,
                        children: [
                          ElevatedButton.icon(
                            onPressed: _pickImage,
                            icon: const Icon(Icons.image),
                            label: const Text('Pick Image'),
                          ),
                          const SizedBox(width: 12),
                          ElevatedButton.icon(
                            onPressed: _pickVideo,
                            icon: const Icon(Icons.videocam),
                            label: const Text('Pick Video'),
                          ),
                          const SizedBox(width: 12),
                          if (_mediaType != 'none')
                            IconButton(
                              tooltip: 'Remove media',
                              onPressed: _clearMedia,
                              icon: const Icon(Icons.clear),
                            ),
                        ],
                      ),

                      const SizedBox(height: 16),

                      // แคปชัน
                      MyTextField(
                        controller: textController,
                        hintText: 'Caption',
                        obscureText: false,
                      ),
                    ],
                  ),
                ),
        );
      },
    );
  }
}
