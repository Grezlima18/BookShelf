<?php

namespace Database\Factories;

use App\Models\Book;
use App\Models\BookIndex;
use Illuminate\Database\Eloquent\Factories\Factory;

/**
 * @extends Factory<BookIndex>
 */
class BookIndexFactory extends Factory
{
    protected $model = BookIndex::class;

    /**
     * @return array<string, mixed>
     */
    public function definition(): array
    {
        return [
            'book_id' => Book::factory(),
            'parent_id' => null,
            'title' => fake()->words(3, true),
            'page' => fake()->numberBetween(1, 50),
        ];
    }
}
