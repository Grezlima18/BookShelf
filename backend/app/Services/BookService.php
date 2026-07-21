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
                fn (Builder $q, string $titulo) => $this->whereNormalizedTitleMatches($q, $titulo)
            )
            ->when(
                $filters['titulo_do_indice'] ?? null,
                fn (Builder $q, string $titulo) => $q->whereHas(
                    'allIndexes',
                    fn (Builder $q) => $this->whereNormalizedTitleMatches($q, $titulo)
                )
            );
    }

    private function whereNormalizedTitleMatches(Builder $query, string $titulo): Builder
    {
        $normalized = Book::normalizeTitle($titulo);

        return $query->where(function (Builder $q) use ($normalized): void {
            $q->where('normalized_title', 'like', '%'.$normalized.'%')
                ->orWhere(function (Builder $q) use ($normalized): void {
                    $q->whereRaw('normalized_title % ?', [$normalized])
                        ->whereRaw('similarity(normalized_title, ?) >= ?', [
                            $normalized,
                            Book::SIMILARITY_THRESHOLD,
                        ]);
                });
        });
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
        $normalizedFilter = Book::normalizeTitle($titulo);
        $allowed = [];

        foreach ($allIndexes as $index) {
            $normalizedIndex = $index->normalized_title !== ''
                ? $index->normalized_title
                : Book::normalizeTitle($index->title);

            if (
                ! str_contains($normalizedIndex, $normalizedFilter)
                && ! $this->normalizedTitlesAreSimilar($normalizedIndex, $normalizedFilter)
            ) {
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

    private function normalizedTitlesAreSimilar(string $left, string $right): bool
    {
        if ($left === '' || $right === '') {
            return false;
        }

        similar_text($left, $right, $percent);

        return ($percent / 100) >= Book::SIMILARITY_THRESHOLD;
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
