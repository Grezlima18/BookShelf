<?php

namespace App\Models;

use Illuminate\Database\Eloquent\Attributes\Fillable;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

#[Fillable(['title', 'pages', 'user_id'])]
class Book extends Model
{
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
