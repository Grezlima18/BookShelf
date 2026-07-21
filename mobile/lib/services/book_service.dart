import '../models/book.dart';
import '../models/book_index.dart';
import 'api_client.dart';

class BookService {
  BookService(this._api);

  final ApiClient _api;

  Future<PaginatedBooks> list({
    String? titulo,
    String? tituloDoIndice,
    int page = 1,
  }) async {
    final query = <String, String>{
      'page': '$page',
      if (titulo != null && titulo.isNotEmpty) 'titulo': titulo,
      if (tituloDoIndice != null && tituloDoIndice.isNotEmpty)
        'titulo_do_indice': tituloDoIndice,
    };

    final data = await _api.get('/books', query: query);
    return PaginatedBooks.fromJson(data as Map<String, dynamic>);
  }

  Future<Book> show(int id) async {
    final data = await _api.get('/books/$id');
    return Book.fromJson(data as Map<String, dynamic>);
  }

  Future<Book> create({
    required String titulo,
    required int numeroPaginas,
    List<BookIndex> indices = const [],
  }) async {
    final data = await _api.post('/books', body: {
      'titulo': titulo,
      'numero_paginas': numeroPaginas,
      'indices': indices.map((e) => e.toJson()).toList(),
    });
    return Book.fromJson(data as Map<String, dynamic>);
  }

  Future<Book> update(
    int id, {
    required String titulo,
    required int numeroPaginas,
    List<BookIndex> indices = const [],
  }) async {
    final data = await _api.put('/books/$id', body: {
      'titulo': titulo,
      'numero_paginas': numeroPaginas,
      'indices': indices.map((e) => e.toJson()).toList(),
    });
    return Book.fromJson(data as Map<String, dynamic>);
  }

  Future<void> delete(int id) async {
    await _api.delete('/books/$id');
  }
}
