import 'package:flutter/material.dart';

import '../models/book.dart';
import '../models/book_index.dart';
import '../models/user.dart';
import '../services/api_client.dart';
import '../state/books_controller.dart';
import '../widgets/index_breadcrumb.dart';
import 'book_form_screen.dart';

class BookDetailsScreen extends StatefulWidget {
  const BookDetailsScreen({
    super.key,
    required this.books,
    required this.initialBook,
    required this.currentUser,
    required this.indexFilterActive,
  });

  final BooksController books;
  final Book initialBook;
  final User currentUser;
  final bool indexFilterActive;

  @override
  State<BookDetailsScreen> createState() => _BookDetailsScreenState();
}

class _BookDetailsScreenState extends State<BookDetailsScreen> {
  late Book _book;
  final List<BookIndex> _path = [];

  bool _loading = false;
  bool _deleting = false;
  String? _loadError;

  bool get _isOwner =>
      _book.usuarioPublicador.id == widget.currentUser.id;

  List<BookIndex> get _currentLevel =>
      _path.isEmpty ? _book.indices : _path.last.subindices;

  @override
  void initState() {
    super.initState();
    _book = widget.initialBook;
    if (widget.indexFilterActive) {
      _loadFullBook();
    }
  }

  Future<void> _loadFullBook() async {
    setState(() {
      _loading = true;
      _loadError = null;
    });
    try {
      final full = await widget.books.getDetail(_book.id, forceRefresh: true);
      if (!mounted) return;
      setState(() {
        _book = full;
        _path.clear();
        _loading = false;
      });
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = e.message;
      });
    } catch (_) {
      if (!mounted) return;
      setState(() {
        _loading = false;
        _loadError = 'Não foi possível carregar os detalhes.';
      });
    }
  }

  void _onBack() {
    if (_path.isNotEmpty) {
      setState(() => _path.removeLast());
      return;
    }
    Navigator.of(context).pop();
  }

  void _drillInto(BookIndex index) {
    if (index.subindices.isEmpty) return;
    setState(() => _path.add(index));
  }

  void _goToPathIndex(int index) {
    setState(() {
      if (index < 0) {
        _path.clear();
      } else {
        _path.removeRange(index + 1, _path.length);
      }
    });
  }

  Future<void> _edit() async {
    final updated = await Navigator.of(context).push<Book>(
      MaterialPageRoute(
        builder: (_) => BookFormScreen(books: widget.books, book: _book),
      ),
    );
    if (updated != null && mounted) {
      setState(() {
        _book = updated;
        _path.clear();
      });
    }
  }

  Future<void> _confirmDelete() async {
    final confirmed = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        title: const Text('Excluir livro'),
        content: Text(
          'Tem certeza que deseja excluir "${_book.titulo}"? Esta ação não pode ser desfeita.',
        ),
        actions: [
          TextButton(
            onPressed: () => Navigator.pop(context, false),
            child: const Text('Cancelar'),
          ),
          FilledButton(
            onPressed: () => Navigator.pop(context, true),
            child: const Text('Excluir'),
          ),
        ],
      ),
    );

    if (confirmed != true || !mounted) return;
    if (_deleting) return;

    setState(() => _deleting = true);

    try {
      await widget.books.deleteBook(_book.id);
      if (!mounted) return;
      Navigator.of(context).pop(true);
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _deleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (_) {
      if (!mounted) return;
      setState(() => _deleting = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível excluir o livro.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _deleting ? null : _onBack,
        ),
        title: Text(_path.isEmpty ? 'Detalhes do livro' : _path.last.titulo),
        actions: [
          if (_isOwner) ...[
            IconButton(
              tooltip: 'Editar',
              onPressed: _deleting || _loading ? null : _edit,
              icon: const Icon(Icons.edit_outlined),
            ),
            IconButton(
              tooltip: 'Excluir',
              onPressed: _deleting || _loading ? null : _confirmDelete,
              icon: _deleting
                  ? const SizedBox(
                      width: 20,
                      height: 20,
                      child: CircularProgressIndicator(strokeWidth: 2),
                    )
                  : const Icon(Icons.delete_outline),
            ),
          ],
        ],
      ),
      body: _buildBody(),
    );
  }

  Widget _buildBody() {
    if (_loading) {
      return const Center(child: CircularProgressIndicator());
    }

    if (_loadError != null) {
      return Center(
        child: Padding(
          padding: const EdgeInsets.all(24),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Text(_loadError!, textAlign: TextAlign.center),
              const SizedBox(height: 16),
              ElevatedButton(
                onPressed: _loadFullBook,
                child: const Text('Tentar novamente'),
              ),
            ],
          ),
        ),
      );
    }

    final level = _currentLevel;

    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (_path.isEmpty) _BookHeader(book: _book),
        IndexBreadcrumb(
          rootLabel: _book.titulo,
          segments: _path.map((e) => e.titulo).toList(),
          onTapRoot: () => _goToPathIndex(-1),
          onTapSegment: _goToPathIndex,
        ),
        const Divider(height: 1),
        Expanded(
          child: level.isEmpty
              ? const Center(child: Text('Nenhum índice.'))
              : ListView.builder(
                  itemCount: level.length,
                  itemBuilder: (context, index) {
                    final item = level[index];
                    final hasChildren = item.subindices.isNotEmpty;
                    return ListTile(
                      title: Text(item.titulo),
                      subtitle: Text('Página ${item.pagina}'),
                      trailing: hasChildren
                          ? const Icon(Icons.chevron_right)
                          : null,
                      onTap: hasChildren ? () => _drillInto(item) : null,
                    );
                  },
                ),
        ),
      ],
    );
  }
}

class _BookHeader extends StatelessWidget {
  const _BookHeader({required this.book});

  final Book book;

  @override
  Widget build(BuildContext context) {
    final theme = Theme.of(context);
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(book.titulo, style: theme.textTheme.titleLarge),
          const SizedBox(height: 8),
          Text('Páginas: ${book.numeroPaginas}'),
          const SizedBox(height: 4),
          Text('Publicado por: ${book.usuarioPublicador.nome}'),
          const SizedBox(height: 12),
          Text('Índices', style: theme.textTheme.titleMedium),
        ],
      ),
    );
  }
}
