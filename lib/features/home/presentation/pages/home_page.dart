import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import 'package:firebase_auth/firebase_auth.dart';
import 'package:projectsocial/features/home/presentation/components/my_drawer.dart';
import 'package:projectsocial/features/post/presentation/components/post_tile.dart';
import 'package:projectsocial/features/post/presentation/cubits/post_cubit.dart';
import 'package:projectsocial/features/post/presentation/cubits/post_states.dart';
import '../../../post/presentation/pages/upload_post_page.dart';
import '../../../profile/presentation/pages/profile_page.dart';
import 'package:projectsocial/features/search/presentation/page/search_page.dart';
import 'package:projectsocial/features/chat/presentation/pages/chat_list_page.dart';
import 'package:projectsocial/features/pages/presentation/pages/page_list_page.dart';

class HomePage extends StatefulWidget {
  const HomePage({super.key});

  @override
  State<HomePage> createState() => _HomePageState();
}

class _HomePageState extends State<HomePage> {
  late final PostCubit postCubit = context.read<PostCubit>();
  int _selectedIndex = 0;

  @override
  void initState() {
    super.initState();
    fetchAllPosts();
  }

  void fetchAllPosts() => postCubit.fetchAllPosts();

  void deletePost(String postId) {
    postCubit.deletePost(postId);
    fetchAllPosts();
  }

  // ✅ ชื่อ AppBar ให้เปลี่ยนตามหน้า
  String get _currentTitle {
    switch (_selectedIndex) {
      case 0: return "Home";
      case 1: return "Profile";
      case 2: return "Search";
      case 3: return "Chats";
      case 4: return "Pages";
      default: return "";
    }
  }

  List<Widget> get _pages {
    final uid = FirebaseAuth.instance.currentUser!.uid;

    return [
      BlocBuilder<PostCubit, PostState>(
        builder: (context, state) {
          if (state is PostsLoading) {
            return const Center(child: CircularProgressIndicator());
          } else if (state is PostsLoaded) {
            final allPosts = state.posts;

            if (allPosts.isEmpty) {
              return const Center(child: Text("No posts available"));
            }

            return ListView.builder(
              itemCount: allPosts.length,
              itemBuilder: (context, index) {
                final post = allPosts[index];
                return PostTile(
                  post: post,
                  onDeletePressed: () => deletePost(post.id),
                );
              },
            );
          } else if (state is PostsError) {
            return Center(child: Text(state.message));
          } else {
            return const SizedBox();
          }
        },
      ),

      ProfilePage(uid: uid),
      const SearchPage(),
      const ChatListPage(),
      const PageListPage(),
    ];
  }

  void _onTabTapped(int index) {
    setState(() => _selectedIndex = index);
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      // ✅ AppBar เปลี่ยนชื่อและปุ่มตามหน้า
      appBar: AppBar(
        title: Text(_currentTitle),
        centerTitle: true,
        foregroundColor: Theme.of(context).colorScheme.primary,
        actions: _selectedIndex == 0
        ? [
            IconButton(
              onPressed: () => Navigator.push(
                context,
                MaterialPageRoute(builder: (context) => const UploadPostPage()),
              ),
              icon: const Icon(Icons.add),
            )
          ]
        : null,
      ),

      drawer: const MyDrawer(),

      body: IndexedStack(
        index: _selectedIndex,
        children: _pages,
      ),

      bottomNavigationBar: BottomNavigationBar(
        currentIndex: _selectedIndex,
        onTap: _onTabTapped,
        type: BottomNavigationBarType.fixed,
        selectedItemColor: Theme.of(context).colorScheme.primary,
        items: const [
          BottomNavigationBarItem(icon: Icon(Icons.home), label: "Home"),
          BottomNavigationBarItem(icon: Icon(Icons.person), label: "Profile"),
          BottomNavigationBarItem(icon: Icon(Icons.search), label: "Search"),
          BottomNavigationBarItem(icon: Icon(Icons.chat), label: "Chats"),
          BottomNavigationBarItem(icon: Icon(Icons.dashboard), label: "Pages"),
        ],
      ),
    );
  }
}
