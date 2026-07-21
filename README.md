# BookShelf

Sistema de gestão de livros e índices hierárquicos: API Laravel (`backend/`), app Flutter (`mobile/`) e PostgreSQL via Docker Compose na raiz.

## Como rodar

```bash
# API + Postgres
docker compose up --build -d
docker compose exec app php artisan key:generate
docker compose exec app php artisan migrate

# Testes (banco bookshelf_test)
docker compose exec app php artisan test

# App Flutter (com a API no ar)
cd mobile
flutter pub get
flutter run
```

API em `http://localhost:8000`. No emulador Android, o app usa `http://10.0.2.2:8000/api` (`mobile/lib/services/api_client.dart`); em dispositivo físico ou iOS, ajuste o host.

## Arquitetura

```text
Flutter (mobile)  --Bearer Sanctum-->  Laravel API (backend)  -->  Postgres 16
                                              |
                                         pg_trgm (GIN)
                                         busca e equivalents
```

- `backend/` — API REST (Sanctum, livros, índices, similaridade)
- `mobile/` — app Flutter (auth, listagem/filtros, detalhes, CRUD)
- `docker-compose.yml` — serviços `app` e `db`; init em `docker/postgres/init/` cria também `bookshelf_test`

## Decisões técnicas

**Autenticação.** Sanctum com personal access tokens. `POST /api/register` e `POST /api/login` são públicos; o restante exige `Authorization: Bearer`. O Flutter persiste o token com `flutter_secure_storage`.

**Índices hierárquicos.** Tabela `book_indices` com `parent_id` nullable. Create/update recebem a árvore completa em `indices`/`subindices` e sincronizam recursivamente. Ao deletar o livro, os índices saem por `cascadeOnDelete`.

**Filtros de listagem.** `titulo` busca em `normalized_title` (LIKE parcial + similaridade). `titulo_do_indice` retorna livros com índice correspondente e mantém os ascendentes na árvore da resposta.

**Similaridade semântica.** Títulos são normalizados no save (ASCII, minúsculas, sem pontuação) para ignorar acento e case. Extensão `pg_trgm`, operador `%`, função `similarity` e índice GIN permitem comparar títulos em escala. Endpoint: `GET /api/books/{book}/equivalents`.

**Edição e ownership.** Update substitui dados base e a árvore de índices. Só o publicador (`user_id`) edita ou deleta; caso contrário, 403.

**Frontend.** Telas de login/registro, listagem com filtros, detalhes (índices navegáveis) e formulário de criação/edição/exclusão. Estado com `ChangeNotifier`.

**Testes.** Pest aponta para Postgres `bookshelf_test` no host `db` (`phpunit.xml`), isolado do banco de desenvolvimento.
