<?php

namespace App\Http\Controllers\Api;

use App\Http\Controllers\Controller;
use App\Models\Book;
use App\Services\BookService;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Validator;

class BookController extends Controller
{
    /**
     * Display a listing of the resource.
     */
    public function index(Request $request, BookService $service)
    {
        $filters = $request->validate([
            'titulo' => ['sometimes', 'string', 'max:255'],
            'titulo_do_indice' => ['sometimes', 'string', 'max:255'],
        ]);

        return $service->list($filters);
    }

    /**
     * Store a newly created resource in storage.
     */
    public function store(Request $request, BookService $service)
    {
        $validated = $this->validateBook($request);
        $book = $service->create($request->user(), $validated);

        return response()->json($service->toArray($book), 201);
    }

    /**
     * Display the specified resource.
     */
    public function show(Book $book, BookService $service)
    {
        $book->load(['user', 'indexes']);

        return response()->json($service->toArray($book));
    }

    /**
     * Update the specified resource in storage.
     */
    public function update(Request $request, Book $book, BookService $service)
    {
        if ($response = $this->ensureOwner($request, $book)) {
            return $response;
        }

        $validated = $this->validateBook($request);
        $book = $service->update($book, $validated);

        return response()->json($service->toArray($book));
    }

    /**
     * Remove the specified resource from storage.
     */
    public function destroy(Request $request, Book $book, BookService $service)
    {
        if ($response = $this->ensureOwner($request, $book)) {
            return $response;
        }

        $service->delete($book);

        return response()->json(null, 204);
    }

    /**
     * List books with titles semantically similar to the given book.
     */
    public function equivalents(Book $book): JsonResponse
    {
        $books = Book::query()->similarTo($book)->get();

        return response()->json($books->map(fn (Book $equivalent) => [
            'id' => $equivalent->id,
            'titulo' => $equivalent->title,
            'similarity_score' => round((float) $equivalent->similarity_score, 2),
        ])->values());
    }

    /**
     * @return array{titulo: string, numero_paginas: int, indices?: array}
     */
    private function validateBook(Request $request): array
    {
        $validated = $request->validate([
            'titulo' => ['required', 'string', 'max:255'],
            'numero_paginas' => ['required', 'integer', 'min:1'],
            'indices' => ['nullable', 'array'],
        ]);

        $this->validateIndices(
            $validated['indices'] ?? [],
            $validated['numero_paginas']
        );

        return $validated;
    }

    private function ensureOwner(Request $request, Book $book): ?JsonResponse
    {
        if ($request->user()->id !== $book->user_id) {
            return response()->json(['message' => 'Não autorizado.'], 403);
        }

        return null;
    }

    private function validateIndices(array $indices, int $maxPage): void
    {
        foreach ($indices as $index) {
            Validator::make($index, [
                'titulo' => ['required', 'string', 'max:255'],
                'pagina' => ['required', 'integer', 'min:1', 'max:'.$maxPage],
                'subindices' => ['nullable', 'array'],
            ])->validate();

            $this->validateIndices($index['subindices'] ?? [], $maxPage);
        }
    }
}
