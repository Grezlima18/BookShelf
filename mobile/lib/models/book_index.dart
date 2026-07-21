class BookIndex {
  const BookIndex({
    required this.titulo,
    required this.pagina,
    this.subindices = const [],
  });

  final String titulo;
  final int pagina;
  final List<BookIndex> subindices;

  factory BookIndex.fromJson(Map<String, dynamic> json) {
    final raw = json['subindices'] as List<dynamic>? ?? const [];
    return BookIndex(
      titulo: json['titulo'] as String,
      pagina: json['pagina'] as int,
      subindices: raw
          .map((e) => BookIndex.fromJson(e as Map<String, dynamic>))
          .toList(),
    );
  }

  Map<String, dynamic> toJson() => {
        'titulo': titulo,
        'pagina': pagina,
        if (subindices.isNotEmpty)
          'subindices': subindices.map((e) => e.toJson()).toList(),
      };

  BookIndex copyWith({
    String? titulo,
    int? pagina,
    List<BookIndex>? subindices,
  }) {
    return BookIndex(
      titulo: titulo ?? this.titulo,
      pagina: pagina ?? this.pagina,
      subindices: subindices ?? this.subindices,
    );
  }
}
