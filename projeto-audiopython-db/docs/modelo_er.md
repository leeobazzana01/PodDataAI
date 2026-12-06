# 01 — Modelo Entidade-Relacionamento (ER)

> **Requisito do edital:** R1 — Modelo ER
> **Projeto:** AudioPython — banco de dados do app *audio-first* de aprendizado ativo
> **Notação:** pé de galinha (*crow's foot*) em Mermaid `erDiagram` — cole os blocos em https://mermaid.live para visualizar

---

## 1. Visão geral

O modelo tem **20 entidades**, organizadas em 7 blocos funcionais:

| Bloco | Entidades | Qtde |
|---|---|---|
| A. Identidade e acesso | `users`, `addresses`, `roles`, `user_roles`, `refresh_tokens` | 5 |
| B. Comercial | `plans`, `subscriptions`, `payment_methods`, `payments` | 4 |
| C. Catálogo de conteúdo | `categories`, `sections`, `audio_contents`, `flashcards` | 4 |
| D. Progresso de escuta | `user_progress`, `listening_sessions` | 2 |
| E. Flashcards (correção em lote) | `flashcard_sessions`, `flashcard_attempts` | 2 |
| F. Repetição espaçada | `review_schedules`, `review_logs` | 2 |
| G. Chaves de API (plano Pro) | `user_api_keys` | 1 |
| **Total** | | **20** |

### Convenções usadas no modelo

- **Nomes** de entidades e atributos em inglês, `snake_case`; descrições em PT-BR.
- **Chaves primárias:**
  - `UUID` nas entidades **transacionais** (geradas pelo uso do app): blocos A (exceto `roles`), B (exceto `plans`), D, E, F e G.
  - `SERIAL` (inteiro autoincremento) nas entidades de **catálogo** (cadastradas pela equipe): `roles`, `plans`, `categories`, `sections`, `audio_contents`, `flashcards`.
- **Auditoria:** todas as entidades têm `created_at` e `updated_at`.
- **Soft delete** (`deleted_at`): **apenas** em `users` e `subscriptions`.
- **Valores monetários:** inteiro em **centavos** (`price_cents`, `amount_cents`).
- **Datas/horas:** `timestamptz` (armazenado em UTC, exibido no fuso `America/Sao_Paulo`).
- **Marcadores no diagrama:** `PK` = chave primária, `FK` = chave estrangeira, `UK` = valor único.

---

## 2. Diagrama ER completo

```mermaid
erDiagram
    %% ============ BLOCO A — IDENTIDADE E ACESSO ============
    users {
        uuid id PK "identificador do usuário"
        varchar full_name "nome completo"
        citext email UK "e-mail de login, sem distinção de maiúsculas"
        varchar password_hash "hash da senha, nunca em claro"
        varchar phone "telefone, opcional"
        date birth_date "data de nascimento, opcional"
        varchar cpf_hash UK "HMAC-SHA256 do CPF, opcional"
        char cpf_last3 "3 últimos dígitos do CPF, opcional"
        bool is_active "conta ativa ou desativada"
        timestamptz email_verified_at "quando o e-mail foi verificado"
        timestamptz last_login_at "último login"
        timestamptz created_at "criação do registro"
        timestamptz updated_at "última alteração"
        timestamptz deleted_at "soft delete, NULL se ativo"
    }

    addresses {
        uuid id PK "identificador do endereço"
        uuid user_id FK "dono do endereço"
        varchar cep "CEP ou código postal"
        varchar street "logradouro"
        varchar number "número"
        varchar complement "complemento, opcional"
        varchar neighborhood "bairro"
        varchar city "cidade"
        varchar state "UF ou província"
        char country "país ISO-3166 alfa-2, padrão BR"
        bool is_default "endereço principal do usuário"
        timestamptz created_at "criação do registro"
        timestamptz updated_at "última alteração"
    }

    roles {
        serial id PK "identificador do papel"
        user_role code UK "admin, student ou support"
        varchar name "nome de exibição"
        text description "descrição das permissões"
        timestamptz created_at "criação do registro"
        timestamptz updated_at "última alteração"
    }

    user_roles {
        uuid user_id PK, FK "usuário"
        int role_id PK, FK "papel atribuído"
        timestamptz created_at "quando o papel foi atribuído"
        timestamptz updated_at "última alteração"
    }

    refresh_tokens {
        uuid id PK "identificador do token"
        uuid user_id FK "dono da sessão"
        varchar token_hash UK "SHA-256 do token, nunca em claro"
        timestamptz expires_at "expiração"
        timestamptz revoked_at "revogação, NULL se válido"
        timestamptz created_at "emissão"
        timestamptz updated_at "última alteração"
    }

    %% ============ BLOCO B — COMERCIAL ============
    plans {
        serial id PK "identificador do plano"
        plan_code code UK "free, premium ou pro"
        varchar name "nome comercial"
        int price_cents "preço em centavos"
        char currency "moeda ISO-4217, padrão BRL"
        varchar cycle "ciclo de cobrança, monthly ou yearly"
        int flashcard_limit "tentativas por mês, NULL = ilimitado"
        bool has_full_content "acesso a todas as categorias"
        bool allows_own_api_key "permite API key própria"
        bool is_active "plano à venda"
        timestamptz created_at "criação do registro"
        timestamptz updated_at "última alteração"
    }

    subscriptions {
        uuid id PK "identificador da assinatura"
        uuid user_id FK "assinante"
        int plan_id FK "plano contratado"
        subscription_status status "situação da assinatura"
        timestamptz started_at "início da vigência"
        timestamptz ended_at "fim da vigência, NULL se vigente"
        timestamptz created_at "criação do registro"
        timestamptz updated_at "última alteração"
        timestamptz deleted_at "soft delete"
    }

    payment_methods {
        uuid id PK "identificador do meio de pagamento"
        uuid user_id FK "titular"
        varchar gateway "gateway de pagamento, stub no projeto"
        varchar gateway_customer_id "id do cliente no gateway"
        varchar card_token UK "token do cartão, sem PAN"
        varchar brand "bandeira, ex visa"
        char last4 "4 últimos dígitos"
        smallint exp_month "mês de validade, 1 a 12"
        smallint exp_year "ano de validade"
        bool is_default "meio de pagamento principal"
        timestamptz created_at "criação do registro"
        timestamptz updated_at "última alteração"
    }

    payments {
        uuid id PK "identificador do pagamento"
        uuid subscription_id FK "assinatura cobrada"
        int amount_cents "valor em centavos"
        payment_status status "situação do pagamento"
        timestamptz paid_at "confirmação, NULL se não pago"
        varchar gateway_payment_id UK "id da transação no gateway"
        timestamptz created_at "criação do registro"
        timestamptz updated_at "última alteração"
    }

    %% ============ BLOCO C — CATÁLOGO ============
    categories {
        serial id PK "identificador da categoria"
        varchar name "nome exibido"
        varchar slug UK "identificador para URLs"
        text description "descrição da trilha"
        bool is_free "liberada no plano Free"
        int order_index UK "ordem de exibição"
        timestamptz created_at "criação do registro"
        timestamptz updated_at "última alteração"
    }

    sections {
        serial id PK "identificador da seção"
        int category_id FK "categoria a que pertence"
        varchar name "nome exibido"
        text description "descrição da seção"
        int order_index "ordem dentro da categoria"
        timestamptz created_at "criação do registro"
        timestamptz updated_at "última alteração"
    }

    audio_contents {
        serial id PK "identificador do áudio"
        int section_id FK "seção a que pertence"
        varchar title "título do episódio"
        text description "resumo do conteúdo"
        varchar audio_url "URL do arquivo de áudio na CDN"
        text transcript_text "transcrição do áudio"
        int duration_seconds "duração em segundos"
        int order_index "ordem dentro da seção"
        varchar source_doc_url "documentação oficial de origem"
        varchar source_version "versão da documentação"
        bool is_free "áudio de amostra liberado no Free"
        timestamptz created_at "criação do registro"
        timestamptz updated_at "última alteração"
    }

    flashcards {
        serial id PK "identificador do flashcard"
        int audio_content_id FK "áudio que gerou o card"
        text question "pergunta"
        text expected_answer "resposta de referência"
        text[] alternative_answers "outras respostas aceitas"
        smallint difficulty "1 fácil, 2 médio, 3 difícil"
        int order_index "ordem dentro do áudio"
        timestamptz created_at "criação do registro"
        timestamptz updated_at "última alteração"
    }

    %% ============ BLOCO D — PROGRESSO ============
    user_progress {
        uuid id PK "identificador do progresso"
        uuid user_id FK "usuário"
        int audio_content_id FK "áudio"
        progress_status status "locked, available, in_progress, completed"
        timestamptz completed_at "PRIMEIRA conclusão"
        int listened_seconds "maior posição ouvida em segundos"
        timestamptz created_at "criação do registro"
        timestamptz updated_at "última alteração"
    }

    listening_sessions {
        uuid id PK "identificador da sessão de escuta"
        uuid user_id FK "ouvinte"
        int audio_content_id FK "áudio ouvido"
        timestamptz started_at "início da reprodução"
        timestamptz ended_at "fim da reprodução"
        int seconds_played "segundos efetivamente tocados"
        timestamptz created_at "criação do registro"
        timestamptz updated_at "última alteração"
    }

    %% ============ BLOCO E — FLASHCARDS ============
    flashcard_sessions {
        uuid id PK "identificador da sessão de respostas"
        uuid user_id FK "usuário"
        int audio_content_id FK "áudio cujos cards foram respondidos"
        session_status status "in_progress, pending_review, reviewed"
        timestamptz started_at "início das respostas"
        timestamptz completed_at "usuário respondeu todos os cards"
        timestamptz reviewed_at "IA corrigiu o lote"
        varchar ai_model "modelo de IA da correção"
        jsonb ai_feedback_batch "feedback geral do lote"
        timestamptz created_at "criação do registro"
        timestamptz updated_at "última alteração"
    }

    flashcard_attempts {
        uuid id PK "identificador da tentativa"
        uuid user_id FK "usuário, consome 1 crédito"
        uuid session_id FK "sessão de respostas"
        int flashcard_id FK "card respondido"
        uuid api_key_id FK "chave própria Pro, NULL = plataforma"
        text response_text "resposta digitada, sem áudio"
        jsonb ai_feedback "feedback da IA para o card"
        numeric ai_score "nota da IA de 0 a 100"
        varchar ai_model "modelo de IA da correção"
        bool is_correct "acertou, NULL até a correção"
        timestamptz attempted_at "momento da resposta"
        timestamptz created_at "criação do registro"
        timestamptz updated_at "última alteração"
    }

    %% ============ BLOCO F — REPETIÇÃO ESPAÇADA ============
    review_schedules {
        uuid id PK "identificador do agendamento"
        uuid user_id FK "usuário"
        int flashcard_id FK "card agendado"
        smallint interval_days "intervalo atual: 1, 3, 7, 14, 21 ou 30"
        numeric ease_factor "fixo 2.50, informativo"
        int repetitions "acertos consecutivos"
        timestamptz next_review_at "próxima revisão"
        timestamptz last_reviewed_at "última revisão"
        review_status status "active, graduated, suspended"
        timestamptz created_at "criação do registro"
        timestamptz updated_at "última alteração"
    }

    review_logs {
        uuid id PK "identificador do registro de revisão"
        uuid user_id FK "usuário"
        int flashcard_id FK "card revisado"
        timestamptz reviewed_at "momento da revisão"
        bool was_correct "acertou na revisão"
        smallint interval_before "intervalo antes, em dias"
        smallint interval_after "intervalo depois, em dias"
        timestamptz created_at "criação do registro"
        timestamptz updated_at "última alteração"
    }

    %% ============ BLOCO G — API KEYS PRO ============
    user_api_keys {
        uuid id PK "identificador da chave"
        uuid user_id FK "dono da chave, plano Pro"
        varchar provider "provedor de IA, ex openai"
        bytea encrypted_key "chave cifrada com AES-GCM"
        varchar key_fingerprint "impressão digital SHA-256 parcial"
        timestamptz created_at "cadastro da chave"
        timestamptz updated_at "última alteração"
        timestamptz revoked_at "revogação, nunca apagar"
    }

    %% ============ RELACIONAMENTOS ============
    users ||--o{ addresses : "possui"
    users ||--o{ user_roles : "recebe"
    roles ||--o{ user_roles : "é atribuído em"
    users ||--o{ refresh_tokens : "mantém sessões"

    users ||--o{ subscriptions : "assina"
    plans ||--o{ subscriptions : "é contratado em"
    users ||--o{ payment_methods : "cadastra"
    subscriptions ||--o{ payments : "gera"

    categories ||--o{ sections : "agrupa"
    sections ||--o{ audio_contents : "contém"
    audio_contents ||--o{ flashcards : "gera"

    users ||--o{ user_progress : "acompanha"
    audio_contents ||--o{ user_progress : "é acompanhado em"
    users ||--o{ listening_sessions : "ouve"
    audio_contents ||--o{ listening_sessions : "é ouvido em"

    users ||--o{ flashcard_sessions : "inicia"
    audio_contents ||--o{ flashcard_sessions : "é avaliado em"
    flashcard_sessions ||--o{ flashcard_attempts : "agrupa"
    users ||--o{ flashcard_attempts : "responde"
    flashcards ||--o{ flashcard_attempts : "é respondido em"
    user_api_keys |o--o{ flashcard_attempts : "custeia"

    users ||--o{ review_schedules : "tem agendado"
    flashcards ||--o{ review_schedules : "é agendado em"
    users ||--o{ review_logs : "registra"
    flashcards ||--o{ review_logs : "é revisado em"

    users ||--o{ user_api_keys : "cadastra"
```

---

## 3. Diagrama simplificado (para o slide do pitch)

Mesmas 20 entidades e relacionamentos, sem atributos, para caber em um slide.

```mermaid
erDiagram
    users ||--o{ addresses : "possui"
    users ||--o{ user_roles : "recebe"
    roles ||--o{ user_roles : "é atribuído em"
    users ||--o{ refresh_tokens : "mantém"
    users ||--o{ subscriptions : "assina"
    plans ||--o{ subscriptions : "contratado em"
    users ||--o{ payment_methods : "cadastra"
    subscriptions ||--o{ payments : "gera"
    categories ||--o{ sections : "agrupa"
    sections ||--o{ audio_contents : "contém"
    audio_contents ||--o{ flashcards : "gera"
    users ||--o{ user_progress : "acompanha"
    audio_contents ||--o{ user_progress : "acompanhado em"
    users ||--o{ listening_sessions : "ouve"
    audio_contents ||--o{ listening_sessions : "ouvido em"
    users ||--o{ flashcard_sessions : "inicia"
    audio_contents ||--o{ flashcard_sessions : "avaliado em"
    flashcard_sessions ||--o{ flashcard_attempts : "agrupa"
    users ||--o{ flashcard_attempts : "responde"
    flashcards ||--o{ flashcard_attempts : "respondido em"
    user_api_keys |o--o{ flashcard_attempts : "custeia"
    users ||--o{ review_schedules : "agenda"
    flashcards ||--o{ review_schedules : "agendado em"
    users ||--o{ review_logs : "registra"
    flashcards ||--o{ review_logs : "revisado em"
    users ||--o{ user_api_keys : "cadastra"
```

---

## 4. Entidades e atributos

### Bloco A — Identidade e acesso

**1. `users` — Usuários.** Pessoa cadastrada no app (aluno, suporte ou administrador).
Atributos: `id` (PK, UUID), `full_name`, `email` (UK, `citext`), `password_hash`, `phone`, `birth_date`, `cpf_hash` (UK, opcional), `cpf_last3`, `is_active`, `email_verified_at`, `last_login_at`, `created_at`, `updated_at`, `deleted_at`.
Regras: e-mail único sem distinção de maiúsculas/minúsculas (`Ana@x.com` = `ana@x.com`); CPF nunca em claro; exclusão é lógica (`deleted_at`) para preservar histórico de assinaturas e pagamentos.

**2. `addresses` — Endereços.** Endereços do usuário (usados em cobrança).
Atributos: `id` (PK, UUID), `user_id` (FK), `cep`, `street`, `number`, `complement`, `neighborhood`, `city`, `state`, `country`, `is_default`, `created_at`, `updated_at`.
Regra: no máximo **um** endereço com `is_default = true` por usuário.

**3. `roles` — Papéis.** Catálogo fixo de papéis de acesso.
Atributos: `id` (PK, SERIAL), `code` (UK, enum `user_role`), `name`, `description`, `created_at`, `updated_at`.

**4. `user_roles` — Papéis do usuário (entidade associativa N:N).** Liga usuários a papéis.
Atributos: `user_id` (PK, FK), `role_id` (PK, FK), `created_at`, `updated_at`.
Regra: a chave primária composta (`user_id`, `role_id`) impede atribuir o mesmo papel duas vezes.

**5. `refresh_tokens` — Tokens de renovação de sessão.** Permitem manter o usuário logado.
Atributos: `id` (PK, UUID), `user_id` (FK), `token_hash` (UK), `expires_at`, `revoked_at`, `created_at`, `updated_at`.
Regra: guarda-se só o **hash** do token; um vazamento do banco não permite sequestrar sessões.

### Bloco B — Comercial

**6. `plans` — Planos.** Catálogo de planos: Free, Premium e Pro.
Atributos: `id` (PK, SERIAL), `code` (UK, enum `plan_code`), `name`, `price_cents`, `currency`, `cycle`, `flashcard_limit`, `has_full_content`, `allows_own_api_key`, `is_active`, `created_at`, `updated_at`.
Regras: Free = 10 tentativas/mês e 3 categorias; Premium = 300/mês e todo o conteúdo; Pro = `flashcard_limit` NULL (ilimitado) com API key própria.

**7. `subscriptions` — Assinaturas.** Histórico de planos contratados pelo usuário.
Atributos: `id` (PK, UUID), `user_id` (FK), `plan_id` (FK), `status`, `started_at`, `ended_at`, `created_at`, `updated_at`, `deleted_at`.
Regras: upgrade/downgrade **não altera** o registro atual — cria um **novo** registro e preenche `ended_at` no anterior; no máximo **uma** assinatura `active` por usuário.

**8. `payment_methods` — Meios de pagamento.** Cartões tokenizados pelo gateway (stub).
Atributos: `id` (PK, UUID), `user_id` (FK), `gateway`, `gateway_customer_id`, `card_token` (UK), `brand`, `last4`, `exp_month`, `exp_year`, `is_default`, `created_at`, `updated_at`.
Regra: **sem PAN e sem CVV** — apenas token, bandeira, 4 últimos dígitos e validade.

**9. `payments` — Pagamentos.** Cobranças de uma assinatura.
Atributos: `id` (PK, UUID), `subscription_id` (FK), `amount_cents`, `status`, `paid_at`, `gateway_payment_id` (UK), `created_at`, `updated_at`.
Regra: plano Free não gera pagamentos.

### Bloco C — Catálogo de conteúdo

**10. `categories` — Categorias.** As 9 trilhas de estudo (ex.: "Machine Learning").
Atributos: `id` (PK, SERIAL), `name`, `slug` (UK), `description`, `is_free`, `order_index` (UK), `created_at`, `updated_at`.
Regra: exatamente 3 categorias com `is_free = true` (as liberadas no Free).

**11. `sections` — Seções.** Subdivisões de uma categoria (módulos).
Atributos: `id` (PK, SERIAL), `category_id` (FK), `name`, `description`, `order_index`, `created_at`, `updated_at`.
Regra: `order_index` único **dentro da categoria** (`category_id` + `order_index`).

**12. `audio_contents` — Áudios.** Episódios de áudio; unidade de progresso do aluno.
Atributos: `id` (PK, SERIAL), `section_id` (FK), `title`, `description`, `audio_url`, `transcript_text`, `duration_seconds`, `order_index`, `source_doc_url`, `source_version`, `is_free`, `created_at`, `updated_at`.
Regras: `order_index` único dentro da seção; `is_free` permite liberar um áudio de amostra mesmo dentro de categoria paga.

**13. `flashcards` — Flashcards.** Perguntas geradas a partir de um áudio.
Atributos: `id` (PK, SERIAL), `audio_content_id` (FK), `question`, `expected_answer`, `alternative_answers` (lista de textos), `difficulty`, `order_index`, `created_at`, `updated_at`.
Regra: `order_index` único dentro do áudio.

### Bloco D — Progresso de escuta

**14. `user_progress` — Progresso por áudio.** Situação de cada áudio para cada usuário.
Atributos: `id` (PK, UUID), `user_id` (FK), `audio_content_id` (FK), `status`, `completed_at`, `listened_seconds`, `created_at`, `updated_at`.
Regras: um único registro por (`user_id`, `audio_content_id`); progressão sequencial — o backend decide o desbloqueio e o banco registra `status = 'locked'`; `completed_at` guarda **somente a primeira** conclusão.

**15. `listening_sessions` — Sessões de escuta.** Cada vez que o usuário dá play (inclusive reouvidas).
Atributos: `id` (PK, UUID), `user_id` (FK), `audio_content_id` (FK), `started_at`, `ended_at`, `seconds_played`, `created_at`, `updated_at`.
Regra: alimenta os "minutos ouvidos" do calendário.

### Bloco E — Flashcards com correção em lote

**16. `flashcard_sessions` — Sessões de respostas.** Agrupa as respostas de um usuário a **todos** os cards de um áudio.
Atributos: `id` (PK, UUID), `user_id` (FK), `audio_content_id` (FK), `status`, `started_at`, `completed_at`, `reviewed_at`, `ai_model`, `ai_feedback_batch`, `created_at`, `updated_at`.
Ciclo de vida: `in_progress` (respondendo) → `pending_review` (todos respondidos, aguardando IA) → `reviewed` (IA corrigiu o lote).

**17. `flashcard_attempts` — Tentativas.** Resposta de texto a um flashcard dentro de uma sessão.
Atributos: `id` (PK, UUID), `user_id` (FK), `session_id` (FK), `flashcard_id` (FK), `api_key_id` (FK, opcional), `response_text`, `ai_feedback`, `ai_score`, `ai_model`, `is_correct`, `attempted_at`, `created_at`, `updated_at`.
Regras: uma tentativa por card em cada sessão (`session_id` + `flashcard_id` únicos); cada registro consome **1 crédito** do limite mensal; tentativas bloqueadas pelo limite **não são gravadas**; campos da IA ficam NULL até a correção em lote.

### Bloco F — Repetição espaçada

**18. `review_schedules` — Agenda de revisão.** Próxima revisão de cada card para cada usuário.
Atributos: `id` (PK, UUID), `user_id` (FK), `flashcard_id` (FK), `interval_days`, `ease_factor`, `repetitions`, `next_review_at`, `last_reviewed_at`, `status`, `created_at`, `updated_at`.
Regras: um registro por (`user_id`, `flashcard_id`); intervalos fixos {1, 3, 7, 14, 21, 30}; erro volta para 1 dia; acerto avança um degrau; acerto no intervalo de 30 → `graduated`; `ease_factor` fixo em 2.50, reservado para futura migração ao algoritmo SM-2.

**19. `review_logs` — Histórico de revisões.** Registro imutável de cada revisão feita.
Atributos: `id` (PK, UUID), `user_id` (FK), `flashcard_id` (FK), `reviewed_at`, `was_correct`, `interval_before`, `interval_after`, `created_at`, `updated_at`.
Regra: a taxa de erro (`wrong_rate`) usada na priorização é **calculada** a partir daqui — sem tabela extra.

### Bloco G — Chaves de API do plano Pro

**20. `user_api_keys` — Chaves de API próprias.** Chave do provedor de IA cadastrada pelo usuário Pro.
Atributos: `id` (PK, UUID), `user_id` (FK), `provider`, `encrypted_key`, `key_fingerprint`, `created_at`, `updated_at`, `revoked_at`.
Regras: chave guardada **cifrada** (AES-GCM); revogação só por `revoked_at` — registros **nunca são apagados**, pois tentativas antigas apontam para eles.

---

## 5. Relacionamentos e cardinalidades

Leitura: `1:N (0..N)` = um registro do lado "1" pode ter zero ou vários do lado "N"; o lado "N" sempre aponta para exatamente um.

| # | Relacionamento | Cardinalidade | Justificativa |
|---|---|---|---|
| 1 | `users` → `addresses` | 1:N (0..N) | Endereço é opcional; o usuário pode ter casa, trabalho etc. Cada endereço pertence a um único usuário. |
| 2 | `users` ↔ `roles` via `user_roles` | N:N | Um usuário pode acumular papéis (ex.: `student` e `support`) e cada papel é dado a muitos usuários. Resolvido pela entidade associativa `user_roles`. |
| 3 | `users` → `refresh_tokens` | 1:N (0..N) | Um token por dispositivo logado; usuário sem login ativo tem zero. |
| 4 | `users` → `subscriptions` | 1:N (0..N) | Histórico preservado: cada troca de plano cria uma nova assinatura. |
| 5 | `plans` → `subscriptions` | 1:N (0..N) | Um plano é contratado por muitos usuários; um plano novo pode ainda não ter assinantes. |
| 6 | `users` → `payment_methods` | 1:N (0..N) | Usuário Free não precisa de cartão; usuário pago pode ter mais de um. |
| 7 | `subscriptions` → `payments` | 1:N (0..N) | Uma cobrança por ciclo; assinatura Free não gera pagamento. |
| 8 | `categories` → `sections` | 1:N (0..N) | Uma categoria tem várias seções (2 nas seeds); pode existir vazia enquanto o conteúdo é produzido. |
| 9 | `sections` → `audio_contents` | 1:N (0..N) | Decisão do projeto: 1 seção tem N áudios; 1 áudio pertence a 1 seção. |
| 10 | `audio_contents` → `flashcards` | 1:N (0..N) | Decisão do projeto: 1 áudio gera N flashcards; 1 flashcard pertence a 1 áudio. |
| 11 | `users` → `user_progress` | 1:N (0..N) | Um registro por áudio que o usuário já viu ou que foi desbloqueado. |
| 12 | `audio_contents` → `user_progress` | 1:N (0..N) | Cada áudio é acompanhado por vários usuários. Junto com #11, forma uma relação N:N com atributos (status, conclusão). |
| 13 | `users` → `listening_sessions` | 1:N (0..N) | Cada play gera uma sessão; reouvir gera novas sessões. |
| 14 | `audio_contents` → `listening_sessions` | 1:N (0..N) | O mesmo áudio é ouvido muitas vezes. |
| 15 | `users` → `flashcard_sessions` | 1:N (0..N) | Uma sessão por rodada de respostas de um áudio. |
| 16 | `audio_contents` → `flashcard_sessions` | 1:N (0..N) | A sessão sempre se refere aos cards de um único áudio. |
| 17 | `flashcard_sessions` → `flashcard_attempts` | 1:N (0..N) | A sessão agrupa as respostas; começa com zero (`in_progress`) e termina com uma por card. |
| 18 | `users` → `flashcard_attempts` | 1:N (0..N) | Necessário para contar créditos do mês direto pela tentativa (ver nota de desnormalização). |
| 19 | `flashcards` → `flashcard_attempts` | 1:N (0..N) | O mesmo card é respondido por muitos usuários e em várias sessões. |
| 20 | `user_api_keys` → `flashcard_attempts` | 1:N, opcional (0..1 no lado da tentativa) | Só tentativas de usuários Pro usam chave própria; as demais ficam com `api_key_id` NULL. |
| 21 | `users` → `review_schedules` | 1:N (0..N) | Um agendamento por card que o usuário já respondeu. |
| 22 | `flashcards` → `review_schedules` | 1:N (0..N) | Junto com #21, forma N:N com atributos (intervalo, próxima data). |
| 23 | `users` → `review_logs` | 1:N (0..N) | Cada revisão feita gera um registro. |
| 24 | `flashcards` → `review_logs` | 1:N (0..N) | O mesmo card é revisado várias vezes ao longo do tempo. |
| 25 | `users` → `user_api_keys` | 1:N (0..N) | Usuário Pro pode trocar de chave ou usar mais de um provedor; chaves antigas ficam revogadas. |

### Nota de desnormalização controlada

`flashcard_attempts.user_id` repete o `user_id` da sessão. Foi mantido de propósito: a contagem mensal de créditos (limite do plano) é feita **direto** em `flashcard_attempts` com `DATE_TRUNC('month', attempted_at)`, sem JOIN. A consistência (o `user_id` da tentativa é o mesmo da sessão) será verificada pelo `scripts/check_seeds.py` na Etapa 7.

---

## 6. Domínios enumerados (enums)

| Enum | Valores | Usado em |
|---|---|---|
| `user_role` | `admin`, `student`, `support` | `roles.code` |
| `plan_code` | `free`, `premium`, `pro` | `plans.code` |
| `subscription_status` | `active`, `past_due`, `canceled`, `expired` | `subscriptions.status` |
| `payment_status` | `pending`, `paid`, `failed`, `refunded` | `payments.status` |
| `progress_status` | `locked`, `available`, `in_progress`, `completed` | `user_progress.status` |
| `session_status` | `in_progress`, `pending_review`, `reviewed` | `flashcard_sessions.status` |
| `review_status` | `active`, `graduated`, `suspended` | `review_schedules.status` |

---

## 7. Informações derivadas (não são entidades)

Estas informações são **calculadas** por consulta, sem tabela própria, para evitar dados duplicados que possam ficar desatualizados:

| Informação | Como é obtida |
|---|---|
| Créditos usados no mês | `COUNT(*)` em `flashcard_attempts` filtrando `DATE_TRUNC('month', attempted_at)` do mês atual |
| Taxa de erro por card (`wrong_rate`) | Proporção de `was_correct = false` em `review_logs` |
| Atividade diária (calendário) | View `v_user_daily_activity` (Etapa 4), que agrega `flashcard_attempts` e `listening_sessions` por dia |
| Plano atual do usuário | Assinatura com `status = 'active'` e `ended_at` NULL |

---

## 8. Notas de conformidade LGPD e PCI-DSS

### LGPD (Lei 13.709/2018)

| Dado | Tratamento no modelo | Motivo |
|---|---|---|
| CPF | Opcional; guardado só como `cpf_hash` (HMAC-SHA256 com chave secreta da aplicação) + `cpf_last3` | Minimização. O HMAC usa uma chave secreta porque um hash simples de CPF é fácil de reverter por força bruta (só existem ~10¹¹ CPFs). O `cpf_last3` permite conferência visual ("***.***.***-12") sem expor o número. |
| Áudio do usuário | **Não existe** coluna para isso | A voz é dado biométrico, portanto sensível. O app só aceita respostas por **texto**. |
| Senha | Só `password_hash` (argon2/bcrypt) | Nunca reversível. |
| Tokens de sessão | Só `token_hash` | Um vazamento do banco não permite sequestrar sessões. |
| Telefone e data de nascimento | Opcionais | Coleta só do necessário. |
| Exclusão de conta | Soft delete (`deleted_at`) em `users` | Mantém histórico fiscal de pagamentos. A anonimização dos dados pessoais após o prazo legal é responsabilidade da aplicação. |

### PCI-DSS

| Dado | Tratamento no modelo |
|---|---|
| Número do cartão (PAN) | **Não armazenado.** Apenas `card_token` emitido pelo gateway (stub `tok_fake_xxxx`). |
| CVV | **Nunca armazenado**, em nenhuma forma. |
| Exibição | `brand` + `last4` + `exp_month`/`exp_year`, o suficiente para o usuário reconhecer o cartão. |
| API keys de terceiros (Pro) | `encrypted_key` cifrada com AES-GCM (a chave de cifra fica fora do banco) + `key_fingerprint` para identificar a chave sem decifrar. |

---

## 9. Critério de aceite desta etapa

- [x] 20 entidades mapeadas (mínimo exigido: 20)
- [x] Diagrama completo e simplificado em Mermaid `erDiagram`
- [x] Todas as entidades com atributos, PK e FK marcadas
- [x] 25 relacionamentos com cardinalidade justificada (26 linhas no diagrama, pois o N:N de papéis usa duas)
- [x] Notas LGPD e PCI-DSS
