<?php

use App\Models\Book;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

uses(TestCase::class, RefreshDatabase::class);

test('normalizeTitle lowercases ascii removes punctuation and collapses spaces', function (string $input, string $expected) {
    expect(Book::normalizeTitle($input))->toBe($expected);
})->with([
    'lowercase' => ['HELLO WORLD', 'hello world'],
    'ascii accents' => ['Ação & Café', 'acao cafe'],
    'punctuation' => ['Clean-Code!!!', 'clean code'],
    'collapse spaces' => ['  too   many   spaces  ', 'too many spaces'],
]);

test('saving a book stores normalized_title', function () {
    $book = Book::factory()->for(User::factory())->create([
        'title' => 'Ação & Café!!!',
    ]);

    expect($book->fresh()->normalized_title)->toBe('acao cafe');
});
