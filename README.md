# BookShelf

Sistema de gestão de livros e índices hierárquicos: API Laravel (`backend/`), app Flutter (`mobile/`) e PostgreSQL via Docker Compose na raiz.

## Pré-requisitos

- Docker e Docker Compose
- Flutter (para o app mobile)
- No Windows: Modo de desenvolvedor ativado (necessário para plugins Flutter com symlink). Abra as configurações com:

```powershell
start ms-settings:developers
```

Ative **Developer Mode** / **Modo de desenvolvedor**, feche e reabra o terminal.

## Como rodar

### 1. Configurar o backend (`.env`)

Na raiz do repositório:

```bash
cp backend/.env.example backend/.env
```

O Compose injeta as variáveis de banco no container (`DB_HOST=db`, `DB_DATABASE=bookshelf`, etc.). O arquivo `.env` precisa existir no host — sem ele, comandos como `php artisan key:generate` falham.

### 2. Subir API + Postgres

```bash
docker compose up --build -d
```

Na primeira execução o container `app` roda `composer install` (o `vendor` não vem no Git e o volume do Compose sobrescreve o que foi gerado no build). Aguarde terminar antes de rodar Artisan:

```bash
docker compose ps
docker compose logs -f app
```

Confirmação rápida de que as dependências estão prontas:

```bash
docker compose exec app ls vendor/autoload.php
```

### 3. Chave da aplicação e migrations

```bash
docker compose exec app php artisan key:generate
docker compose exec app php artisan migrate
```

API em `http://localhost:8000`.

### 4. Testes (opcional)

```bash
docker compose exec app php artisan test
```

Usa o banco `bookshelf_test` (criado no init do Postgres).

### 5. App Flutter

Com a API no ar:

```bash
cd mobile
flutter pub get
flutter run
```

No emulador Android a URL padrão é `http://10.0.2.2:8000/api` (`mobile/lib/services/api_client.dart`). Em dispositivo físico ou iOS, ajuste o host para o IP da máquina que roda o Docker.

Se o `flutter pub get` avisar sobre symlink / Developer Mode, volte aos pré-requisitos e ative o Modo de desenvolvedor.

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

**Docker e `vendor`.** O Compose monta `./backend` sobre `/var/www/html`, então o `vendor` gerado no build da imagem é sobrescrito. O `CMD` do container roda `composer install` na subida, com o volume já montado.
