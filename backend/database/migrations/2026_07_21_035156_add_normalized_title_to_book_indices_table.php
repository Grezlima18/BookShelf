<?php

use App\Models\Book;
use App\Models\BookIndex;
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
        Schema::table('book_indices', function (Blueprint $table) {
            $table->string('normalized_title')->default('');
        });

        BookIndex::query()->orderBy('id')->chunkById(100, function ($indexes): void {
            foreach ($indexes as $index) {
                $index->normalized_title = Book::normalizeTitle($index->title);
                $index->saveQuietly();
            }
        });

        if (DB::getDriverName() === 'pgsql') {
            DB::statement('CREATE INDEX book_indices_normalized_title_trgm_idx ON book_indices USING GIN (normalized_title gin_trgm_ops)');
        } else {
            Schema::table('book_indices', function (Blueprint $table) {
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
            DB::statement('DROP INDEX IF EXISTS book_indices_normalized_title_trgm_idx');
        } else {
            Schema::table('book_indices', function (Blueprint $table) {
                $table->dropIndex(['normalized_title']);
            });
        }

        Schema::table('book_indices', function (Blueprint $table) {
            $table->dropColumn('normalized_title');
        });
    }
};
