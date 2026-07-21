import 'package:flutter/foundation.dart';

import '../models/book.dart';
import '../models/book_index.dart';
import '../services/api_client.dart';
import '../services/book_service.dart';

enum BooksLoadState { idle, loading, loadingMore, error }

class BooksController extends ChangeNotifier {
  BooksController(this._books);

  final BookService _books;

  final List<Book> items = [];
  BooksLoadState loadState = BooksLoadState.idle;
  String? errorMessage;

  String tituloFilter = '';
  String indiceFilter = '';

  int _currentPage = 0;
  int _lastPage = 1;
  bool _hasMore = true;
  int _requestId = 0;
  bool _loadingPage = false;

  final Map<int, Book> _detailCache = {};

  bool get isInitialLoading =>
      loadState == BooksLoadState.loading && items.isEmpty;

  bool get isLoadingMore => loadState == BooksLoadState.loadingMore;

  bool get hasError => loadState == BooksLoadState.error;

  bool get hasMore => _hasMore;

  Future<void> refresh() => load(reset: true);

  Future<void> load({bool reset = false}) async {
    if (reset) {
      _currentPage = 0;
      _lastPage = 1;
      _hasMore = true;
      items.clear();
      loadState = BooksLoadState.loading;
      errorMessage = null;
      notifyListeners();
    }

    if (!_hasMore && !reset) return;
    if (_loadingPage) return;

    final nextPage = _currentPage + 1;
    if (nextPage > _lastPage && _currentPage > 0) return;

    _loadingPage = true;
    final requestId = ++_requestId;

    if (!reset) {
      loadState =
          items.isEmpty ? BooksLoadState.loading : BooksLoadState.loadingMore;
      errorMessage = null;
      notifyListeners();
    }

    try {
      final result = await _books.list(
        titulo: tituloFilter.trim().isEmpty ? null : tituloFilter.trim(),
        tituloDoIndice:
            indiceFilter.trim().isEmpty ? null : indiceFilter.trim(),
        page: nextPage,
      );

      if (requestId != _requestId) return;

      if (reset || nextPage == 1) {
        items
          ..clear()
          ..addAll(result.data);
      } else {
        items.addAll(result.data);
      }

      for (final book in result.data) {
        _detailCache[book.id] = book;
      }

      _currentPage = result.currentPage;
      _lastPage = result.lastPage;
      _hasMore = result.hasMore;
      loadState = BooksLoadState.idle;
      errorMessage = null;
    } on ApiException catch (e) {
      if (requestId != _requestId) return;
      errorMessage = e.message;
      loadState = BooksLoadState.error;
    } catch (e) {
      if (requestId != _requestId) return;
      debugPrint('Books load error: $e');
      errorMessage = 'Não foi possível carregar os livros.';
      loadState = BooksLoadState.error;
    } finally {
      if (requestId == _requestId) {
        _loadingPage = false;
        notifyListeners();
      }
    }
  }

  Future<void> loadMore() async {
    if (!_hasMore || _loadingPage || loadState == BooksLoadState.loading) {
      return;
    }
    await load();
  }

  void setFilters({String? titulo, String? tituloDoIndice}) {
    var changed = false;
    if (titulo != null && titulo != tituloFilter) {
      tituloFilter = titulo;
      changed = true;
    }
    if (tituloDoIndice != null && tituloDoIndice != indiceFilter) {
      indiceFilter = tituloDoIndice;
      changed = true;
    }
    if (changed) {
      load(reset: true);
    }
  }

  Future<Book> createBook({
    required String titulo,
    required int numeroPaginas,
    List<BookIndex> indices = const [],
  }) async {
    final book = await _books.create(
      titulo: titulo,
      numeroPaginas: numeroPaginas,
      indices: indices,
    );
    items.insert(0, book);
    _detailCache[book.id] = book;
    notifyListeners();
    return book;
  }

  Future<Book> updateBook(
    int id, {
    required String titulo,
    required int numeroPaginas,
    List<BookIndex> indices = const [],
  }) async {
    final book = await _books.update(
      id,
      titulo: titulo,
      numeroPaginas: numeroPaginas,
      indices: indices,
    );
    final index = items.indexWhere((b) => b.id == id);
    if (index != -1) {
      items[index] = book;
    }
    _detailCache[id] = book;
    notifyListeners();
    return book;
  }

  Future<void> deleteBook(int id) async {
    await _books.delete(id);
    items.removeWhere((b) => b.id == id);
    _detailCache.remove(id);
    notifyListeners();
  }

  Future<Book> getDetail(int id, {bool forceRefresh = false}) async {
    if (!forceRefresh && _detailCache.containsKey(id)) {
      return _detailCache[id]!;
    }
    final book = await _books.show(id);
    _detailCache[id] = book;
    final index = items.indexWhere((b) => b.id == id);
    if (index != -1) {
      items[index] = book;
      notifyListeners();
    }
    return book;
  }

  void clear() {
    items.clear();
    _detailCache.clear();
    _currentPage = 0;
    _lastPage = 1;
    _hasMore = true;
    tituloFilter = '';
    indiceFilter = '';
    loadState = BooksLoadState.idle;
    errorMessage = null;
    notifyListeners();
  }
}
