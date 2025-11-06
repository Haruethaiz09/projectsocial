import '../../domain/entities/page_model.dart';

abstract class PageState {
  const PageState();
}

class PagesLoading extends PageState {
  const PagesLoading();
}

class PagesLoaded extends PageState {
  final List<PageModel> pages;
  const PagesLoaded(this.pages);
}

class PageLoaded extends PageState {
  final PageModel page;
  const PageLoaded(this.page);
}

class PagesError extends PageState {
  final String message;
  const PagesError(this.message);
}
