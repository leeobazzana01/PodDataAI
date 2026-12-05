# 03 — Dicionário de Dados

> **Complementa:** `docs/02_modelo_relacional.md` (estrutura e restrições). Aqui está o **significado** de cada coluna, o formato esperado, um exemplo real das seeds e a classificação LGPD.

---

## 1. Legenda de classificação LGPD/PCI

| Classe | Significado |
|---|---|
| **Público** | Conteúdo do catálogo ou dado comercial público; sem restrição. |
| **Interno** | Dado técnico/operacional do sistema; não identifica a pessoa sozinho. |
| **Pessoal** | Identifica ou se refere a uma pessoa (LGPD art. 5º, I). Acesso restrito; incluído em pedidos de acesso/exclusão do titular. |
| **Pessoal protegido** | Dado pessoal ou segredo guardado só como hash ou cifrado; o valor original não está no banco. |
| **Financeiro tokenizado** | Referência de pagamento emitida pelo gateway; não contém PAN nem CVV (PCI-DSS). |

---

## 2. Glossário dos enums

**`user_role`**

| Valor | Significado |
|---|---|
| `admin` | Administra conteúdo, planos e usuários. |
| `student` | Aluno: ouve áudios e responde flashcards. |
| `support` | Atendimento: consulta contas, sem alterar conteúdo. |

**`plan_code`**

| Valor | Significado |
|---|---|
| `free` | Gratuito: 3 categorias, 10 tentativas/mês. |
| `premium` | Pago: todo o conteúdo, 300 tentativas/mês. |
| `pro` | Pago: todo o conteúdo, ilimitado com API key própria. |

**`subscription_status`**

| Valor | Significado |
|---|---|
| `active` | Vigente e em dia. |
| `past_due` | Vigente com pagamento em atraso. |
| `canceled` | Encerrada por cancelamento ou troca de plano. |
| `expired` | Encerrada por fim do período sem renovação. |

**`payment_status`**

| Valor | Significado |
|---|---|
| `pending` | Cobrança criada, aguardando o gateway. |
| `paid` | Pagamento confirmado. |
| `failed` | Pagamento recusado. |
| `refunded` | Pagamento estornado após confirmação. |

**`progress_status`**

| Valor | Significado |
|---|---|
| `locked` | Bloqueado: o áudio anterior ainda não foi concluído. |
| `available` | Desbloqueado, ainda não iniciado. |
| `in_progress` | Iniciado, não concluído. |
| `completed` | Concluído ao menos uma vez. |

**`session_status`**

| Valor | Significado |
|---|---|
| `in_progress` | Usuário ainda respondendo os flashcards. |
| `pending_review` | Todos respondidos; aguardando correção em lote da IA. |
| `reviewed` | IA corrigiu o lote. |

**`review_status`**

| Valor | Significado |
|---|---|
| `active` | Em ciclo de revisão. |
| `graduated` | Acertou no intervalo de 30 dias; sai da fila. |
| `suspended` | Pausado pelo usuário ou pelo sistema. |

---

## 3. Tabelas

Colunas de auditoria repetidas em todas as tabelas (`created_at`, `updated_at`) aparecem em cada tabela para que cada seção seja autossuficiente.

### Bloco A — Identidade e acesso

#### 3.1 `users`

**Finalidade:** Pessoa cadastrada no app (aluno, suporte ou administrador).  
**Chave primária:** `id` · **Colunas:** 14

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `id` | Identificador único do registro. | UUID v4 gerado pelo banco | `a1b2c3d4-0000-4000-8000-000000000001` | Interno |
| `full_name` | Nome completo do usuário. | Texto, 3 a 150 caracteres | `Ana Beatriz Souza` | Pessoal |
| `email` | E-mail de login; comparação sem distinção de maiúsculas. | Formato `nome@dominio.tld` | `ana.souza@example.com` | Pessoal |
| `password_hash` | Hash da senha (bcrypt/argon2). A senha nunca é guardada. | Hash gerado pela aplicação | `$2a$10$Xk...` | Pessoal protegido |
| `phone` | Telefone com DDI e DDD, só dígitos (opcional). | `+` opcional e 10 a 15 dígitos | `+5511987654321` | Pessoal |
| `birth_date` | Data de nascimento (opcional). | Data a partir de 1900-01-01 | `1998-04-17` | Pessoal |
| `cpf_hash` | HMAC-SHA256 do CPF em hexadecimal (opcional). O CPF nunca é guardado em claro. | 64 caracteres hexadecimais minúsculos | `9f86d081884c7d65...` | Pessoal protegido |
| `cpf_last3` | Três últimos dígitos do CPF, para conferência visual. | 3 dígitos | `412` | Pessoal |
| `is_active` | Conta ativa (true) ou desativada (false). | true / false | `true` | Interno |
| `email_verified_at` | Quando o e-mail foi confirmado; NULL se ainda não. | Data/hora com fuso ou NULL | `2026-10-01 10:00:00-03` | Interno |
| `last_login_at` | Data/hora do último login. | Data/hora com fuso ou NULL | `2026-12-04 21:15:00-03` | Interno |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |
| `deleted_at` | Soft delete: quando o usuário foi excluído logicamente; NULL se ativo. | Data/hora com fuso ou NULL | `NULL` | Interno |

#### 3.2 `addresses`

**Finalidade:** Endereços do usuário (1:N), com no máximo um principal.  
**Chave primária:** `id` · **Colunas:** 13

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `id` | Identificador único do registro. | UUID v4 gerado pelo banco | `a1b2c3d4-0000-4000-8000-000000000001` | Interno |
| `user_id` | Usuário dono do endereço. | UUID existente em `users` | `a1b2c3d4-...-0001` | Interno |
| `cep` | CEP (só dígitos) ou código postal estrangeiro. | Brasil: 8 dígitos | `01310100` | Pessoal |
| `street` | Logradouro. | Texto até 200 caracteres | `Avenida Paulista` | Pessoal |
| `number` | Número (aceita `s/n`). | Texto até 20 caracteres | `1578` | Pessoal |
| `complement` | Complemento (opcional). | Texto até 100 caracteres | `Apto 52` | Pessoal |
| `neighborhood` | Bairro. | Texto até 100 caracteres | `Bela Vista` | Pessoal |
| `city` | Cidade. | Texto até 100 caracteres | `São Paulo` | Pessoal |
| `state` | UF (Brasil) ou estado/província. | Brasil: 2 letras maiúsculas | `SP` | Pessoal |
| `country` | País no padrão ISO-3166 alfa-2. | 2 letras maiúsculas | `BR` | Pessoal |
| `is_default` | Indica o endereço principal do usuário. | true / false | `true` | Interno |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |

#### 3.3 `roles`

**Finalidade:** Catálogo de papéis de acesso (admin, student, support).  
**Chave primária:** `id` · **Colunas:** 6

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `id` | Identificador numérico do papel. | Inteiro ≥ 1 gerado por sequência | `1` | Interno |
| `code` | Código do papel (enum). | `admin`, `student`, `support` | `student` | Público |
| `name` | Nome de exibição do papel. | Texto até 50 caracteres | `Aluno` | Público |
| `description` | Descrição das permissões do papel. | Texto livre | `Acessa conteúdos e responde flashcards` | Público |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |

#### 3.4 `user_roles`

**Finalidade:** Tabela associativa N:N entre usuários e papéis.  
**Chave primária:** `user_id`, `role_id` · **Colunas:** 4

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `user_id` | Usuário que recebe o papel. | UUID existente em `users` | `a1b2c3d4-...-0001` | Interno |
| `role_id` | Papel atribuído. | Inteiro existente em `roles` | `2` | Interno |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |

#### 3.5 `refresh_tokens`

**Finalidade:** Tokens de renovação de sessão; guarda-se apenas o hash.  
**Chave primária:** `id` · **Colunas:** 7

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `id` | Identificador único do registro. | UUID v4 gerado pelo banco | `a1b2c3d4-0000-4000-8000-000000000001` | Interno |
| `user_id` | Usuário dono da sessão. | UUID existente em `users` | `a1b2c3d4-...-0001` | Interno |
| `token_hash` | SHA-256 do refresh token em hexadecimal. | 64 hexadecimais minúsculos | `e3b0c44298fc1c14...` | Pessoal protegido |
| `expires_at` | Data/hora de expiração do token. | Posterior a `created_at` | `2027-01-04 21:15:00-03` | Interno |
| `revoked_at` | Quando o token foi revogado (logout); NULL se válido. | Data/hora com fuso ou NULL | `NULL` | Interno |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |

### Bloco B — Comercial

#### 3.6 `plans`

**Finalidade:** Catálogo de planos comerciais (Free, Premium, Pro).  
**Chave primária:** `id` · **Colunas:** 12

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `id` | Identificador numérico do plano. | Inteiro ≥ 1 gerado por sequência | `1` | Interno |
| `code` | Código do plano (enum). | `free`, `premium`, `pro` | `premium` | Público |
| `name` | Nome comercial do plano. | Texto até 50 caracteres | `Premium` | Público |
| `price_cents` | Preço por ciclo, em centavos. | Inteiro ≥ 0 | `2990` (= R$ 29,90) | Público |
| `currency` | Moeda no padrão ISO-4217. | 3 letras maiúsculas | `BRL` | Público |
| `cycle` | Ciclo de cobrança. | `monthly` ou `yearly` | `monthly` | Público |
| `flashcard_limit` | Tentativas de flashcard por mês; NULL = ilimitado. | Inteiro > 0 ou NULL | `300` | Público |
| `has_full_content` | Acesso a todas as categorias (true) ou só às gratuitas. | true / false | `true` | Público |
| `allows_own_api_key` | Permite cadastrar API key própria de IA. | true / false | `false` | Público |
| `is_active` | Plano disponível para venda. | true / false | `true` | Público |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |

#### 3.7 `subscriptions`

**Finalidade:** Histórico de assinaturas; troca de plano = novo registro + `ended_at` no anterior.  
**Chave primária:** `id` · **Colunas:** 9

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `id` | Identificador único do registro. | UUID v4 gerado pelo banco | `a1b2c3d4-0000-4000-8000-000000000001` | Interno |
| `user_id` | Usuário assinante. | UUID existente em `users` | `a1b2c3d4-...-0005` | Interno |
| `plan_id` | Plano contratado. | Inteiro existente em `plans` | `2` | Interno |
| `status` | Situação da assinatura (enum). | `active`, `past_due`, `canceled`, `expired` | `active` | Interno |
| `started_at` | Início da vigência. | Data/hora com fuso | `2026-09-01 00:00:00-03` | Interno |
| `ended_at` | Fim da vigência; NULL enquanto vigente. | ≥ `started_at` ou NULL | `NULL` | Interno |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |
| `deleted_at` | Soft delete: quando a assinatura foi excluído logicamente; NULL se ativo. | Data/hora com fuso ou NULL | `NULL` | Interno |

#### 3.8 `payment_methods`

**Finalidade:** Cartões tokenizados pelo gateway (stub). Sem PAN e sem CVV.  
**Chave primária:** `id` · **Colunas:** 12

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `id` | Identificador único do registro. | UUID v4 gerado pelo banco | `a1b2c3d4-0000-4000-8000-000000000001` | Interno |
| `user_id` | Titular do meio de pagamento. | UUID existente em `users` | `a1b2c3d4-...-0005` | Interno |
| `gateway` | Gateway que emitiu o token (stub no projeto). | Texto até 30 caracteres | `fakepay` | Financeiro tokenizado |
| `gateway_customer_id` | Identificador do cliente no gateway. | Texto até 100 caracteres | `cus_fake_0005` | Financeiro tokenizado |
| `card_token` | Token do cartão emitido pelo gateway; substitui o número do cartão. | Texto que não pode ser um número de cartão | `tok_fake_4f9a` | Financeiro tokenizado |
| `brand` | Bandeira do cartão. | `visa`, `mastercard`, `amex`, `elo`, `hipercard`, `diners` | `visa` | Financeiro tokenizado |
| `last4` | Quatro últimos dígitos do cartão. | 4 dígitos | `4242` | Financeiro tokenizado |
| `exp_month` | Mês de validade. | 1 a 12 | `8` | Financeiro tokenizado |
| `exp_year` | Ano de validade (4 dígitos). | 2000 a 2100 | `2029` | Financeiro tokenizado |
| `is_default` | Meio de pagamento principal do usuário. | true / false | `true` | Interno |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |

#### 3.9 `payments`

**Finalidade:** Cobranças de uma assinatura paga.  
**Chave primária:** `id` · **Colunas:** 8

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `id` | Identificador único do registro. | UUID v4 gerado pelo banco | `a1b2c3d4-0000-4000-8000-000000000001` | Interno |
| `subscription_id` | Assinatura cobrada. | UUID existente em `subscriptions` | `b2c3d4e5-...-0001` | Interno |
| `amount_cents` | Valor cobrado, em centavos. | Inteiro > 0 | `2990` | Interno |
| `status` | Situação do pagamento (enum). | `pending`, `paid`, `failed`, `refunded` | `paid` | Interno |
| `paid_at` | Confirmação do pagamento; NULL se não pago. | Data/hora com fuso ou NULL | `2026-11-01 08:02:11-03` | Interno |
| `gateway_payment_id` | Identificador da transação no gateway. | Texto até 100 caracteres | `pay_fake_000123` | Financeiro tokenizado |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |

### Bloco C — Catálogo de conteúdo

#### 3.10 `categories`

**Finalidade:** As 9 trilhas de estudo do catálogo.  
**Chave primária:** `id` · **Colunas:** 8

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `id` | Identificador numérico da categoria. | Inteiro ≥ 1 gerado por sequência | `1` | Interno |
| `name` | Nome exibido da categoria. | Texto até 100 caracteres | `Machine Learning` | Público |
| `slug` | Identificador amigável para URLs. | minúsculas, dígitos e hífens | `machine-learning` | Público |
| `description` | Descrição da trilha. | Texto livre | `Fundamentos de aprendizado supervisionado...` | Público |
| `is_free` | Liberada no plano Free (3 categorias). | true / false | `false` | Público |
| `order_index` | Posição de exibição no app. | Inteiro ≥ 1, único | `6` | Público |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |

#### 3.11 `sections`

**Finalidade:** Módulos dentro de uma categoria.  
**Chave primária:** `id` · **Colunas:** 7

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `id` | Identificador numérico da seção. | Inteiro ≥ 1 gerado por sequência | `1` | Interno |
| `category_id` | Categoria a que a seção pertence. | Inteiro existente em `categories` | `6` | Público |
| `name` | Nome exibido da seção. | Texto até 150 caracteres | `Regressão e Classificação` | Público |
| `description` | Descrição da seção. | Texto livre | `Modelos lineares e métricas...` | Público |
| `order_index` | Posição dentro da categoria. | Inteiro ≥ 1, único na categoria | `1` | Público |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |

#### 3.12 `audio_contents`

**Finalidade:** Episódios de áudio; unidade de progresso do aluno.  
**Chave primária:** `id` · **Colunas:** 13

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `id` | Identificador numérico do áudio. | Inteiro ≥ 1 gerado por sequência | `1` | Interno |
| `section_id` | Seção a que o áudio pertence. | Inteiro existente em `sections` | `11` | Público |
| `title` | Título do episódio. | Texto até 200 caracteres | `Regressão linear na prática` | Público |
| `description` | Resumo do conteúdo. | Texto livre | `Como ajustar uma reta...` | Público |
| `audio_url` | URL do arquivo de áudio na CDN. | URL `https://`, única | `https://cdn.example.com/audio/ml-regressao-linear.mp3` | Público |
| `transcript_text` | Transcrição do áudio (acessibilidade e geração de flashcards). | Texto livre | `Neste episódio vamos...` | Público |
| `duration_seconds` | Duração do áudio em segundos. | Inteiro > 0 | `540` | Público |
| `order_index` | Posição dentro da seção (define a sequência de desbloqueio). | Inteiro ≥ 1, único na seção | `1` | Público |
| `source_doc_url` | Documentação oficial usada como fonte. | URL `https://` ou NULL | `https://scikit-learn.org/stable/modules/linear_model.html` | Público |
| `source_version` | Versão da documentação de origem. | Texto até 50 caracteres | `scikit-learn 1.5` | Público |
| `is_free` | Áudio de amostra liberado no Free mesmo em categoria paga. | true / false | `false` | Público |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |

#### 3.13 `flashcards`

**Finalidade:** Perguntas geradas a partir de um áudio.  
**Chave primária:** `id` · **Colunas:** 9

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `id` | Identificador numérico do flashcard. | Inteiro ≥ 1 gerado por sequência | `1` | Interno |
| `audio_content_id` | Áudio que originou o flashcard. | Inteiro existente em `audio_contents` | `31` | Público |
| `question` | Pergunta exibida ao aluno. | Texto não vazio | `O que a regressão linear minimiza?` | Público |
| `expected_answer` | Resposta de referência para a correção da IA. | Texto não vazio | `A soma dos erros quadráticos` | Público |
| `alternative_answers` | Outras formulações aceitas como corretas. | Lista de textos (pode ser vazia) | `{"o erro quadrático médio","MSE"}` | Público |
| `difficulty` | Dificuldade do card. | 1 = fácil, 2 = médio, 3 = difícil | `2` | Público |
| `order_index` | Posição do card dentro do áudio. | Inteiro ≥ 1, único no áudio | `1` | Público |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |

### Bloco D — Progresso de escuta

#### 3.14 `user_progress`

**Finalidade:** Situação de cada áudio para cada usuário (desbloqueio sequencial e conclusão).  
**Chave primária:** `id` · **Colunas:** 8

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `id` | Identificador único do registro. | UUID v4 gerado pelo banco | `a1b2c3d4-0000-4000-8000-000000000001` | Interno |
| `user_id` | Usuário. | UUID existente em `users` | `a1b2c3d4-...-0005` | Interno |
| `audio_content_id` | Áudio acompanhado. | Inteiro existente em `audio_contents` | `31` | Interno |
| `status` | Situação do áudio para o usuário (enum). | `locked`, `available`, `in_progress`, `completed` | `completed` | Interno |
| `completed_at` | Data/hora da PRIMEIRA conclusão; reouvidas não alteram. | Data/hora com fuso ou NULL | `2026-11-12 19:40:00-03` | Interno |
| `listened_seconds` | Maior posição já alcançada no áudio, em segundos. | Inteiro ≥ 0 | `540` | Interno |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |

#### 3.15 `listening_sessions`

**Finalidade:** Cada reprodução de um áudio (inclusive reouvidas).  
**Chave primária:** `id` · **Colunas:** 8

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `id` | Identificador único do registro. | UUID v4 gerado pelo banco | `a1b2c3d4-0000-4000-8000-000000000001` | Interno |
| `user_id` | Usuário que ouviu. | UUID existente em `users` | `a1b2c3d4-...-0005` | Interno |
| `audio_content_id` | Áudio reproduzido. | Inteiro existente em `audio_contents` | `31` | Interno |
| `started_at` | Início da reprodução. | Data/hora com fuso | `2026-11-12 19:31:00-03` | Interno |
| `ended_at` | Fim da reprodução; NULL se interrompida sem registro. | ≥ `started_at` ou NULL | `2026-11-12 19:40:00-03` | Interno |
| `seconds_played` | Segundos efetivamente tocados nesta sessão. | Inteiro ≥ 0 | `540` | Interno |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |

### Bloco E — Flashcards (correção em lote)

#### 3.16 `flashcard_sessions`

**Finalidade:** Rodada de respostas a todos os flashcards de um áudio, corrigida em lote pela IA.  
**Chave primária:** `id` · **Colunas:** 11

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `id` | Identificador único do registro. | UUID v4 gerado pelo banco | `a1b2c3d4-0000-4000-8000-000000000001` | Interno |
| `user_id` | Usuário que respondeu. | UUID existente em `users` | `a1b2c3d4-...-0005` | Interno |
| `audio_content_id` | Áudio cujos flashcards foram respondidos. | Inteiro existente em `audio_contents` | `31` | Interno |
| `status` | Etapa da sessão (enum). | `in_progress`, `pending_review`, `reviewed` | `reviewed` | Interno |
| `started_at` | Início das respostas. | Data/hora com fuso | `2026-11-12 19:41:00-03` | Interno |
| `completed_at` | Quando o usuário respondeu todos os cards. | ≥ `started_at` ou NULL | `2026-11-12 19:46:00-03` | Interno |
| `reviewed_at` | Quando a IA terminou a correção do lote. | ≥ `completed_at` ou NULL | `2026-11-12 19:46:20-03` | Interno |
| `ai_model` | Modelo de IA que corrigiu o lote. | Texto até 100 caracteres | `claude-haiku-4-5` | Interno |
| `ai_feedback_batch` | Feedback geral do lote (resumo, pontos fortes, a revisar). | Objeto JSON | `{"resumo":"Bom domínio..."}` | Interno |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |

#### 3.17 `flashcard_attempts`

**Finalidade:** Resposta de texto a um flashcard dentro de uma sessão; cada registro consome 1 crédito.  
**Chave primária:** `id` · **Colunas:** 13

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `id` | Identificador único do registro. | UUID v4 gerado pelo banco | `a1b2c3d4-0000-4000-8000-000000000001` | Interno |
| `user_id` | Usuário que respondeu (repetido da sessão para contar créditos sem JOIN). | UUID igual ao `user_id` da sessão | `a1b2c3d4-...-0005` | Interno |
| `session_id` | Sessão de respostas a que a tentativa pertence. | UUID existente em `flashcard_sessions` | `c3d4e5f6-...-0001` | Interno |
| `flashcard_id` | Flashcard respondido. | Inteiro existente em `flashcards` | `121` | Interno |
| `api_key_id` | Chave própria usada na correção (Pro); NULL = chave da plataforma. | UUID existente em `user_api_keys` ou NULL | `NULL` | Interno |
| `response_text` | Resposta digitada pelo aluno. Áudio do usuário nunca é armazenado. | Texto de 1 a 2000 caracteres | `Minimiza o erro quadrático` | Pessoal |
| `ai_feedback` | Feedback da IA para este card; NULL até a correção. | Objeto JSON | `{"comentario":"Correto, citou MSE"}` | Interno |
| `ai_score` | Nota atribuída pela IA; NULL até a correção. | 0.00 a 100.00 | `92.50` | Interno |
| `ai_model` | Modelo de IA que corrigiu. | Texto até 100 caracteres | `claude-haiku-4-5` | Interno |
| `is_correct` | Resultado da correção; NULL até a IA corrigir. | true / false / NULL | `true` | Interno |
| `attempted_at` | Momento da resposta; base da contagem mensal de créditos. | Data/hora com fuso | `2026-11-12 19:43:10-03` | Interno |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |

### Bloco F — Repetição espaçada

#### 3.18 `review_schedules`

**Finalidade:** Próxima revisão espaçada de cada flashcard para cada usuário.  
**Chave primária:** `id` · **Colunas:** 11

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `id` | Identificador único do registro. | UUID v4 gerado pelo banco | `a1b2c3d4-0000-4000-8000-000000000001` | Interno |
| `user_id` | Usuário. | UUID existente em `users` | `a1b2c3d4-...-0005` | Interno |
| `flashcard_id` | Flashcard agendado. | Inteiro existente em `flashcards` | `121` | Interno |
| `interval_days` | Intervalo atual em dias. | 1, 3, 7, 14, 21 ou 30 | `7` | Interno |
| `ease_factor` | Fator de facilidade; fixo em 2.50, informativo (reservado para SM-2). | Decimal > 0 | `2.50` | Interno |
| `repetitions` | Acertos consecutivos na revisão. | Inteiro ≥ 0 | `2` | Interno |
| `next_review_at` | Data/hora da próxima revisão. | Data/hora com fuso | `2026-12-05 00:00:00-03` | Interno |
| `last_reviewed_at` | Data/hora da última revisão; NULL se nunca revisado. | Data/hora com fuso ou NULL | `2026-11-28 20:10:00-03` | Interno |
| `status` | Situação do agendamento (enum). | `active`, `graduated`, `suspended` | `active` | Interno |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |

#### 3.19 `review_logs`

**Finalidade:** Histórico imutável de cada revisão espaçada realizada.  
**Chave primária:** `id` · **Colunas:** 9

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `id` | Identificador único do registro. | UUID v4 gerado pelo banco | `a1b2c3d4-0000-4000-8000-000000000001` | Interno |
| `user_id` | Usuário que revisou. | UUID existente em `users` | `a1b2c3d4-...-0005` | Interno |
| `flashcard_id` | Flashcard revisado. | Inteiro existente em `flashcards` | `121` | Interno |
| `reviewed_at` | Momento da revisão. | Data/hora com fuso | `2026-11-28 20:10:00-03` | Interno |
| `was_correct` | Acertou (true) ou errou (false) na revisão. | true / false | `true` | Interno |
| `interval_before` | Intervalo antes da revisão, em dias. | 1, 3, 7, 14, 21 ou 30 | `3` | Interno |
| `interval_after` | Intervalo depois da revisão, em dias. | 1, 3, 7, 14, 21 ou 30 | `7` | Interno |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |

### Bloco G — Chaves de API (plano Pro)

#### 3.20 `user_api_keys`

**Finalidade:** API keys de IA de usuários Pro, cifradas; revogadas, nunca apagadas.  
**Chave primária:** `id` · **Colunas:** 8

| Coluna | Descrição | Domínio / formato | Exemplo | Classe LGPD |
|---|---|---|---|---|
| `id` | Identificador único do registro. | UUID v4 gerado pelo banco | `a1b2c3d4-0000-4000-8000-000000000001` | Interno |
| `user_id` | Usuário Pro dono da chave. | UUID existente em `users` | `a1b2c3d4-...-0008` | Interno |
| `provider` | Provedor de IA da chave. | minúsculas, dígitos, `_` e `-` | `anthropic` | Interno |
| `encrypted_key` | Chave cifrada com AES-GCM (nonce + texto cifrado + tag). A chave de cifra fica fora do banco. | Bytes, mínimo 28 | `\x8f1a...` | Pessoal protegido |
| `key_fingerprint` | Impressão digital (SHA-256 truncado) para identificar a chave sem decifrar. | 16 a 64 hexadecimais minúsculos | `3fa94c1d7be0a812` | Interno |
| `created_at` | Data/hora de criação do registro. | Data/hora com fuso | `2026-11-05 14:30:00-03` | Interno |
| `updated_at` | Data/hora da última alteração (atualizada pelo Prisma e por trigger). | Data/hora com fuso | `2026-11-20 09:12:00-03` | Interno |
| `revoked_at` | Quando a chave foi revogada; NULL se ativa. | Data/hora com fuso ou NULL | `NULL` | Interno |

---

## 4. Resumo

- **20 tabelas**, **190 colunas** documentadas
- Colunas por classe: Público: 37, Interno: 127, Pessoal: 14, Pessoal protegido: 4, Financeiro tokenizado: 8
- **Nenhuma** coluna guarda PAN, CVV, CPF em claro, senha em claro, token de sessão em claro ou áudio do usuário.
