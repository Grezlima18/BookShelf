<?php

use App\Models\Book;
use App\Models\BookIndex;
use App\Models\User;
use Laravel\Sanctum\Sanctum;

test('titulo filter finds books by normalized like match', function () {
    $user = User::factory()->create();
    Sanctum::actingAs($user);

    $match = Book::factory()->for($user)->create(['title' => 'Ação & Café!!!']);
    Book::factory()->for($user)->create(['title' => 'Unrelated Title']);

    $this->getJson('/api/books?titulo=acao cafe')
        ->assertOk()
        ->assertJsonCount(1, 'data')
        ->assertJsonPath('data.0.id', $match->id);
});

test('titulo filter finds books by similarity', function () {
    $user = User::factory()->create();
    Sanctum::actingAs($user);

    $match = Book::factory()->for($user)->create(['title' => 'Clean Code']);
    Book::factory()->for($user)->create(['title' => 'Quantum Physics Manual']);

    $this->getJson('/api/books?titulo=Clean Kode')
        ->assertOk()
        ->assertJsonPath('data.0.id', $match->id);
});

test('titulo_do_indice filter finds books containing matching indexes', function () {
    $user = User::factory()->create();
    Sanctum::actingAs($user);

    $match = Book::factory()->for($user)->create(['title' => 'Book With Index']);
    BookIndex::factory()->for($match)->create(['title' => 'Introduction to Patterns', 'page' => 1]);

    $other = Book::factory()->for($user)->create(['title' => 'Other Book']);
    BookIndex::factory()->for($other)->create(['title' => 'Appendix', 'page' => 1]);

    $this->getJson('/api/books?titulo_do_indice=Introduction')
        ->assertOk()
        ->assertJsonCount(1, 'data')
        ->assertJsonPath('data.0.id', $match->id);
});

test('titulo_do_indice filter prunes index tree keeping ancestors', function () {
    $user = User::factory()->create();
    Sanctum::actingAs($user);

    $book = Book::factory()->for($user)->create(['title' => 'Tree Book', 'pages' => 200]);

    $partOne = BookIndex::factory()->for($book)->create(['title' => 'Part I', 'page' => 1]);
    BookIndex::factory()->for($book)->create([
        'parent_id' => $partOne->id,
        'title' => 'Matching Chapter',
        'page' => 10,
    ]);
    BookIndex::factory()->for($book)->create([
        'parent_id' => $partOne->id,
        'title' => 'Appendix Notes',
        'page' => 20,
    ]);

    $partTwo = BookIndex::factory()->for($book)->create(['title' => 'Part II', 'page' => 50]);
    BookIndex::factory()->for($book)->create([
        'parent_id' => $partTwo->id,
        'title' => 'Unrelated Leaf',
        'page' => 60,
    ]);

    $response = $this->getJson('/api/books?titulo_do_indice=Matching Chapter')
        ->assertOk()
        ->assertJsonCount(1, 'data');

    $indices = $response->json('data.0.indices');

    expect($indices)->toHaveCount(1)
        ->and($indices[0]['titulo'])->toBe('Part I')
        ->and($indices[0]['subindices'])->toHaveCount(1)
        ->and($indices[0]['subindices'][0]['titulo'])->toBe('Matching Chapter');
});
