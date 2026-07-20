<?php

namespace App\Services;

use App\Models\Book;
use App\Models\BookIndex;
use App\Models\User;
use Illuminate\Contracts\Pagination\LengthAwarePaginator;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\DB;

class BookService
{
    public function list(array $filters = []): LengthAwarePaginator
    {
        $indexTitle = $filters['titulo_do_indice'] ?? null;

        $books = Book::query()
            ->with(array_filter(['user', 'indexes', $indexTitle ? 'allIndexes' : null]))
            ->tap(fn (Builder $q) => $this->applyFilters($q, $filters))
            ->latest()
            ->paginate(15);

        $books->getCollection()->transform(
            fn (Book $book) => $this->toArray($book, $indexTitle)
        );

        return $books;
    }

    public function create(User $user, array $data): Book
    {
        return DB::transaction(function () use ($user, $data) {
            $book = $user->books()->create($this->bookAttributes($data));
            $this->createIndexes($book, $data['indices'] ?? []);

            return $book->load(['user', 'indexes']);
        });
    }

    public function update(Book $book, array $data): Book
    {
        return DB::transaction(function () use ($book, $data) {
            $book->update($this->bookAttributes($data));
            $this->syncIndexes($book, $data['indices'] ?? []);

            return $book->load(['user', 'indexes']);
        });
    }

    public function delete(Book $book): void
    {
        $book->delete();
    }

    public function toArray(Book $book, ?string $indexTitleFilter = null): array
    {
        $allowedIds = $indexTitleFilter
            ? $this->allowedIndexIds($book->allIndexes, $indexTitleFilter)
            : null;

        return [
            'id' => $book->id,
            'titulo' => $book->title,
            'usuario_publicador' => [
                'id' => $book->user->id,
                'nome' => $book->user->name,
            ],
            'numero_paginas' => $book->pages,
            'indices' => $this->mapIndexes($book->indexes, $allowedIds),
        ];
    }

    private function applyFilters(Builder $query, array $filters): void
    {
        $query
            ->when(
                $filters['titulo'] ?? null,
                fn (Builder $q, string $titulo) => $this->whereTitleLike($q, 'title', $titulo)
            )
            ->when(
                $filters['titulo_do_indice'] ?? null,
                fn (Builder $q, string $titulo) => $q->whereHas(
                    'allIndexes',
                    fn (Builder $q) => $this->whereTitleLike($q, 'title', $titulo)
                )
            );
    }

    private function whereTitleLike(Builder $query, string $column, string $value): Builder
    {
        return $query->whereRaw(
            "LOWER({$column}) LIKE ?",
            ['%'.mb_strtolower($value).'%']
        );
    }

    /**
     * @return array{title: string, pages: int}
     */
    private function bookAttributes(array $data): array
    {
        return [
            'title' => $data['titulo'],
            'pages' => $data['numero_paginas'],
        ];
    }

    /**
     * @param  list<array{titulo: string, pagina: int, subindices?: array}>  $indices
     */
    private function syncIndexes(Book $book, array $indices): void
    {
        BookIndex::where('book_id', $book->id)->update(['parent_id' => null]);
        BookIndex::where('book_id', $book->id)->delete();
        $this->createIndexes($book, $indices);
    }

    /**
     * @param  list<array{titulo: string, pagina: int, subindices?: array}>  $indices
     */
    private function createIndexes(Book $book, array $indices, ?int $parentId = null): void
    {
        foreach ($indices as $index) {
            $created = BookIndex::create([
                'book_id' => $book->id,
                'parent_id' => $parentId,
                'title' => $index['titulo'],
                'page' => $index['pagina'],
            ]);

            $this->createIndexes($book, $index['subindices'] ?? [], $created->id);
        }
    }

    /**
     * @return array<int, true>
     */
    private function allowedIndexIds(Collection $allIndexes, string $titulo): array
    {
        $byId = $allIndexes->keyBy('id');
        $titulo = mb_strtolower($titulo);
        $allowed = [];

        foreach ($allIndexes as $index) {
            if (! str_contains(mb_strtolower($index->title), $titulo)) {
                continue;
            }

            $current = $index;
            while ($current) {
                $allowed[$current->id] = true;
                $current = $current->parent_id
                    ? $byId->get($current->parent_id)
                    : null;
            }
        }

        return $allowed;
    }

    /**
     * @param  array<int, true>|null  $allowedIds
     */
    private function mapIndexes(Collection $indexes, ?array $allowedIds = null): array
    {
        return $indexes
            ->when(
                $allowedIds !== null,
                fn (Collection $c) => $c->filter(fn (BookIndex $i) => isset($allowedIds[$i->id]))
            )
            ->map(fn (BookIndex $index) => [
                'titulo' => $index->title,
                'pagina' => $index->page,
                'subindices' => $this->mapIndexes($index->children, $allowedIds),
            ])
            ->values()
            ->all();
    }
}
