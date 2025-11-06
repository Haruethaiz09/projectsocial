import 'package:firebase_auth/firebase_auth.dart';
import 'package:flutter/material.dart';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../../pages/presentation/cubits/page_cubit.dart';
import '../../../pages/presentation/cubits/page_states.dart';
import 'create_page_page.dart';
import 'page_detail_page.dart';

class PageListPage extends StatefulWidget {
  const PageListPage({super.key});

  @override
  State<PageListPage> createState() => _PageListPageState();
}

class _PageListPageState extends State<PageListPage> {
  final _searchCtl = TextEditingController();
  String _q = '';

  @override
  void initState() {
    super.initState();
    context.read<PageCubit>().listenAll();
  }

  @override
  void dispose() {
    _searchCtl.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final me = FirebaseAuth.instance.currentUser?.uid;

    return Scaffold(
      appBar: AppBar(
        title: const Text('Pages'),
        bottom: PreferredSize(
          preferredSize: const Size.fromHeight(56),
          child: Padding(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 10),
            child: TextField(
              controller: _searchCtl,
              onChanged: (v) => setState(() => _q = v.trim()),
              textInputAction: TextInputAction.search,
              decoration: InputDecoration(
                hintText: 'Search pages...',
                prefixIcon: const Icon(Icons.search),
                suffixIcon: (_q.isEmpty)
                    ? null
                    : IconButton(
                        icon: const Icon(Icons.clear),
                        onPressed: () {
                          _searchCtl.clear();
                          setState(() => _q = '');
                        },
                      ),
                isDense: true,
                filled: true,
                fillColor: Theme.of(context).colorScheme.surface,
                border: OutlineInputBorder(
                  borderRadius: BorderRadius.circular(12),
                ),
              ),
            ),
          ),
        ),
      ),
      body: BlocBuilder<PageCubit, PageState>(
        builder: (_, state) {
          if (state is PagesLoading) {
            return const Center(child: CircularProgressIndicator());
          }
          if (state is PagesError) {
            return Center(child: Text(state.message));
          }
          if (state is PagesLoaded) {
            if (state.pages.isEmpty) {
              return const Center(child: Text('No found pages'));
            }

            // กรองด้วยข้อความค้นหา (_q) แบบ case-insensitive
            final q = _q.toLowerCase();
            final filtered = q.isEmpty
                ? state.pages
                : state.pages.where((p) {
                    final name = (p.name).toLowerCase();
                    final desc = (p.description).toLowerCase();
                    return name.contains(q) || desc.contains(q);
                  }).toList();

            if (filtered.isEmpty) {
              return const Center(child: Text('No results'));
            }

            return ListView.builder(
  padding: const EdgeInsets.all(12),
  itemCount: filtered.length,
  itemBuilder: (_, i) {
    final p = filtered[i];
    final isOwner = p.ownerId == me;
    final isFollowing = me != null && p.followers.contains(me);

    return GestureDetector(
      onTap: () => Navigator.push(
        context,
        MaterialPageRoute(builder: (_) => PageDetailPage(pageId: p.id)),
      ),
      child: Card(
        elevation: 3,
        shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(14)),
        margin: const EdgeInsets.only(bottom: 12),
        child: Padding(
          padding: const EdgeInsets.all(14),
          child: Row(
            children: [
              // Cover Image
              ClipRRect(
                borderRadius: BorderRadius.circular(50),
                child: (p.coverImageUrl.isNotEmpty)
                    ? Image.network(
                        p.coverImageUrl,
                        width: 55,
                        height: 55,
                        fit: BoxFit.cover,
                      )
                    : Container(
                        width: 55,
                        height: 55,
                        decoration: BoxDecoration(
                          color: Colors.grey.shade300,
                          borderRadius: BorderRadius.circular(50),
                        ),
                        child: const Icon(Icons.pages, size: 28),
                      ),
              ),

              const SizedBox(width: 14),

              // Texts
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Text(
                      p.name,
                      style: TextStyle(
                        fontSize: 16,
                        fontWeight: FontWeight.w600,
                        color: Theme.of(context).colorScheme.inversePrimary,
                      ),
                    ),
                    const SizedBox(height: 4),
                    Text(
                      p.description,
                      maxLines: 1,
                      overflow: TextOverflow.ellipsis,
                      style: TextStyle(
                        fontSize: 13,
                        color: Theme.of(context).colorScheme.primary.withOpacity(0.7),
                      ),
                    ),
                  ],
                ),
              ),

              // Follow button
              if (me != null && !isOwner) // ✅ เจ้าของเพจจะไม่เห็นปุ่มนี้
  AnimatedSwitcher(
    duration: const Duration(milliseconds: 250),
    child: isFollowing
        ? Container(
            key: const ValueKey("following"),
            padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
            decoration: BoxDecoration(
              color: Theme.of(context).colorScheme.primary.withOpacity(0.15),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Text(
              "Following",
              style: TextStyle(
                color: Theme.of(context).colorScheme.primary,
                fontWeight: FontWeight.w600,
              ),
            ),
          )
        : GestureDetector(
            key: const ValueKey("follow"),
            onTap: () => context.read<PageCubit>().toggleFollow(p.id, me),
            child: Container(
              padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 6),
              decoration: BoxDecoration(
                color: Theme.of(context).colorScheme.primary,
                borderRadius: BorderRadius.circular(8),
              ),
              child: const Text(
                "Follow",
                style: TextStyle(color: Colors.white, fontWeight: FontWeight.w600),
              ),
            ),
          ) 
                ),
            ],
          ),
        ),
      ),
    );
  },
);

          }
          return const SizedBox.shrink();
        },
      ),
      floatingActionButton: FloatingActionButton.extended(
        onPressed: () => Navigator.push(
          context,
          MaterialPageRoute(builder: (_) => const CreatePagePage()),
        ),
        icon: const Icon(Icons.add),
        label: const Text('Create'),
      ),
    );
  }
}
