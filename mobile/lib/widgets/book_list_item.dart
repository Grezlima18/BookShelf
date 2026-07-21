import 'package:flutter/material.dart';

import '../models/book.dart';

class BookListItem extends StatelessWidget {
  const BookListItem({
    super.key,
    required this.book,
    required this.onTap,
  });

  final Book book;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return ListTile(
      onTap: onTap,
      title: Text(book.titulo),
      subtitle: Text(
        '${book.numeroPaginas} páginas · ${book.usuarioPublicador.nome}',
        style: theme.textTheme.bodySmall,
      ),
      trailing: const Icon(Icons.chevron_right),
    );
  }
}
