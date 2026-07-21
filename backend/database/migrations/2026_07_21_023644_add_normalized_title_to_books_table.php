<?php

use App\Models\Book;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    /**
     * Run the migrations.
     */
    public function up(): void
    {
        Schema::table('books', function (Blueprint $table) {
            $table->string('normalized_title')->default('');
        });

        Book::query()->orderBy('id')->chunkById(100, function ($books): void {
            foreach ($books as $book) {
                $book->normalized_title = Book::normalizeTitle($book->title);
                $book->saveQuietly();
            }
        });

        if (DB::getDriverName() === 'pgsql') {
            DB::statement('CREATE INDEX books_normalized_title_trgm_idx ON books USING GIN (normalized_title gin_trgm_ops)');
        } else {
            Schema::table('books', function (Blueprint $table) {
                $table->index('normalized_title');
            });
        }
    }

    /**
     * Reverse the migrations.
     */
    public function down(): void
    {
        if (DB::getDriverName() === 'pgsql') {
            DB::statement('DROP INDEX IF EXISTS books_normalized_title_trgm_idx');
        } else {
            Schema::table('books', function (Blueprint $table) {
                $table->dropIndex(['normalized_title']);
            });
        }

        Schema::table('books', function (Blueprint $table) {
            $table->dropColumn('normalized_title');
        });
    }
};
