<?php

use App\Models\User;
use Laravel\Sanctum\Sanctum;

test('register returns 201 with token and user', function () {
    $response = $this->postJson('/api/register', [
        'name' => 'Ada Lovelace',
        'email' => 'ada@example.com',
        'password' => 'password',
    ]);

    $response->assertCreated()
        ->assertJsonStructure(['token', 'user' => ['id', 'name', 'email']]);
});

test('register rejects duplicate email', function () {
    User::factory()->create(['email' => 'ada@example.com']);

    $this->postJson('/api/register', [
        'name' => 'Ada',
        'email' => 'ada@example.com',
        'password' => 'password',
    ])->assertUnprocessable();
});

test('register rejects short password', function () {
    $this->postJson('/api/register', [
        'name' => 'Ada',
        'email' => 'ada@example.com',
        'password' => 'short',
    ])->assertUnprocessable();
});

test('login returns token for valid credentials', function () {
    User::factory()->create([
        'email' => 'ada@example.com',
        'password' => 'password',
    ]);

    $this->postJson('/api/login', [
        'email' => 'ada@example.com',
        'password' => 'password',
    ])
        ->assertOk()
        ->assertJsonStructure(['token', 'user']);
});

test('login rejects invalid credentials', function () {
    User::factory()->create([
        'email' => 'ada@example.com',
        'password' => 'password',
    ]);

    $this->postJson('/api/login', [
        'email' => 'ada@example.com',
        'password' => 'wrong-password',
    ])->assertUnprocessable();
});

test('logout invalidates the current token', function () {
    $user = User::factory()->create();
    $token = $user->createToken('api')->plainTextToken;

    $this->withToken($token)
        ->postJson('/api/logout')
        ->assertOk();

    $this->app['auth']->forgetGuards();

    $this->withToken($token)
        ->getJson('/api/user')
        ->assertUnauthorized();
});

test('protected routes require authentication', function () {
    $this->getJson('/api/books')->assertUnauthorized();
});

test('authenticated user can fetch their profile', function () {
    Sanctum::actingAs(User::factory()->create(['name' => 'Ada Lovelace']));

    $this->getJson('/api/user')
        ->assertOk()
        ->assertJsonPath('name', 'Ada Lovelace');
});
