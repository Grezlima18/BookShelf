<?php

namespace App\Models;

use Database\Factories\BookFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Str;

#[Fillable(['title', 'pages', 'user_id'])]
class Book extends Model
{
    /** @use HasFactory<BookFactory> */
    use HasFactory;

    public const SIMILARITY_THRESHOLD = 0.4;

    public const SIMILARITY_LIMIT = 15;

    protected static function booted(): void
    {
        static::saving(function (Book $book): void {
            if ($book->isDirty('title')) {
                $book->normalized_title = self::normalizeTitle($book->title);
            }
        });
    }

    public static function normalizeTitle(string $title): string
    {
        $normalized = Str::lower(Str::ascii($title));
        $normalized = preg_replace('/[^\p{L}\p{N}\s]+/u', ' ', $normalized) ?? '';
        $normalized = preg_replace('/\s+/u', ' ', $normalized) ?? '';

        return trim($normalized);
    }

    /**
     * @param  Builder<Book>  $query
     * @return Builder<Book>
     */
    public function scopeSimilarTo(Builder $query, Book $book): Builder
    {
        $normalizedTitle = $book->normalized_title;

        return $query
            ->select('books.*')
            ->selectRaw('similarity(normalized_title, ?) as similarity_score', [$normalizedTitle])
            ->where('books.id', '!=', $book->id)
            ->whereRaw('normalized_title % ?', [$normalizedTitle])
            ->whereRaw('similarity(normalized_title, ?) >= ?', [
                $normalizedTitle,
                self::SIMILARITY_THRESHOLD,
            ])
            ->orderByDesc('similarity_score')
            ->limit(self::SIMILARITY_LIMIT);
    }

    public function user(): BelongsTo
    {
        return $this->belongsTo(User::class);
    }

    public function indexes(): HasMany
    {
        return $this->hasMany(BookIndex::class)->whereNull('parent_id')->with('children');
    }

    public function allIndexes(): HasMany
    {
        return $this->hasMany(BookIndex::class);
    }
}
