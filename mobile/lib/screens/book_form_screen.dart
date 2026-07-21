import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../models/book.dart';
import '../models/book_index.dart';
import '../services/api_client.dart';
import '../state/books_controller.dart';
import '../widgets/index_breadcrumb.dart';

class BookFormScreen extends StatefulWidget {
  const BookFormScreen({
    super.key,
    required this.books,
    this.book,
  });

  final BooksController books;
  final Book? book;

  @override
  State<BookFormScreen> createState() => _BookFormScreenState();
}

class _IndexDraft {
  _IndexDraft({this.titulo = '', this.pagina = ''});

  String titulo;
  String pagina;
  final List<_IndexDraft> children = [];

  factory _IndexDraft.fromModel(BookIndex index) {
    final draft = _IndexDraft(
      titulo: index.titulo,
      pagina: '${index.pagina}',
    );
    for (final child in index.subindices) {
      draft.children.add(_IndexDraft.fromModel(child));
    }
    return draft;
  }

  BookIndex? toModel() {
    final page = int.tryParse(pagina.trim());
    final title = titulo.trim();
    if (title.isEmpty || page == null) return null;
    return BookIndex(
      titulo: title,
      pagina: page,
      subindices: children
          .map((c) => c.toModel())
          .whereType<BookIndex>()
          .toList(),
    );
  }

  bool get isBlank =>
      titulo.trim().isEmpty && pagina.trim().isEmpty && children.isEmpty;
}

class _BookFormScreenState extends State<BookFormScreen> {
  final _formKey = GlobalKey<FormState>();
  late final TextEditingController _tituloController;
  late final TextEditingController _paginasController;
  late final List<_IndexDraft> _indices;
  final List<_IndexDraft> _path = [];

  bool _saving = false;
  String? _tituloError;
  String? _paginasError;

  bool get _isEditing => widget.book != null;

  List<_IndexDraft> get _currentLevel =>
      _path.isEmpty ? _indices : _path.last.children;

  String get _rootLabel {
    final t = _tituloController.text.trim();
    if (t.isNotEmpty) return t;
    return _isEditing ? 'Livro' : 'Novo livro';
  }

  @override
  void initState() {
    super.initState();
    final book = widget.book;
    _tituloController = TextEditingController(text: book?.titulo ?? '');
    _paginasController = TextEditingController(
      text: book != null ? '${book.numeroPaginas}' : '',
    );
    _indices = book?.indices.map(_IndexDraft.fromModel).toList() ?? [];
  }

  @override
  void dispose() {
    _tituloController.dispose();
    _paginasController.dispose();
    super.dispose();
  }

  List<BookIndex> _buildIndices() {
    return _indices
        .map((d) => d.toModel())
        .whereType<BookIndex>()
        .toList();
  }

  String? _validateTree(List<_IndexDraft> nodes, int? maxPages) {
    for (final node in nodes) {
      if (node.isBlank) continue;
      final title = node.titulo.trim();
      final page = int.tryParse(node.pagina.trim());
      if (title.isEmpty) return 'Há índices sem título.';
      if (title.length > 255) return 'Título de índice excede 255 caracteres.';
      if (page == null || page < 1) {
        return 'Há índices com página inválida.';
      }
      if (maxPages != null && page > maxPages) {
        return 'Há índices com página maior que $maxPages.';
      }
      final childError = _validateTree(node.children, maxPages);
      if (childError != null) return childError;
    }
    return null;
  }

  Future<void> _save() async {
    setState(() {
      _tituloError = null;
      _paginasError = null;
    });

    if (!_formKey.currentState!.validate()) return;
    if (_saving) return;

    final titulo = _tituloController.text.trim();
    final paginas = int.parse(_paginasController.text.trim());
    final treeError = _validateTree(_indices, paginas);
    if (treeError != null) {
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(treeError)),
      );
      return;
    }

    final indices = _buildIndices();
    setState(() => _saving = true);

    try {
      final Book result;
      if (_isEditing) {
        result = await widget.books.updateBook(
          widget.book!.id,
          titulo: titulo,
          numeroPaginas: paginas,
          indices: indices,
        );
      } else {
        result = await widget.books.createBook(
          titulo: titulo,
          numeroPaginas: paginas,
          indices: indices,
        );
      }
      if (!mounted) return;
      Navigator.of(context).pop(result);
    } on ValidationException catch (e) {
      if (!mounted) return;
      setState(() {
        _tituloError = e.firstErrorFor('titulo');
        _paginasError = e.firstErrorFor('numero_paginas');
        _saving = false;
      });
      final fieldHandled = _tituloError != null || _paginasError != null;
      if (!fieldHandled) {
        ScaffoldMessenger.of(context).showSnackBar(
          SnackBar(content: Text(e.firstMessage)),
        );
      }
    } on ApiException catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        SnackBar(content: Text(e.message)),
      );
    } catch (e) {
      if (!mounted) return;
      setState(() => _saving = false);
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Não foi possível salvar o livro.')),
      );
    }
  }

  void _onBack() {
    if (_path.isNotEmpty) {
      setState(() => _path.removeLast());
      return;
    }
    Navigator.of(context).pop();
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

  void _addAtCurrentLevel() {
    setState(() => _currentLevel.add(_IndexDraft()));
  }

  void _drillInto(_IndexDraft draft) {
    if (!_formKey.currentState!.validate()) return;
    if (draft.titulo.trim().isEmpty) {
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(
          content: Text('Informe o título antes de abrir os subíndices.'),
        ),
      );
      return;
    }
    setState(() => _path.add(draft));
  }

  void _removeAt(int index) {
    setState(() {
      final removed = _currentLevel.removeAt(index);
      _path.remove(removed);
    });
  }

  @override
  Widget build(BuildContext context) {
    final level = _currentLevel;
    final maxPages = int.tryParse(_paginasController.text.trim());

    return Scaffold(
      appBar: AppBar(
        leading: IconButton(
          icon: const Icon(Icons.arrow_back),
          onPressed: _saving ? null : _onBack,
        ),
        title: Text(
          _path.isEmpty
              ? (_isEditing ? 'Editar livro' : 'Novo livro')
              : (_path.last.titulo.trim().isEmpty
                  ? 'Subíndices'
                  : _path.last.titulo),
        ),
      ),
      body: SafeArea(
        child: Form(
          key: _formKey,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              if (_path.isEmpty)
                Padding(
                  padding: const EdgeInsets.fromLTRB(16, 16, 16, 8),
                  child: Column(
                    children: [
                      TextFormField(
                        controller: _tituloController,
                        enabled: !_saving,
                        textInputAction: TextInputAction.next,
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: 'Título',
                          errorText: _tituloError,
                          border: const OutlineInputBorder(),
                        ),
                        validator: (value) {
                          final v = value?.trim() ?? '';
                          if (v.isEmpty) return 'Informe o título.';
                          if (v.length > 255) {
                            return 'Máximo de 255 caracteres.';
                          }
                          return null;
                        },
                      ),
                      const SizedBox(height: 16),
                      TextFormField(
                        controller: _paginasController,
                        enabled: !_saving,
                        keyboardType: TextInputType.number,
                        inputFormatters: [
                          FilteringTextInputFormatter.digitsOnly,
                        ],
                        onChanged: (_) => setState(() {}),
                        decoration: InputDecoration(
                          labelText: 'Número de páginas',
                          errorText: _paginasError,
                          border: const OutlineInputBorder(),
                        ),
                        validator: (value) {
                          final v = value?.trim() ?? '';
                          if (v.isEmpty) {
                            return 'Informe o número de páginas.';
                          }
                          final n = int.tryParse(v);
                          if (n == null || n < 1) {
                            return 'Informe um número maior que zero.';
                          }
                          return null;
                        },
                      ),
                    ],
                  ),
                ),
              IndexBreadcrumb(
                rootLabel: _rootLabel,
                segments: _path
                    .map((e) => e.titulo.trim().isEmpty ? '…' : e.titulo)
                    .toList(),
                onTapRoot: () => _goToPathIndex(-1),
                onTapSegment: _goToPathIndex,
              ),
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: Row(
                  children: [
                    Expanded(
                      child: Text(
                        _path.isEmpty ? 'Índices' : 'Subíndices',
                        style: Theme.of(context).textTheme.titleMedium,
                      ),
                    ),
                    TextButton.icon(
                      onPressed: _saving ? null : _addAtCurrentLevel,
                      icon: const Icon(Icons.add, size: 18),
                      label: const Text('Adicionar'),
                    ),
                  ],
                ),
              ),
              const Divider(height: 1),
              Expanded(
                child: level.isEmpty
                    ? const Center(
                        child: Text('Nenhum índice neste nível.'),
                      )
                    : ListView.separated(
                        padding: const EdgeInsets.fromLTRB(16, 8, 16, 8),
                        itemCount: level.length,
                        separatorBuilder: (_, _) => const SizedBox(height: 12),
                        itemBuilder: (context, index) {
                          final draft = level[index];
                          return _IndexLevelTile(
                            draft: draft,
                            enabled: !_saving,
                            maxPages: maxPages,
                            onRemove: () => _removeAt(index),
                            onOpenChildren: () => _drillInto(draft),
                          );
                        },
                      ),
              ),
              const Divider(height: 1),
              Padding(
                padding: const EdgeInsets.all(12),
                child: Row(
                  mainAxisAlignment: MainAxisAlignment.end,
                  children: [
                    TextButton(
                      onPressed: _saving ? null : () => Navigator.pop(context),
                      child: const Text('Cancelar'),
                    ),
                    const SizedBox(width: 8),
                    FilledButton(
                      onPressed: _saving ? null : _save,
                      child: _saving
                          ? const SizedBox(
                              width: 18,
                              height: 18,
                              child: CircularProgressIndicator(strokeWidth: 2),
                            )
                          : Text(_isEditing ? 'Salvar' : 'Cadastrar'),
                    ),
                  ],
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

class _IndexLevelTile extends StatelessWidget {
  const _IndexLevelTile({
    required this.draft,
    required this.enabled,
    required this.maxPages,
    required this.onRemove,
    required this.onOpenChildren,
  });

  final _IndexDraft draft;
  final bool enabled;
  final int? maxPages;
  final VoidCallback onRemove;
  final VoidCallback onOpenChildren;

  @override
  Widget build(BuildContext context) {
    return Row(
      crossAxisAlignment: CrossAxisAlignment.start,
      children: [
        Expanded(
          child: TextFormField(
            key: ValueKey('idx-title-${identityHashCode(draft)}'),
            initialValue: draft.titulo,
            enabled: enabled,
            decoration: const InputDecoration(
              labelText: 'Título',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => draft.titulo = v,
            validator: (value) {
              if (draft.isBlank) return null;
              final title = value?.trim() ?? '';
              if (title.isEmpty) return 'Informe o título.';
              if (title.length > 255) return 'Máximo 255.';
              return null;
            },
          ),
        ),
        const SizedBox(width: 8),
        SizedBox(
          width: 72,
          child: TextFormField(
            key: ValueKey('idx-page-${identityHashCode(draft)}'),
            initialValue: draft.pagina,
            enabled: enabled,
            keyboardType: TextInputType.number,
            inputFormatters: [
              FilteringTextInputFormatter.digitsOnly,
            ],
            decoration: const InputDecoration(
              labelText: 'Pág.',
              border: OutlineInputBorder(),
              isDense: true,
            ),
            onChanged: (v) => draft.pagina = v,
            validator: (value) {
              if (draft.isBlank) return null;
              final page = value?.trim() ?? '';
              final n = int.tryParse(page);
              if (n == null || n < 1) return 'Inválida';
              if (maxPages != null && n > maxPages!) {
                return 'Máx $maxPages';
              }
              return null;
            },
          ),
        ),
        IconButton(
          tooltip: 'Subíndices',
          onPressed: enabled ? onOpenChildren : null,
          icon: const Icon(Icons.chevron_right),
        ),
        IconButton(
          tooltip: 'Remover',
          onPressed: enabled ? onRemove : null,
          icon: const Icon(Icons.delete_outline),
        ),
      ],
    );
  }
}
