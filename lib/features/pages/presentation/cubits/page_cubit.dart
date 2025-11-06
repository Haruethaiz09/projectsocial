import 'dart:async';
import 'package:flutter_bloc/flutter_bloc.dart';
import '../../domain/repos/page_repo.dart';
import '../../domain/entities/page_model.dart';
import 'page_states.dart';

class PageCubit extends Cubit<PageState> {
  final PageRepo repo;
  PageCubit({required this.repo}) : super(const PagesLoading());

  StreamSubscription<List<PageModel>>? _allSub;
  StreamSubscription<PageModel?>? _oneSub;

  void listenAll() {
    emit(const PagesLoading());
    _oneSub?.cancel();
    _allSub?.cancel();

    _allSub = repo.streamAllPages().listen(
      (pages) => emit(PagesLoaded(pages)),
      onError: (e) => emit(PagesError(e.toString())),
    );
  }

  void listenOne(String id) {
    emit(const PagesLoading());
    _oneSub?.cancel();

    _oneSub = repo.streamPage(id).listen(
      (p) {
        if (p == null) {
          emit(const PagesError('Page not found'));
        } else {
          emit(PageLoaded(p));
        }
      },
      onError: (e) => emit(PagesError(e.toString())),
    );
  }

  Future<String?> create({
    required String ownerId,
    required String name,
    required String description,
    String? coverImageUrl,
  }) async {
    try {
      final id = await repo.createPage(
        ownerId: ownerId,
        name: name,
        description: description,
        coverImageUrl: coverImageUrl,
      );
      return id;
    } catch (e) {
      emit(PagesError(e.toString()));
      return null;
    }
  }

  Future<void> toggleFollow(String pageId, String uid) async {
    try {
      await repo.toggleFollow(pageId: pageId, userId: uid);
    } catch (e) {
      emit(PagesError(e.toString()));
    }
  }

  Future<void> update(PageModel page) async {
    try {
      await repo.updatePage(page);
    } catch (e) {
      emit(PagesError(e.toString()));
    }
  }

  @override
  Future<void> close() async {
    await _allSub?.cancel();
    await _oneSub?.cancel();
    return super.close();
  }
}
