<?php

namespace App\Models;

use Database\Factories\BookIndexFactory;
use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable(['book_id', 'parent_id', 'title', 'page'])]
class BookIndex extends Model
{
    /** @use HasFactory<BookIndexFactory> */
    use HasFactory;

    protected static function booted(): void
    {
        static::saving(function (BookIndex $index): void {
            if ($index->isDirty('title')) {
                $index->normalized_title = Book::normalizeTitle($index->title);
            }
        });
    }

    public function book(): BelongsTo
    {
        return $this->belongsTo(Book::class);
    }

    public function parent(): BelongsTo
    {
        return $this->belongsTo(BookIndex::class, 'parent_id');
    }

    public function children(): HasMany
    {
        return $this->hasMany(BookIndex::class, 'parent_id')->with('children');
    }
}
