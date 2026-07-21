<?php

use App\Models\Book;
use App\Models\User;
use Laravel\Sanctum\Sanctum;

test('equivalents require authentication', function () {
    $book = Book::factory()->create();

    $this->getJson("/api/books/{$book->id}/equivalents")->assertUnauthorized();
});

test('equivalents exclude the source book and return similarity shape', function () {
    $user = User::factory()->create();
    Sanctum::actingAs($user);

    $source = Book::factory()->for($user)->create(['title' => 'Clean Code']);
    $similar = Book::factory()->for($user)->create(['title' => 'Clean Kode']);
    Book::factory()->for($user)->create(['title' => 'Quantum Physics Manual']);

    $response = $this->getJson("/api/books/{$source->id}/equivalents")
        ->assertOk()
        ->assertJsonFragment([
            'id' => $similar->id,
            'titulo' => 'Clean Kode',
        ]);

    $ids = collect($response->json())->pluck('id');

    expect($ids)->not->toContain($source->id)
        ->and($response->json('0'))->toHaveKeys(['id', 'titulo', 'similarity_score'])
        ->and($response->json('0.similarity_score'))->toBeGreaterThanOrEqual(Book::SIMILARITY_THRESHOLD);
});

test('equivalents respect similarity limit', function () {
    $user = User::factory()->create();
    Sanctum::actingAs($user);

    $source = Book::factory()->for($user)->create(['title' => 'Clean Code Handbook']);

    foreach (range(1, Book::SIMILARITY_LIMIT + 3) as $i) {
        Book::factory()->for($user)->create([
            'title' => "Clean Code Handbook Volume {$i}",
        ]);
    }

    $this->getJson("/api/books/{$source->id}/equivalents")
        ->assertOk()
        ->assertJsonCount(Book::SIMILARITY_LIMIT);
});
