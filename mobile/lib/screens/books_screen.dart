import 'dart:async';

import 'package:flutter/material.dart';

import '../models/book.dart';
import '../state/auth_controller.dart';
import '../state/books_controller.dart';
import '../widgets/book_list_item.dart';
import 'book_details_screen.dart';
import 'book_form_screen.dart';

class BooksScreen extends StatefulWidget {
  const BooksScreen({
    super.key,
    required this.auth,
    required this.books,
  });

  final AuthController auth;
  final BooksController books;

  @override
  State<BooksScreen> createState() => _BooksScreenState();
}

class _BooksScreenState extends State<BooksScreen> {
  final _tituloController = TextEditingController();
  final _indiceController = TextEditingController();
  final _scrollController = ScrollController();

  Timer? _debounce;

  @override
  void initState() {
    super.initState();
    _tituloController.text = widget.books.tituloFilter;
    _indiceController.text = widget.books.indiceFilter;
    _scrollController.addListener(_onScroll);

    if (widget.books.items.isEmpty &&
        widget.books.loadState != BooksLoadState.loading) {
      widget.books.load(reset: true);
    }
  }

  @override
  void dispose() {
    _debounce?.cancel();
    _tituloController.dispose();
    _indiceController.dispose();
    _scrollController.removeListener(_onScroll);
    _scrollController.dispose();
    super.dispose();
  }

  void _onScroll() {
    if (!_scrollController.hasClients) return;
    final position = _scrollController.position;
    if (position.pixels >= position.maxScrollExtent - 200) {
      widget.books.loadMore();
    }
  }

  void _onFilterChanged() {
    _debounce?.cancel();
    _debounce = Timer(const Duration(milliseconds: 400), () {
      if (!mounted) return;
      widget.books.setFilters(
        titulo: _tituloController.text,
        tituloDoIndice: _indiceController.text,
      );
    });
  }

  Future<void> _logout() async {
    widget.books.clear();
    await widget.auth.logout();
  }

  Future<void> _openCreate() async {
    final created = await Navigator.of(context).push<Book>(
      MaterialPageRoute(
        builder: (_) => BookFormScreen(books: widget.books),
      ),
    );
    if (created != null && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Livro cadastrado com sucesso.')),
      );
    }
  }

  Future<void> _openDetails(Book book) async {
    final user = widget.auth.user;
    if (user == null) return;

    final deleted = await Navigator.of(context).push<bool>(
      MaterialPageRoute(
        builder: (_) => BookDetailsScreen(
          books: widget.books,
          initialBook: book,
          currentUser: user,
          indexFilterActive: widget.books.indiceFilter.trim().isNotEmpty,
        ),
      ),
    );

    if (deleted == true && mounted) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Livro excluído com sucesso.')),
      );
    }
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Text('Livros'),
        actions: [
          IconButton(
            tooltip: 'Sair',
            onPressed: _logout,
            icon: const Icon(Icons.logout),
          ),
        ],
      ),
      floatingActionButton: FloatingActionButton(
        onPressed: _openCreate,
        child: const Icon(Icons.add),
      ),
      body: Column(
        children: [
          Padding(
            padding: const EdgeInsets.fromLTRB(16, 12, 16, 8),
            child: Column(
              children: [
                TextField(
                  controller: _tituloController,
                  decoration: const InputDecoration(
                    labelText: 'Filtrar por título',
                    prefixIcon: Icon(Icons.search),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (_) => _onFilterChanged(),
                ),
                const SizedBox(height: 8),
                TextField(
                  controller: _indiceController,
                  decoration: const InputDecoration(
                    labelText: 'Filtrar por título do índice',
                    prefixIcon: Icon(Icons.list),
                    border: OutlineInputBorder(),
                    isDense: true,
                  ),
                  onChanged: (_) => _onFilterChanged(),
                ),
              ],
            ),
          ),
          Expanded(
            child: ListenableBuilder(
              listenable: widget.books,
              builder: (context, _) {
                final books = widget.books;

                if (books.isInitialLoading) {
                  return const Center(child: CircularProgressIndicator());
                }

                if (books.hasError && books.items.isEmpty) {
                  return Center(
                    child: Padding(
                      padding: const EdgeInsets.all(24),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        children: [
                          Text(
                            books.errorMessage ?? 'Erro ao carregar.',
                            textAlign: TextAlign.center,
                          ),
                          const SizedBox(height: 16),
                          ElevatedButton(
                            onPressed: () => books.load(reset: true),
                            child: const Text('Tentar novamente'),
                          ),
                        ],
                      ),
                    ),
                  );
                }

                if (books.items.isEmpty) {
                  return const Center(
                    child: Text('Nenhum livro encontrado.'),
                  );
                }

                final itemCount =
                    books.items.length + (books.isLoadingMore ? 1 : 0);

                return RefreshIndicator(
                  onRefresh: books.refresh,
                  child: ListView.builder(
                    controller: _scrollController,
                    itemCount: itemCount,
                    itemBuilder: (context, index) {
                      if (index >= books.items.length) {
                        return const Padding(
                          padding: EdgeInsets.all(16),
                          child: Center(
                            child: CircularProgressIndicator(),
                          ),
                        );
                      }

                      final book = books.items[index];
                      return BookListItem(
                        book: book,
                        onTap: () => _openDetails(book),
                      );
                    },
                  ),
                );
              },
            ),
          ),
        ],
      ),
    );
  }
}
