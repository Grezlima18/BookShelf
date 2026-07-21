import 'book_index.dart';

class BookPublisher {
  const BookPublisher({
    required this.id,
    required this.nome,
  });

  final int id;
  final String nome;

  factory BookPublisher.fromJson(Map<String, dynamic> json) {
    return BookPublisher(
      id: json['id'] as int,
      nome: json['nome'] as String,
    );
  }
}

class Book {
  const Book({
    required this.id,
    required this.titulo,
    required this.usuarioPublicador,
    required this.numeroPaginas,
    this.indices = const [],
  });

  final int id;
  final String titulo;
  final BookPublisher usuarioPublicador;
  final int numeroPaginas;
  final List<BookIndex> indices;

  factory Book.fromJson(Map<String, dynamic> json) {
    final raw = json['indices'] as List<dynamic>? ?? const [];
    return Book(
      id: json['id'] as int,
      titulo: json['titulo'] as String,
      usuarioPublicador: BookPublisher.fromJson(
        json['usuario_publicador'] as Map<String, dynamic>,
      ),
      numeroPaginas: json['numero_paginas'] as int,
      indices: raw
          .map((e) => BookIndex.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Book copyWith({
    int? id,
    String? titulo,
    BookPublisher? usuarioPublicador,
    int? numeroPaginas,
    List<BookIndex>? indices,
  }) {
    return Book(
      id: id ?? this.id,
      titulo: titulo ?? this.titulo,
      usuarioPublicador: usuarioPublicador ?? this.usuarioPublicador,
      numeroPaginas: numeroPaginas ?? this.numeroPaginas,
      indices: indices ?? this.indices,
    );
  }
}

class PaginatedBooks {
  const PaginatedBooks({
    required this.data,
    required this.currentPage,
    required this.lastPage,
    required this.perPage,
    required this.total,
    this.nextPageUrl,
  });

  final List<Book> data;
  final int currentPage;
  final int lastPage;
  final int perPage;
  final int total;
  final String? nextPageUrl;

  bool get hasMore => currentPage < lastPage;

  factory PaginatedBooks.fromJson(Map<String, dynamic> json) {
    final raw = json['data'] as List<dynamic>? ?? const [];
    return PaginatedBooks(
      data: raw.map((e) => Book.fromJson(e as Map<String, dynamic>)).toList(),
      currentPage: json['current_page'] as int,
      lastPage: json['last_page'] as int,
      perPage: json['per_page'] as int,
      total: json['total'] as int,
      nextPageUrl: json['next_page_url'] as String?,
    );
  }
}
