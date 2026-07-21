<?php

use App\Models\Book;
use App\Models\User;
use Laravel\Sanctum\Sanctum;

test('user can create a book without indexes', function () {
    Sanctum::actingAs(User::factory()->create(['name' => 'Publisher']));

    $response = $this->postJson('/api/books', [
        'titulo' => 'Clean Code',
        'numero_paginas' => 400,
    ]);

    $response->assertCreated()
        ->assertJsonPath('titulo', 'Clean Code')
        ->assertJsonPath('numero_paginas', 400)
        ->assertJsonPath('usuario_publicador.nome', 'Publisher')
        ->assertJsonPath('indices', []);
});

test('user can create a book with nested indexes', function () {
    Sanctum::actingAs(User::factory()->create());

    $response = $this->postJson('/api/books', [
        'titulo' => 'Domain-Driven Design',
        'numero_paginas' => 500,
        'indices' => [
            [
                'titulo' => 'Part I',
                'pagina' => 1,
                'subindices' => [
                    ['titulo' => 'Chapter 1', 'pagina' => 10],
                ],
            ],
        ],
    ]);

    $response->assertCreated()
        ->assertJsonPath('indices.0.titulo', 'Part I')
        ->assertJsonPath('indices.0.subindices.0.titulo', 'Chapter 1')
        ->assertJsonPath('indices.0.subindices.0.pagina', 10);
});

test('books index is paginated', function () {
    $user = User::factory()->create();
    Sanctum::actingAs($user);

    Book::factory()->count(16)->for($user)->create();

    $this->getJson('/api/books')
        ->assertOk()
        ->assertJsonCount(15, 'data')
        ->assertJsonPath('per_page', 15)
        ->assertJsonPath('total', 16);
});

test('user can show a book', function () {
    $user = User::factory()->create();
    Sanctum::actingAs($user);
    $book = Book::factory()->for($user)->create(['title' => 'Refactoring']);

    $this->getJson("/api/books/{$book->id}")
        ->assertOk()
        ->assertJsonPath('titulo', 'Refactoring');
});

test('owner can update a book', function () {
    $user = User::factory()->create();
    Sanctum::actingAs($user);
    $book = Book::factory()->for($user)->create(['title' => 'Old Title']);

    $this->putJson("/api/books/{$book->id}", [
        'titulo' => 'New Title',
        'numero_paginas' => 120,
        'indices' => [],
    ])
        ->assertOk()
        ->assertJsonPath('titulo', 'New Title')
        ->assertJsonPath('numero_paginas', 120);
});

test('owner can delete a book', function () {
    $user = User::factory()->create();
    Sanctum::actingAs($user);
    $book = Book::factory()->for($user)->create();

    $this->deleteJson("/api/books/{$book->id}")->assertNoContent();

    expect(Book::query()->find($book->id))->toBeNull();
});

test('user cannot update another users book', function () {
    Sanctum::actingAs(User::factory()->create());
    $book = Book::factory()->create();

    $this->putJson("/api/books/{$book->id}", [
        'titulo' => 'Hacked',
        'numero_paginas' => 10,
    ])->assertForbidden();
});

test('user cannot delete another users book', function () {
    Sanctum::actingAs(User::factory()->create());
    $book = Book::factory()->create();

    $this->deleteJson("/api/books/{$book->id}")->assertForbidden();
});

test('book title is required', function () {
    Sanctum::actingAs(User::factory()->create());

    $this->postJson('/api/books', [
        'numero_paginas' => 100,
    ])->assertUnprocessable();
});

test('book pages must be at least one', function () {
    Sanctum::actingAs(User::factory()->create());

    $this->postJson('/api/books', [
        'titulo' => 'Invalid',
        'numero_paginas' => 0,
    ])->assertUnprocessable();
});

test('index page must be within book page count including nested', function () {
    Sanctum::actingAs(User::factory()->create());

    $this->postJson('/api/books', [
        'titulo' => 'Short Book',
        'numero_paginas' => 50,
        'indices' => [
            [
                'titulo' => 'Chapter',
                'pagina' => 1,
                'subindices' => [
                    ['titulo' => 'Too Far', 'pagina' => 99],
                ],
            ],
        ],
    ])->assertUnprocessable();
});
