# 02 — Modelo Relacional

> **Requisito do edital:** R2 — Modelo Relacional (PK, FK, domínios, consistente com o ER)
> **Base:** `docs/01_modelo_er.md` (Etapa 1) · **SGBD alvo:** PostgreSQL 16
> **Validação:** todas as tabelas, FKs, CHECKs e índices deste documento foram criados e testados num PostgreSQL 16 (48 testes de regras, 0 falhas).

---

## 1. Convenções

| Tema | Regra adotada |
|---|---|
| Nomes | Tabelas e colunas em inglês, `snake_case`, tabelas no plural |
| PK transacional | `UUID` com `DEFAULT gen_random_uuid()` |
| PK de catálogo | `SERIAL` (inteiro com sequência) — `roles`, `plans`, `categories`, `sections`, `audio_contents`, `flashcards` |
| PK da tabela associativa | Composta: `user_roles (user_id, role_id)` |
| Datas/horas | `TIMESTAMPTZ(3)` (precisão de milissegundos, padrão do Prisma) |
| Dinheiro | `INTEGER` em centavos |
| Auditoria | `created_at` e `updated_at` `NOT NULL DEFAULT now()` em todas as tabelas; `updated_at` mantido por trigger |
| Soft delete | `deleted_at` apenas em `users` e `subscriptions` |
| Nomes de constraints | Padrão do Prisma, para coincidir com a migration da Etapa 4: `<tabela>_pkey`, `<tabela>_<coluna>_fkey`, `<tabela>_<colunas>_key` (UNIQUE), `<tabela>_<colunas>_idx` (índice). Regras escritas à mão: `ck_<tabela>_<regra>` (CHECK) e `uq_<tabela>_<regra>` (UNIQUE parcial) |
| ON UPDATE | `CASCADE` em todas as FKs (padrão do Prisma; PKs não são alteradas na prática) |
| ON DELETE | `RESTRICT` nas FKs de negócio. `CASCADE` somente em (a) filhas de catálogo — `sections`, `audio_contents`, `flashcards` — e (b) tentativas apagadas junto com a sua sessão (`flashcard_attempts.session_id`) |

**Efeito prático do ON DELETE:** apagar um áudio do catálogo leva junto seus flashcards, mas o banco **bloqueia** a operação se algum usuário já tiver progresso, sessões, tentativas ou revisões ligadas a ele — o histórico do aluno nunca é perdido por cascata.

---

## 2. Esquema relacional (notação textual)

Legenda: **negrito** = chave primária · _itálico_ → tabela = chave estrangeira e tabela referenciada.

**Bloco A — Identidade e acesso**

- `users` (**id**, full_name, email, password_hash, phone, birth_date, cpf_hash, cpf_last3, is_active, email_verified_at, last_login_at, created_at, updated_at, deleted_at)
- `addresses` (**id**, _user_id_ → users, cep, street, number, complement, neighborhood, city, state, country, is_default, created_at, updated_at)
- `roles` (**id**, code, name, description, created_at, updated_at)
- `user_roles` (**_user_id_** → users, **_role_id_** → roles, created_at, updated_at)
- `refresh_tokens` (**id**, _user_id_ → users, token_hash, expires_at, revoked_at, created_at, updated_at)

**Bloco B — Comercial**

- `plans` (**id**, code, name, price_cents, currency, cycle, flashcard_limit, has_full_content, allows_own_api_key, is_active, created_at, updated_at)
- `subscriptions` (**id**, _user_id_ → users, _plan_id_ → plans, status, started_at, ended_at, created_at, updated_at, deleted_at)
- `payment_methods` (**id**, _user_id_ → users, gateway, gateway_customer_id, card_token, brand, last4, exp_month, exp_year, is_default, created_at, updated_at)
- `payments` (**id**, _subscription_id_ → subscriptions, amount_cents, status, paid_at, gateway_payment_id, created_at, updated_at)

**Bloco C — Catálogo de conteúdo**

- `categories` (**id**, name, slug, description, is_free, order_index, created_at, updated_at)
- `sections` (**id**, _category_id_ → categories, name, description, order_index, created_at, updated_at)
- `audio_contents` (**id**, _section_id_ → sections, title, description, audio_url, transcript_text, duration_seconds, order_index, source_doc_url, source_version, is_free, created_at, updated_at)
- `flashcards` (**id**, _audio_content_id_ → audio_contents, question, expected_answer, alternative_answers, difficulty, order_index, created_at, updated_at)

**Bloco D — Progresso de escuta**

- `user_progress` (**id**, _user_id_ → users, _audio_content_id_ → audio_contents, status, completed_at, listened_seconds, created_at, updated_at)
- `listening_sessions` (**id**, _user_id_ → users, _audio_content_id_ → audio_contents, started_at, ended_at, seconds_played, created_at, updated_at)

**Bloco E — Flashcards (correção em lote)**

- `flashcard_sessions` (**id**, _user_id_ → users, _audio_content_id_ → audio_contents, status, started_at, completed_at, reviewed_at, ai_model, ai_feedback_batch, created_at, updated_at)
- `flashcard_attempts` (**id**, _user_id_ → users, _session_id_ → flashcard_sessions, _flashcard_id_ → flashcards, _api_key_id_ → user_api_keys, response_text, ai_feedback, ai_score, ai_model, is_correct, attempted_at, created_at, updated_at)

**Bloco F — Repetição espaçada**

- `review_schedules` (**id**, _user_id_ → users, _flashcard_id_ → flashcards, interval_days, ease_factor, repetitions, next_review_at, last_reviewed_at, status, created_at, updated_at)
- `review_logs` (**id**, _user_id_ → users, _flashcard_id_ → flashcards, reviewed_at, was_correct, interval_before, interval_after, created_at, updated_at)

**Bloco G — Chaves de API (plano Pro)**

- `user_api_keys` (**id**, _user_id_ → users, provider, encrypted_key, key_fingerprint, created_at, updated_at, revoked_at)

---

## 3. Domínios enumerados (`CREATE TYPE ... AS ENUM`)

| Tipo | Valores permitidos | Coluna(s) |
|---|---|---|
| `user_role` | `admin`, `student`, `support` | `roles.code` |
| `plan_code` | `free`, `premium`, `pro` | `plans.code` |
| `subscription_status` | `active`, `past_due`, `canceled`, `expired` | `subscriptions.status` |
| `payment_status` | `pending`, `paid`, `failed`, `refunded` | `payments.status` |
| `progress_status` | `locked`, `available`, `in_progress`, `completed` | `user_progress.status` |
| `session_status` | `in_progress`, `pending_review`, `reviewed` | `flashcard_sessions.status` |
| `review_status` | `active`, `graduated`, `suspended` | `review_schedules.status` |

Outros domínios são garantidos por `CHECK` (detalhados em cada tabela): intervalos de revisão {1, 3, 7, 14, 21, 30}, `difficulty` 1–3, `ai_score` 0–100, `cycle` (`monthly`/`yearly`), bandeiras de cartão, formatos de CEP, UF, e-mail, slug e hashes.

---

## 4. Tabelas detalhadas

### Bloco A — Identidade e acesso

#### 4.1 `users`

Pessoa cadastrada no app (aluno, suporte ou administrador).

**PK:** `users_pkey` (id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `id` | `UUID` | NOT NULL | `gen_random_uuid()` | PK |
| `full_name` | `VARCHAR(150)` | NOT NULL | — | CHECK |
| `email` | `CITEXT` | NOT NULL | — | UNIQUE, CHECK |
| `password_hash` | `VARCHAR(255)` | NOT NULL | — | — |
| `phone` | `VARCHAR(20)` | NULL | — | CHECK |
| `birth_date` | `DATE` | NULL | — | CHECK |
| `cpf_hash` | `CHAR(64)` | NULL | — | UNIQUE, CHECK |
| `cpf_last3` | `CHAR(3)` | NULL | — | CHECK |
| `is_active` | `BOOLEAN` | NOT NULL | `true` | — |
| `email_verified_at` | `TIMESTAMPTZ(3)` | NULL | — | — |
| `last_login_at` | `TIMESTAMPTZ(3)` | NULL | — | — |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `deleted_at` | `TIMESTAMPTZ(3)` | NULL | — | — |

**Unicidade**

- `users_email_key`: (email)
- `users_cpf_hash_key`: (cpf_hash)

**Regras CHECK**

- `ck_users_full_name` — Nome com pelo menos 3 caracteres úteis.<br>`char_length(btrim(full_name)) >= 3`
- `ck_users_email_format` — E-mail em formato válido.<br>`email ~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$'`
- `ck_users_phone_format` — Telefone só com dígitos (e `+` opcional).<br>`phone IS NULL OR phone ~ '^\+?[0-9]{10,15}$'`
- `ck_users_birth_date` — Data de nascimento plausível.<br>`birth_date IS NULL OR birth_date >= DATE '1900-01-01'`
- `ck_users_cpf_hash_format` — Hash do CPF com 64 hexadecimais.<br>`cpf_hash IS NULL OR cpf_hash ~ '^[0-9a-f]{64}$'`
- `ck_users_cpf_last3_format` — Últimos 3 dígitos numéricos.<br>`cpf_last3 IS NULL OR cpf_last3 ~ '^[0-9]{3}$'`
- `ck_users_cpf_pair` — CPF informado tem hash e últimos dígitos juntos, ou nenhum dos dois.<br>`(cpf_hash IS NULL) = (cpf_last3 IS NULL)`

#### 4.2 `addresses`

Endereços do usuário (1:N), com no máximo um principal.

**PK:** `addresses_pkey` (id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `id` | `UUID` | NOT NULL | `gen_random_uuid()` | PK |
| `user_id` | `UUID` | NOT NULL | — | FK → `users.id`, UNIQUE parcial |
| `cep` | `VARCHAR(10)` | NOT NULL | — | CHECK |
| `street` | `VARCHAR(200)` | NOT NULL | — | — |
| `number` | `VARCHAR(20)` | NOT NULL | — | — |
| `complement` | `VARCHAR(100)` | NULL | — | — |
| `neighborhood` | `VARCHAR(100)` | NOT NULL | — | — |
| `city` | `VARCHAR(100)` | NOT NULL | — | — |
| `state` | `VARCHAR(50)` | NOT NULL | — | CHECK |
| `country` | `CHAR(2)` | NOT NULL | `'BR'` | CHECK |
| `is_default` | `BOOLEAN` | NOT NULL | `false` | — |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |

**Chaves estrangeiras**

- `addresses_user_id_fkey`: `user_id` → `users(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE

**Unicidade parcial (somente SQL — ver seção 7)**

- `uq_addresses_one_default_per_user`: (user_id) `WHERE is_default` — No máximo um endereço principal por usuário.

**Regras CHECK**

- `ck_addresses_country_format` — País com 2 letras maiúsculas.<br>`country ~ '^[A-Z]{2}$'`
- `ck_addresses_cep_br` — No Brasil, CEP com 8 dígitos.<br>`country <> 'BR' OR cep ~ '^[0-9]{8}$'`
- `ck_addresses_state_br` — No Brasil, UF com 2 letras.<br>`country <> 'BR' OR state ~ '^[A-Z]{2}$'`

**Índices**

- `addresses_user_id_idx` (user_id) — Listar endereços do usuário; apoia a FK.

#### 4.3 `roles`

Catálogo de papéis de acesso (admin, student, support).

**PK:** `roles_pkey` (id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `id` | `SERIAL` | NOT NULL | sequência | PK |
| `code` | `user_role` | NOT NULL | — | UNIQUE |
| `name` | `VARCHAR(50)` | NOT NULL | — | — |
| `description` | `TEXT` | NULL | — | — |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |

**Unicidade**

- `roles_code_key`: (code)

#### 4.4 `user_roles`

Tabela associativa N:N entre usuários e papéis.

**PK:** `user_roles_pkey` (user_id, role_id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `user_id` | `UUID` | NOT NULL | — | PK, FK → `users.id` |
| `role_id` | `INTEGER` | NOT NULL | — | PK, FK → `roles.id` |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |

**Chaves estrangeiras**

- `user_roles_user_id_fkey`: `user_id` → `users(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE
- `user_roles_role_id_fkey`: `role_id` → `roles(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE

**Índices**

- `user_roles_role_id_idx` (role_id) — Listar usuários de um papel; apoia a FK (a PK já cobre `user_id`).

#### 4.5 `refresh_tokens`

Tokens de renovação de sessão; guarda-se apenas o hash.

**PK:** `refresh_tokens_pkey` (id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `id` | `UUID` | NOT NULL | `gen_random_uuid()` | PK |
| `user_id` | `UUID` | NOT NULL | — | FK → `users.id` |
| `token_hash` | `CHAR(64)` | NOT NULL | — | UNIQUE, CHECK |
| `expires_at` | `TIMESTAMPTZ(3)` | NOT NULL | — | CHECK |
| `revoked_at` | `TIMESTAMPTZ(3)` | NULL | — | — |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | CHECK |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |

**Chaves estrangeiras**

- `refresh_tokens_user_id_fkey`: `user_id` → `users(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE

**Unicidade**

- `refresh_tokens_token_hash_key`: (token_hash)

**Regras CHECK**

- `ck_refresh_tokens_hash_format` — Hash com 64 hexadecimais.<br>`token_hash ~ '^[0-9a-f]{64}$'`
- `ck_refresh_tokens_expiry` — Expiração posterior à emissão.<br>`expires_at > created_at`

**Índices**

- `refresh_tokens_user_id_idx` (user_id) — Listar/revogar sessões do usuário; apoia a FK.

### Bloco B — Comercial

#### 4.6 `plans`

Catálogo de planos comerciais (Free, Premium, Pro).

**PK:** `plans_pkey` (id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `id` | `SERIAL` | NOT NULL | sequência | PK |
| `code` | `plan_code` | NOT NULL | — | UNIQUE |
| `name` | `VARCHAR(50)` | NOT NULL | — | — |
| `price_cents` | `INTEGER` | NOT NULL | `0` | CHECK |
| `currency` | `CHAR(3)` | NOT NULL | `'BRL'` | CHECK |
| `cycle` | `VARCHAR(10)` | NOT NULL | `'monthly'` | CHECK |
| `flashcard_limit` | `INTEGER` | NULL | — | CHECK |
| `has_full_content` | `BOOLEAN` | NOT NULL | `false` | — |
| `allows_own_api_key` | `BOOLEAN` | NOT NULL | `false` | CHECK |
| `is_active` | `BOOLEAN` | NOT NULL | `true` | — |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |

**Unicidade**

- `plans_code_key`: (code)

**Regras CHECK**

- `ck_plans_price` — Preço não negativo.<br>`price_cents >= 0`
- `ck_plans_currency_format` — Moeda com 3 letras.<br>`currency ~ '^[A-Z]{3}$'`
- `ck_plans_cycle` — Ciclo mensal ou anual.<br>`cycle IN ('monthly', 'yearly')`
- `ck_plans_limit_positive` — Limite positivo quando definido.<br>`flashcard_limit IS NULL OR flashcard_limit > 0`
- `ck_plans_unlimited_requires_own_key` — Só é ilimitado o plano com API key própria (Pro).<br>`flashcard_limit IS NOT NULL OR allows_own_api_key`

#### 4.7 `subscriptions`

Histórico de assinaturas; troca de plano = novo registro + `ended_at` no anterior.

**PK:** `subscriptions_pkey` (id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `id` | `UUID` | NOT NULL | `gen_random_uuid()` | PK |
| `user_id` | `UUID` | NOT NULL | — | FK → `users.id`, UNIQUE parcial |
| `plan_id` | `INTEGER` | NOT NULL | — | FK → `plans.id` |
| `status` | `subscription_status` | NOT NULL | `'active'` | CHECK |
| `started_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | CHECK |
| `ended_at` | `TIMESTAMPTZ(3)` | NULL | — | CHECK |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `deleted_at` | `TIMESTAMPTZ(3)` | NULL | — | — |

**Chaves estrangeiras**

- `subscriptions_user_id_fkey`: `user_id` → `users(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE
- `subscriptions_plan_id_fkey`: `plan_id` → `plans(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE

**Unicidade parcial (somente SQL — ver seção 7)**

- `uq_subscriptions_one_current_per_user`: (user_id) `WHERE ended_at IS NULL AND deleted_at IS NULL` — No máximo uma assinatura vigente por usuário.

**Regras CHECK**

- `ck_subscriptions_period` — Fim não anterior ao início.<br>`ended_at IS NULL OR ended_at >= started_at`
- `ck_subscriptions_status_end` — Vigentes (`active`/`past_due`) não têm fim; encerradas (`canceled`/`expired`) têm.<br>`(status IN ('active', 'past_due')) = (ended_at IS NULL)`

**Índices**

- `subscriptions_user_id_idx` (user_id) — Histórico de assinaturas do usuário (Q1); apoia a FK.
- `subscriptions_plan_id_idx` (plan_id) — Assinantes por plano (Q4); apoia a FK.

#### 4.8 `payment_methods`

Cartões tokenizados pelo gateway (stub). Sem PAN e sem CVV.

**PK:** `payment_methods_pkey` (id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `id` | `UUID` | NOT NULL | `gen_random_uuid()` | PK |
| `user_id` | `UUID` | NOT NULL | — | FK → `users.id`, UNIQUE parcial |
| `gateway` | `VARCHAR(30)` | NOT NULL | `'fakepay'` | — |
| `gateway_customer_id` | `VARCHAR(100)` | NOT NULL | — | — |
| `card_token` | `VARCHAR(100)` | NOT NULL | — | UNIQUE, CHECK |
| `brand` | `VARCHAR(20)` | NOT NULL | — | CHECK |
| `last4` | `CHAR(4)` | NOT NULL | — | CHECK |
| `exp_month` | `SMALLINT` | NOT NULL | — | CHECK |
| `exp_year` | `SMALLINT` | NOT NULL | — | CHECK |
| `is_default` | `BOOLEAN` | NOT NULL | `false` | — |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |

**Chaves estrangeiras**

- `payment_methods_user_id_fkey`: `user_id` → `users(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE

**Unicidade**

- `payment_methods_card_token_key`: (card_token)

**Unicidade parcial (somente SQL — ver seção 7)**

- `uq_payment_methods_one_default_per_user`: (user_id) `WHERE is_default` — No máximo um cartão principal por usuário.

**Regras CHECK**

- `ck_payment_methods_token_not_pan` — Bloqueia gravação acidental de número de cartão (PAN) no lugar do token.<br>`card_token !~ '^[0-9 -]{12,23}$'`
- `ck_payment_methods_brand` — Bandeiras aceitas.<br>`brand IN ('visa', 'mastercard', 'amex', 'elo', 'hipercard', 'diners')`
- `ck_payment_methods_last4` — Últimos 4 dígitos numéricos.<br>`last4 ~ '^[0-9]{4}$'`
- `ck_payment_methods_exp_month` — Mês válido.<br>`exp_month BETWEEN 1 AND 12`
- `ck_payment_methods_exp_year` — Ano com 4 dígitos.<br>`exp_year BETWEEN 2000 AND 2100`

**Índices**

- `payment_methods_user_id_idx` (user_id) — Listar cartões do usuário; apoia a FK.

#### 4.9 `payments`

Cobranças de uma assinatura paga.

**PK:** `payments_pkey` (id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `id` | `UUID` | NOT NULL | `gen_random_uuid()` | PK |
| `subscription_id` | `UUID` | NOT NULL | — | FK → `subscriptions.id` |
| `amount_cents` | `INTEGER` | NOT NULL | — | CHECK |
| `status` | `payment_status` | NOT NULL | `'pending'` | CHECK |
| `paid_at` | `TIMESTAMPTZ(3)` | NULL | — | CHECK |
| `gateway_payment_id` | `VARCHAR(100)` | NOT NULL | — | UNIQUE |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |

**Chaves estrangeiras**

- `payments_subscription_id_fkey`: `subscription_id` → `subscriptions(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE

**Unicidade**

- `payments_gateway_payment_id_key`: (gateway_payment_id)

**Regras CHECK**

- `ck_payments_amount` — Valor positivo.<br>`amount_cents > 0`
- `ck_payments_paid_at` — Pago/estornado tem data de pagamento; pendente/falho não tem.<br>`(status IN ('paid', 'refunded')) = (paid_at IS NOT NULL)`

**Índices**

- `payments_subscription_id_idx` (subscription_id) — Pagamentos da assinatura; apoia a FK.
- `payments_paid_at_idx` (paid_at) — Faturamento mensal por `DATE_TRUNC('month', paid_at)` (Q4).

### Bloco C — Catálogo de conteúdo

#### 4.10 `categories`

As 9 trilhas de estudo do catálogo.

**PK:** `categories_pkey` (id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `id` | `SERIAL` | NOT NULL | sequência | PK |
| `name` | `VARCHAR(100)` | NOT NULL | — | UNIQUE |
| `slug` | `VARCHAR(100)` | NOT NULL | — | UNIQUE, CHECK |
| `description` | `TEXT` | NULL | — | — |
| `is_free` | `BOOLEAN` | NOT NULL | `false` | — |
| `order_index` | `INTEGER` | NOT NULL | — | UNIQUE, CHECK |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |

**Unicidade**

- `categories_name_key`: (name)
- `categories_slug_key`: (slug)
- `categories_order_index_key`: (order_index)

**Regras CHECK**

- `ck_categories_slug_format` — Slug só com minúsculas, dígitos e hífens.<br>`slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$'`
- `ck_categories_order_index` — Ordem começa em 1.<br>`order_index >= 1`

#### 4.11 `sections`

Módulos dentro de uma categoria.

**PK:** `sections_pkey` (id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `id` | `SERIAL` | NOT NULL | sequência | PK |
| `category_id` | `INTEGER` | NOT NULL | — | FK → `categories.id`, UNIQUE composto (category_id, order_index) |
| `name` | `VARCHAR(150)` | NOT NULL | — | — |
| `description` | `TEXT` | NULL | — | — |
| `order_index` | `INTEGER` | NOT NULL | — | UNIQUE composto (category_id, order_index), CHECK |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |

**Chaves estrangeiras**

- `sections_category_id_fkey`: `category_id` → `categories(id)` · ON DELETE **CASCADE** · ON UPDATE CASCADE

**Unicidade**

- `sections_category_id_order_index_key`: (category_id, order_index)

**Regras CHECK**

- `ck_sections_order_index` — Ordem começa em 1.<br>`order_index >= 1`

#### 4.12 `audio_contents`

Episódios de áudio; unidade de progresso do aluno.

**PK:** `audio_contents_pkey` (id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `id` | `SERIAL` | NOT NULL | sequência | PK |
| `section_id` | `INTEGER` | NOT NULL | — | FK → `sections.id`, UNIQUE composto (section_id, order_index) |
| `title` | `VARCHAR(200)` | NOT NULL | — | — |
| `description` | `TEXT` | NULL | — | — |
| `audio_url` | `VARCHAR(500)` | NOT NULL | — | UNIQUE, CHECK |
| `transcript_text` | `TEXT` | NULL | — | — |
| `duration_seconds` | `INTEGER` | NOT NULL | — | CHECK |
| `order_index` | `INTEGER` | NOT NULL | — | UNIQUE composto (section_id, order_index), CHECK |
| `source_doc_url` | `VARCHAR(500)` | NULL | — | CHECK |
| `source_version` | `VARCHAR(50)` | NULL | — | — |
| `is_free` | `BOOLEAN` | NOT NULL | `false` | — |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |

**Chaves estrangeiras**

- `audio_contents_section_id_fkey`: `section_id` → `sections(id)` · ON DELETE **CASCADE** · ON UPDATE CASCADE

**Unicidade**

- `audio_contents_audio_url_key`: (audio_url)
- `audio_contents_section_id_order_index_key`: (section_id, order_index)

**Regras CHECK**

- `ck_audio_contents_url` — URL do áudio com HTTPS.<br>`audio_url ~ '^https://'`
- `ck_audio_contents_source_url` — URL da fonte com HTTPS.<br>`source_doc_url IS NULL OR source_doc_url ~ '^https://'`
- `ck_audio_contents_duration` — Duração positiva.<br>`duration_seconds > 0`
- `ck_audio_contents_order_index` — Ordem começa em 1.<br>`order_index >= 1`

#### 4.13 `flashcards`

Perguntas geradas a partir de um áudio.

**PK:** `flashcards_pkey` (id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `id` | `SERIAL` | NOT NULL | sequência | PK |
| `audio_content_id` | `INTEGER` | NOT NULL | — | FK → `audio_contents.id`, UNIQUE composto (audio_content_id, order_index) |
| `question` | `TEXT` | NOT NULL | — | CHECK |
| `expected_answer` | `TEXT` | NOT NULL | — | CHECK |
| `alternative_answers` | `TEXT[]` | NOT NULL | `'{}'` | — |
| `difficulty` | `SMALLINT` | NOT NULL | `2` | CHECK |
| `order_index` | `INTEGER` | NOT NULL | — | UNIQUE composto (audio_content_id, order_index), CHECK |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |

**Chaves estrangeiras**

- `flashcards_audio_content_id_fkey`: `audio_content_id` → `audio_contents(id)` · ON DELETE **CASCADE** · ON UPDATE CASCADE

**Unicidade**

- `flashcards_audio_content_id_order_index_key`: (audio_content_id, order_index)

**Regras CHECK**

- `ck_flashcards_question` — Pergunta não vazia.<br>`char_length(btrim(question)) > 0`
- `ck_flashcards_expected_answer` — Resposta de referência não vazia.<br>`char_length(btrim(expected_answer)) > 0`
- `ck_flashcards_difficulty` — Dificuldade de 1 a 3.<br>`difficulty BETWEEN 1 AND 3`
- `ck_flashcards_order_index` — Ordem começa em 1.<br>`order_index >= 1`

### Bloco D — Progresso de escuta

#### 4.14 `user_progress`

Situação de cada áudio para cada usuário (desbloqueio sequencial e conclusão).

**PK:** `user_progress_pkey` (id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `id` | `UUID` | NOT NULL | `gen_random_uuid()` | PK |
| `user_id` | `UUID` | NOT NULL | — | FK → `users.id`, UNIQUE composto (user_id, audio_content_id) |
| `audio_content_id` | `INTEGER` | NOT NULL | — | FK → `audio_contents.id`, UNIQUE composto (user_id, audio_content_id) |
| `status` | `progress_status` | NOT NULL | `'locked'` | CHECK |
| `completed_at` | `TIMESTAMPTZ(3)` | NULL | — | CHECK |
| `listened_seconds` | `INTEGER` | NOT NULL | `0` | CHECK |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |

**Chaves estrangeiras**

- `user_progress_user_id_fkey`: `user_id` → `users(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE
- `user_progress_audio_content_id_fkey`: `audio_content_id` → `audio_contents(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE

**Unicidade**

- `user_progress_user_id_audio_content_id_key`: (user_id, audio_content_id)

**Regras CHECK**

- `ck_user_progress_listened` — Segundos não negativos.<br>`listened_seconds >= 0`
- `ck_user_progress_completed` — Concluído tem data de conclusão; demais status não têm.<br>`(status = 'completed') = (completed_at IS NOT NULL)`

**Índices**

- `user_progress_audio_content_id_idx` (audio_content_id) — Ranking de áudios mais concluídos (Q10); apoia a FK.

#### 4.15 `listening_sessions`

Cada reprodução de um áudio (inclusive reouvidas).

**PK:** `listening_sessions_pkey` (id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `id` | `UUID` | NOT NULL | `gen_random_uuid()` | PK |
| `user_id` | `UUID` | NOT NULL | — | FK → `users.id` |
| `audio_content_id` | `INTEGER` | NOT NULL | — | FK → `audio_contents.id` |
| `started_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | CHECK |
| `ended_at` | `TIMESTAMPTZ(3)` | NULL | — | CHECK |
| `seconds_played` | `INTEGER` | NOT NULL | `0` | CHECK |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |

**Chaves estrangeiras**

- `listening_sessions_user_id_fkey`: `user_id` → `users(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE
- `listening_sessions_audio_content_id_fkey`: `audio_content_id` → `audio_contents(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE

**Regras CHECK**

- `ck_listening_sessions_period` — Fim não anterior ao início.<br>`ended_at IS NULL OR ended_at >= started_at`
- `ck_listening_sessions_seconds` — Segundos não negativos.<br>`seconds_played >= 0`

**Índices**

- `listening_sessions_user_id_started_at_idx` (user_id, started_at) — Minutos ouvidos por dia no calendário (view / Q8); apoia a FK.
- `listening_sessions_audio_content_id_idx` (audio_content_id) — Apoia a FK.

### Bloco E — Flashcards (correção em lote)

#### 4.16 `flashcard_sessions`

Rodada de respostas a todos os flashcards de um áudio, corrigida em lote pela IA.

**PK:** `flashcard_sessions_pkey` (id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `id` | `UUID` | NOT NULL | `gen_random_uuid()` | PK |
| `user_id` | `UUID` | NOT NULL | — | FK → `users.id` |
| `audio_content_id` | `INTEGER` | NOT NULL | — | FK → `audio_contents.id` |
| `status` | `session_status` | NOT NULL | `'in_progress'` | CHECK |
| `started_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | CHECK |
| `completed_at` | `TIMESTAMPTZ(3)` | NULL | — | CHECK |
| `reviewed_at` | `TIMESTAMPTZ(3)` | NULL | — | CHECK |
| `ai_model` | `VARCHAR(100)` | NULL | — | CHECK |
| `ai_feedback_batch` | `JSONB` | NULL | — | — |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |

**Chaves estrangeiras**

- `flashcard_sessions_user_id_fkey`: `user_id` → `users(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE
- `flashcard_sessions_audio_content_id_fkey`: `audio_content_id` → `audio_contents(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE

**Regras CHECK**

- `ck_flashcard_sessions_lifecycle` — Datas coerentes com a etapa: respondendo → aguardando IA → corrigido (com modelo informado).<br>`(status = 'in_progress' AND completed_at IS NULL AND reviewed_at IS NULL) OR (status = 'pending_review' AND completed_at IS NOT NULL AND reviewed_at IS NULL) OR (status = 'reviewed' AND completed_at IS NOT NULL AND reviewed_at IS NOT NULL AND ai_model IS NOT NULL)`
- `ck_flashcard_sessions_completed_order` — Conclusão não anterior ao início.<br>`completed_at IS NULL OR completed_at >= started_at`
- `ck_flashcard_sessions_reviewed_order` — Correção não anterior à conclusão.<br>`reviewed_at IS NULL OR reviewed_at >= completed_at`

**Índices**

- `flashcard_sessions_user_id_audio_content_id_idx` (user_id, audio_content_id) — Sessões do usuário por áudio; apoia a FK.
- `flashcard_sessions_audio_content_id_idx` (audio_content_id) — Apoia a FK.

#### 4.17 `flashcard_attempts`

Resposta de texto a um flashcard dentro de uma sessão; cada registro consome 1 crédito.

**PK:** `flashcard_attempts_pkey` (id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `id` | `UUID` | NOT NULL | `gen_random_uuid()` | PK |
| `user_id` | `UUID` | NOT NULL | — | FK → `users.id` |
| `session_id` | `UUID` | NOT NULL | — | FK → `flashcard_sessions.id`, UNIQUE composto (session_id, flashcard_id) |
| `flashcard_id` | `INTEGER` | NOT NULL | — | FK → `flashcards.id`, UNIQUE composto (session_id, flashcard_id) |
| `api_key_id` | `UUID` | NULL | — | FK → `user_api_keys.id` |
| `response_text` | `TEXT` | NOT NULL | — | CHECK |
| `ai_feedback` | `JSONB` | NULL | — | — |
| `ai_score` | `NUMERIC(5,2)` | NULL | — | CHECK |
| `ai_model` | `VARCHAR(100)` | NULL | — | — |
| `is_correct` | `BOOLEAN` | NULL | — | CHECK |
| `attempted_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |

**Chaves estrangeiras**

- `flashcard_attempts_user_id_fkey`: `user_id` → `users(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE
- `flashcard_attempts_session_id_fkey`: `session_id` → `flashcard_sessions(id)` · ON DELETE **CASCADE** · ON UPDATE CASCADE
- `flashcard_attempts_flashcard_id_fkey`: `flashcard_id` → `flashcards(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE
- `flashcard_attempts_api_key_id_fkey`: `api_key_id` → `user_api_keys(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE

**Unicidade**

- `flashcard_attempts_session_id_flashcard_id_key`: (session_id, flashcard_id)

**Regras CHECK**

- `ck_flashcard_attempts_response` — Resposta não vazia, até 2000 caracteres.<br>`char_length(btrim(response_text)) BETWEEN 1 AND 2000`
- `ck_flashcard_attempts_score` — Nota de 0 a 100.<br>`ai_score IS NULL OR ai_score BETWEEN 0 AND 100`
- `ck_flashcard_attempts_review_pair` — Nota e resultado são preenchidos juntos na correção.<br>`(ai_score IS NULL) = (is_correct IS NULL)`

**Índices**

- `flashcard_attempts_user_id_attempted_at_idx` (user_id, attempted_at) — Créditos do mês e taxa de acerto (Q5, Q7) e calendário (Q8); apoia a FK.
- `flashcard_attempts_flashcard_id_idx` (flashcard_id) — Taxa de erro por flashcard (Q2); apoia a FK.
- `flashcard_attempts_api_key_id_idx` (api_key_id) — Apoia a FK.

### Bloco F — Repetição espaçada

#### 4.18 `review_schedules`

Próxima revisão espaçada de cada flashcard para cada usuário.

**PK:** `review_schedules_pkey` (id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `id` | `UUID` | NOT NULL | `gen_random_uuid()` | PK |
| `user_id` | `UUID` | NOT NULL | — | FK → `users.id`, UNIQUE composto (user_id, flashcard_id) |
| `flashcard_id` | `INTEGER` | NOT NULL | — | FK → `flashcards.id`, UNIQUE composto (user_id, flashcard_id) |
| `interval_days` | `SMALLINT` | NOT NULL | `1` | CHECK |
| `ease_factor` | `NUMERIC(4,2)` | NOT NULL | `2.50` | CHECK |
| `repetitions` | `INTEGER` | NOT NULL | `0` | CHECK |
| `next_review_at` | `TIMESTAMPTZ(3)` | NOT NULL | — | — |
| `last_reviewed_at` | `TIMESTAMPTZ(3)` | NULL | — | — |
| `status` | `review_status` | NOT NULL | `'active'` | CHECK |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |

**Chaves estrangeiras**

- `review_schedules_user_id_fkey`: `user_id` → `users(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE
- `review_schedules_flashcard_id_fkey`: `flashcard_id` → `flashcards(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE

**Unicidade**

- `review_schedules_user_id_flashcard_id_key`: (user_id, flashcard_id)

**Regras CHECK**

- `ck_review_schedules_interval` — Intervalo dentro do conjunto fixo.<br>`interval_days IN (1, 3, 7, 14, 21, 30)`
- `ck_review_schedules_ease` — Fator positivo.<br>`ease_factor > 0`
- `ck_review_schedules_repetitions` — Repetições não negativas.<br>`repetitions >= 0`
- `ck_review_schedules_graduated` — Só gradua quem chegou ao intervalo de 30 dias.<br>`status <> 'graduated' OR interval_days = 30`

**Índices**

- `review_schedules_user_id_status_next_review_at_idx` (user_id, status, next_review_at) — Flashcards pendentes hoje (Q6).
- `review_schedules_flashcard_id_idx` (flashcard_id) — Apoia a FK.

#### 4.19 `review_logs`

Histórico imutável de cada revisão espaçada realizada.

**PK:** `review_logs_pkey` (id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `id` | `UUID` | NOT NULL | `gen_random_uuid()` | PK |
| `user_id` | `UUID` | NOT NULL | — | FK → `users.id` |
| `flashcard_id` | `INTEGER` | NOT NULL | — | FK → `flashcards.id` |
| `reviewed_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `was_correct` | `BOOLEAN` | NOT NULL | — | CHECK |
| `interval_before` | `SMALLINT` | NOT NULL | — | CHECK |
| `interval_after` | `SMALLINT` | NOT NULL | — | CHECK |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |

**Chaves estrangeiras**

- `review_logs_user_id_fkey`: `user_id` → `users(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE
- `review_logs_flashcard_id_fkey`: `flashcard_id` → `flashcards(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE

**Regras CHECK**

- `ck_review_logs_interval_before` — Intervalo anterior dentro do conjunto fixo.<br>`interval_before IN (1, 3, 7, 14, 21, 30)`
- `ck_review_logs_interval_after` — Intervalo posterior dentro do conjunto fixo.<br>`interval_after IN (1, 3, 7, 14, 21, 30)`
- `ck_review_logs_wrong_resets` — Errou → volta para 1 dia.<br>`was_correct OR interval_after = 1`

**Índices**

- `review_logs_user_id_flashcard_id_idx` (user_id, flashcard_id) — Taxa de erro por usuário e card (priorização); apoia a FK.
- `review_logs_flashcard_id_idx` (flashcard_id) — Apoia a FK.

### Bloco G — Chaves de API (plano Pro)

#### 4.20 `user_api_keys`

API keys de IA de usuários Pro, cifradas; revogadas, nunca apagadas.

**PK:** `user_api_keys_pkey` (id)

| Coluna | Tipo | Nulo | Default | Chaves / restrições |
|---|---|---|---|---|
| `id` | `UUID` | NOT NULL | `gen_random_uuid()` | PK |
| `user_id` | `UUID` | NOT NULL | — | FK → `users.id`, UNIQUE composto (user_id, key_fingerprint), UNIQUE parcial |
| `provider` | `VARCHAR(30)` | NOT NULL | — | UNIQUE parcial, CHECK |
| `encrypted_key` | `BYTEA` | NOT NULL | — | CHECK |
| `key_fingerprint` | `VARCHAR(64)` | NOT NULL | — | UNIQUE composto (user_id, key_fingerprint), CHECK |
| `created_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `updated_at` | `TIMESTAMPTZ(3)` | NOT NULL | `now()` | — |
| `revoked_at` | `TIMESTAMPTZ(3)` | NULL | — | — |

**Chaves estrangeiras**

- `user_api_keys_user_id_fkey`: `user_id` → `users(id)` · ON DELETE **RESTRICT** · ON UPDATE CASCADE

**Unicidade**

- `user_api_keys_user_id_key_fingerprint_key`: (user_id, key_fingerprint)

**Unicidade parcial (somente SQL — ver seção 7)**

- `uq_user_api_keys_one_active_per_provider`: (user_id, provider) `WHERE revoked_at IS NULL` — No máximo uma chave ativa por provedor para cada usuário.

**Regras CHECK**

- `ck_user_api_keys_provider` — Nome do provedor normalizado.<br>`provider ~ '^[a-z0-9_-]+$'`
- `ck_user_api_keys_encrypted_len` — Tamanho mínimo de nonce (12) + tag (16) do AES-GCM.<br>`octet_length(encrypted_key) >= 28`
- `ck_user_api_keys_fingerprint` — Fingerprint em hexadecimal.<br>`key_fingerprint ~ '^[0-9a-f]{16,64}$'`

---

## 5. Mapa completo de chaves estrangeiras

Todas as FKs do modelo, com a política de exclusão. Cada linha corresponde a uma linha de relacionamento do diagrama ER.

| # | Tabela.coluna | Referencia | Nulo | ON DELETE | Relacionamento no ER |
|---|---|---|---|---|---|
| 1 | `addresses.user_id` | `users.id` | não | RESTRICT | `users` → `addresses` (1:N) |
| 2 | `user_roles.user_id` | `users.id` | não | RESTRICT | `users` → `user_roles` (1:N) |
| 3 | `user_roles.role_id` | `roles.id` | não | RESTRICT | `roles` → `user_roles` (1:N) |
| 4 | `refresh_tokens.user_id` | `users.id` | não | RESTRICT | `users` → `refresh_tokens` (1:N) |
| 5 | `subscriptions.user_id` | `users.id` | não | RESTRICT | `users` → `subscriptions` (1:N) |
| 6 | `subscriptions.plan_id` | `plans.id` | não | RESTRICT | `plans` → `subscriptions` (1:N) |
| 7 | `payment_methods.user_id` | `users.id` | não | RESTRICT | `users` → `payment_methods` (1:N) |
| 8 | `payments.subscription_id` | `subscriptions.id` | não | RESTRICT | `subscriptions` → `payments` (1:N) |
| 9 | `sections.category_id` | `categories.id` | não | CASCADE | `categories` → `sections` (1:N) |
| 10 | `audio_contents.section_id` | `sections.id` | não | CASCADE | `sections` → `audio_contents` (1:N) |
| 11 | `flashcards.audio_content_id` | `audio_contents.id` | não | CASCADE | `audio_contents` → `flashcards` (1:N) |
| 12 | `user_progress.user_id` | `users.id` | não | RESTRICT | `users` → `user_progress` (1:N) |
| 13 | `user_progress.audio_content_id` | `audio_contents.id` | não | RESTRICT | `audio_contents` → `user_progress` (1:N) |
| 14 | `listening_sessions.user_id` | `users.id` | não | RESTRICT | `users` → `listening_sessions` (1:N) |
| 15 | `listening_sessions.audio_content_id` | `audio_contents.id` | não | RESTRICT | `audio_contents` → `listening_sessions` (1:N) |
| 16 | `flashcard_sessions.user_id` | `users.id` | não | RESTRICT | `users` → `flashcard_sessions` (1:N) |
| 17 | `flashcard_sessions.audio_content_id` | `audio_contents.id` | não | RESTRICT | `audio_contents` → `flashcard_sessions` (1:N) |
| 18 | `flashcard_attempts.user_id` | `users.id` | não | RESTRICT | `users` → `flashcard_attempts` (1:N) |
| 19 | `flashcard_attempts.session_id` | `flashcard_sessions.id` | não | CASCADE | `flashcard_sessions` → `flashcard_attempts` (1:N) |
| 20 | `flashcard_attempts.flashcard_id` | `flashcards.id` | não | RESTRICT | `flashcards` → `flashcard_attempts` (1:N) |
| 21 | `flashcard_attempts.api_key_id` | `user_api_keys.id` | sim | RESTRICT | `user_api_keys` → `flashcard_attempts` (1:N opcional (0..1)) |
| 22 | `review_schedules.user_id` | `users.id` | não | RESTRICT | `users` → `review_schedules` (1:N) |
| 23 | `review_schedules.flashcard_id` | `flashcards.id` | não | RESTRICT | `flashcards` → `review_schedules` (1:N) |
| 24 | `review_logs.user_id` | `users.id` | não | RESTRICT | `users` → `review_logs` (1:N) |
| 25 | `review_logs.flashcard_id` | `flashcards.id` | não | RESTRICT | `flashcards` → `review_logs` (1:N) |
| 26 | `user_api_keys.user_id` | `users.id` | não | RESTRICT | `users` → `user_api_keys` (1:N) |

**Total: 26 chaves estrangeiras** — 100% dos relacionamentos do ER mapeados (25 relacionamentos; o N:N `users`↔`roles` gera 2 FKs em `user_roles`).

---

## 6. Índices planejados

Além dos índices criados automaticamente pelas PKs e UNIQUEs, estes índices aceleram as FKs (o PostgreSQL **não** indexa FKs sozinho) e as 10 queries da Etapa 6.

| Índice | Tabela | Colunas | Finalidade |
|---|---|---|---|
| `addresses_user_id_idx` | `addresses` | (user_id) | Listar endereços do usuário; apoia a FK. |
| `user_roles_role_id_idx` | `user_roles` | (role_id) | Listar usuários de um papel; apoia a FK (a PK já cobre `user_id`). |
| `refresh_tokens_user_id_idx` | `refresh_tokens` | (user_id) | Listar/revogar sessões do usuário; apoia a FK. |
| `subscriptions_user_id_idx` | `subscriptions` | (user_id) | Histórico de assinaturas do usuário (Q1); apoia a FK. |
| `subscriptions_plan_id_idx` | `subscriptions` | (plan_id) | Assinantes por plano (Q4); apoia a FK. |
| `payment_methods_user_id_idx` | `payment_methods` | (user_id) | Listar cartões do usuário; apoia a FK. |
| `payments_subscription_id_idx` | `payments` | (subscription_id) | Pagamentos da assinatura; apoia a FK. |
| `payments_paid_at_idx` | `payments` | (paid_at) | Faturamento mensal por `DATE_TRUNC('month', paid_at)` (Q4). |
| `user_progress_audio_content_id_idx` | `user_progress` | (audio_content_id) | Ranking de áudios mais concluídos (Q10); apoia a FK. |
| `listening_sessions_user_id_started_at_idx` | `listening_sessions` | (user_id, started_at) | Minutos ouvidos por dia no calendário (view / Q8); apoia a FK. |
| `listening_sessions_audio_content_id_idx` | `listening_sessions` | (audio_content_id) | Apoia a FK. |
| `flashcard_sessions_user_id_audio_content_id_idx` | `flashcard_sessions` | (user_id, audio_content_id) | Sessões do usuário por áudio; apoia a FK. |
| `flashcard_sessions_audio_content_id_idx` | `flashcard_sessions` | (audio_content_id) | Apoia a FK. |
| `flashcard_attempts_user_id_attempted_at_idx` | `flashcard_attempts` | (user_id, attempted_at) | Créditos do mês e taxa de acerto (Q5, Q7) e calendário (Q8); apoia a FK. |
| `flashcard_attempts_flashcard_id_idx` | `flashcard_attempts` | (flashcard_id) | Taxa de erro por flashcard (Q2); apoia a FK. |
| `flashcard_attempts_api_key_id_idx` | `flashcard_attempts` | (api_key_id) | Apoia a FK. |
| `review_schedules_user_id_status_next_review_at_idx` | `review_schedules` | (user_id, status, next_review_at) | Flashcards pendentes hoje (Q6). |
| `review_schedules_flashcard_id_idx` | `review_schedules` | (flashcard_id) | Apoia a FK. |
| `review_logs_user_id_flashcard_id_idx` | `review_logs` | (user_id, flashcard_id) | Taxa de erro por usuário e card (priorização); apoia a FK. |
| `review_logs_flashcard_id_idx` | `review_logs` | (flashcard_id) | Apoia a FK. |
| `uq_addresses_one_default_per_user` (único parcial) | `addresses` | (user_id) `WHERE is_default` | No máximo um endereço principal por usuário. |
| `uq_subscriptions_one_current_per_user` (único parcial) | `subscriptions` | (user_id) `WHERE ended_at IS NULL AND deleted_at IS NULL` | No máximo uma assinatura vigente por usuário. |
| `uq_payment_methods_one_default_per_user` (único parcial) | `payment_methods` | (user_id) `WHERE is_default` | No máximo um cartão principal por usuário. |
| `uq_user_api_keys_one_active_per_provider` (único parcial) | `user_api_keys` | (user_id, provider) `WHERE revoked_at IS NULL` | No máximo uma chave ativa por provedor para cada usuário. |

FKs já cobertas por índice existente (sem índice extra): `user_roles.user_id` (1ª coluna da PK), `sections.category_id`, `audio_contents.section_id`, `flashcards.audio_content_id`, `user_progress.user_id`, `review_schedules.user_id` (1ª coluna de UNIQUE composto), `flashcard_attempts.session_id` (1ª coluna do UNIQUE `session_id, flashcard_id`), `user_api_keys.user_id` (1ª coluna do UNIQUE `user_id, key_fingerprint`).

---

## 7. Objetos que o Prisma não expressa (adicionados à mão na migration — Etapa 4)

O `schema.prisma` (Etapa 3) gera tabelas, tipos, PKs, FKs, UNIQUEs e índices. Os itens abaixo são escritos em SQL e acrescentados ao `migration.sql` depois do `prisma migrate dev --create-only`, e espelhados no `sql/01_ddl.sql`:

| Objeto | Quantidade | Exemplo |
|---|---|---|
| Restrições `CHECK` | 57 | `ck_review_logs_wrong_resets` |
| Índices `UNIQUE` parciais | 4 | `uq_subscriptions_one_current_per_user` |
| Função de trigger `fn_set_updated_at()` | 1 | atualiza `updated_at` em qualquer `UPDATE`, inclusive via SQL puro |
| Triggers `trg_<tabela>_updated_at` | 20 | um por tabela |
| View `v_user_daily_activity` | 1 | calendário (arquivo `sql/04_views.sql`) |

---

## 8. Consistência com o modelo ER

| Verificação | ER (Etapa 1) | Relacional (Etapa 2) | OK |
|---|---|---|---|
| Entidades → tabelas | 20 | 20 | ✅ |
| Relacionamentos → FKs | 26 linhas (25 relacionamentos) | 26 FKs | ✅ |
| Enums | 7 | 7 | ✅ |
| Atributos | todos os do ER | mesmos nomes, com tipo físico | ✅ |
| N:N `users`↔`roles` | entidade associativa | `user_roles` com PK composta | ✅ |

---

## 9. Critério de aceite desta etapa

- [x] 20 tabelas com colunas, tipos, NULL/NOT NULL e defaults
- [x] PK em todas as tabelas; 26 FKs (100% dos relacionamentos do ER)
- [x] 57 regras CHECK, 18 UNIQUEs e 4 UNIQUEs parciais
- [x] 20 índices planejados com finalidade
- [x] Consistente com o ER (seção 8)
