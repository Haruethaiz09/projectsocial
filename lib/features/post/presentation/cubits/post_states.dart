import 'package:projectsocial/features/post/domain/entities/post.dart';

abstract class PostState {}

// Initial State (เริ่มต้น)
class PostsInitial extends PostState {}

// Loading State (กำลังโหลด)
class PostsLoading extends PostState {}

// Uploading State (กำลังอัปโหลด)
class PostsUploading extends PostState {}

// Error State (เกิดข้อผิดพลาด)
class PostsError extends PostState {
  final String message;
  PostsError(this.message);
}

// Loaded State (ข้อมูลถูกโหลดสำเร็จ)
class PostsLoaded extends PostState {
  final List<Post> posts;
  PostsLoaded(this.posts);
}

class PostReportLoading extends PostState {}  // กำลังรายงานโพสต์

class PostReportSuccess extends PostState {}  // รายงานโพสต์สำเร็จ

class PostReportError extends PostState {
  final String message;
  PostReportError(this.message);  // ข้อผิดพลาดในการรายงานโพสต์
}
