-- CreateExtension
CREATE EXTENSION IF NOT EXISTS "citext";

-- CreateExtension
CREATE EXTENSION IF NOT EXISTS "pgcrypto";

-- CreateEnum
CREATE TYPE "user_role" AS ENUM ('admin', 'student', 'support');

-- CreateEnum
CREATE TYPE "plan_code" AS ENUM ('free', 'premium', 'pro');

-- CreateEnum
CREATE TYPE "subscription_status" AS ENUM ('active', 'past_due', 'canceled', 'expired');

-- CreateEnum
CREATE TYPE "payment_status" AS ENUM ('pending', 'paid', 'failed', 'refunded');

-- CreateEnum
CREATE TYPE "progress_status" AS ENUM ('locked', 'available', 'in_progress', 'completed');

-- CreateEnum
CREATE TYPE "session_status" AS ENUM ('in_progress', 'pending_review', 'reviewed');

-- CreateEnum
CREATE TYPE "review_status" AS ENUM ('active', 'graduated', 'suspended');

-- CreateTable
CREATE TABLE "users" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "full_name" VARCHAR(150) NOT NULL,
    "email" CITEXT NOT NULL,
    "password_hash" VARCHAR(255) NOT NULL,
    "phone" VARCHAR(20),
    "birth_date" DATE,
    "cpf_hash" CHAR(64),
    "cpf_last3" CHAR(3),
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "email_verified_at" TIMESTAMPTZ(3),
    "last_login_at" TIMESTAMPTZ(3),
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "deleted_at" TIMESTAMPTZ(3),

    CONSTRAINT "users_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "addresses" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "user_id" UUID NOT NULL,
    "cep" VARCHAR(10) NOT NULL,
    "street" VARCHAR(200) NOT NULL,
    "number" VARCHAR(20) NOT NULL,
    "complement" VARCHAR(100),
    "neighborhood" VARCHAR(100) NOT NULL,
    "city" VARCHAR(100) NOT NULL,
    "state" VARCHAR(50) NOT NULL,
    "country" CHAR(2) NOT NULL DEFAULT 'BR',
    "is_default" BOOLEAN NOT NULL DEFAULT false,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "addresses_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "roles" (
    "id" SERIAL NOT NULL,
    "code" "user_role" NOT NULL,
    "name" VARCHAR(50) NOT NULL,
    "description" TEXT,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "roles_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "user_roles" (
    "user_id" UUID NOT NULL,
    "role_id" INTEGER NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "user_roles_pkey" PRIMARY KEY ("user_id","role_id")
);

-- CreateTable
CREATE TABLE "refresh_tokens" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "user_id" UUID NOT NULL,
    "token_hash" CHAR(64) NOT NULL,
    "expires_at" TIMESTAMPTZ(3) NOT NULL,
    "revoked_at" TIMESTAMPTZ(3),
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "refresh_tokens_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "plans" (
    "id" SERIAL NOT NULL,
    "code" "plan_code" NOT NULL,
    "name" VARCHAR(50) NOT NULL,
    "price_cents" INTEGER NOT NULL DEFAULT 0,
    "currency" CHAR(3) NOT NULL DEFAULT 'BRL',
    "cycle" VARCHAR(10) NOT NULL DEFAULT 'monthly',
    "flashcard_limit" INTEGER,
    "has_full_content" BOOLEAN NOT NULL DEFAULT false,
    "allows_own_api_key" BOOLEAN NOT NULL DEFAULT false,
    "is_active" BOOLEAN NOT NULL DEFAULT true,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "plans_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "subscriptions" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "user_id" UUID NOT NULL,
    "plan_id" INTEGER NOT NULL,
    "status" "subscription_status" NOT NULL DEFAULT 'active',
    "started_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "ended_at" TIMESTAMPTZ(3),
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "deleted_at" TIMESTAMPTZ(3),

    CONSTRAINT "subscriptions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "payment_methods" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "user_id" UUID NOT NULL,
    "gateway" VARCHAR(30) NOT NULL DEFAULT 'fakepay',
    "gateway_customer_id" VARCHAR(100) NOT NULL,
    "card_token" VARCHAR(100) NOT NULL,
    "brand" VARCHAR(20) NOT NULL,
    "last4" CHAR(4) NOT NULL,
    "exp_month" SMALLINT NOT NULL,
    "exp_year" SMALLINT NOT NULL,
    "is_default" BOOLEAN NOT NULL DEFAULT false,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "payment_methods_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "payments" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "subscription_id" UUID NOT NULL,
    "amount_cents" INTEGER NOT NULL,
    "status" "payment_status" NOT NULL DEFAULT 'pending',
    "paid_at" TIMESTAMPTZ(3),
    "gateway_payment_id" VARCHAR(100) NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "payments_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "categories" (
    "id" SERIAL NOT NULL,
    "name" VARCHAR(100) NOT NULL,
    "slug" VARCHAR(100) NOT NULL,
    "description" TEXT,
    "is_free" BOOLEAN NOT NULL DEFAULT false,
    "order_index" INTEGER NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "categories_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "sections" (
    "id" SERIAL NOT NULL,
    "category_id" INTEGER NOT NULL,
    "name" VARCHAR(150) NOT NULL,
    "description" TEXT,
    "order_index" INTEGER NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "sections_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "audio_contents" (
    "id" SERIAL NOT NULL,
    "section_id" INTEGER NOT NULL,
    "title" VARCHAR(200) NOT NULL,
    "description" TEXT,
    "audio_url" VARCHAR(500) NOT NULL,
    "transcript_text" TEXT,
    "duration_seconds" INTEGER NOT NULL,
    "order_index" INTEGER NOT NULL,
    "source_doc_url" VARCHAR(500),
    "source_version" VARCHAR(50),
    "is_free" BOOLEAN NOT NULL DEFAULT false,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "audio_contents_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "flashcards" (
    "id" SERIAL NOT NULL,
    "audio_content_id" INTEGER NOT NULL,
    "question" TEXT NOT NULL,
    "expected_answer" TEXT NOT NULL,
    "alternative_answers" TEXT[] DEFAULT ARRAY[]::TEXT[],
    "difficulty" SMALLINT NOT NULL DEFAULT 2,
    "order_index" INTEGER NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "flashcards_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "user_progress" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "user_id" UUID NOT NULL,
    "audio_content_id" INTEGER NOT NULL,
    "status" "progress_status" NOT NULL DEFAULT 'locked',
    "completed_at" TIMESTAMPTZ(3),
    "listened_seconds" INTEGER NOT NULL DEFAULT 0,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "user_progress_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "listening_sessions" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "user_id" UUID NOT NULL,
    "audio_content_id" INTEGER NOT NULL,
    "started_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "ended_at" TIMESTAMPTZ(3),
    "seconds_played" INTEGER NOT NULL DEFAULT 0,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "listening_sessions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "flashcard_sessions" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "user_id" UUID NOT NULL,
    "audio_content_id" INTEGER NOT NULL,
    "status" "session_status" NOT NULL DEFAULT 'in_progress',
    "started_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "completed_at" TIMESTAMPTZ(3),
    "reviewed_at" TIMESTAMPTZ(3),
    "ai_model" VARCHAR(100),
    "ai_feedback_batch" JSONB,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "flashcard_sessions_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "flashcard_attempts" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "user_id" UUID NOT NULL,
    "session_id" UUID NOT NULL,
    "flashcard_id" INTEGER NOT NULL,
    "api_key_id" UUID,
    "response_text" TEXT NOT NULL,
    "ai_feedback" JSONB,
    "ai_score" DECIMAL(5,2),
    "ai_model" VARCHAR(100),
    "is_correct" BOOLEAN,
    "attempted_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "flashcard_attempts_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "review_schedules" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "user_id" UUID NOT NULL,
    "flashcard_id" INTEGER NOT NULL,
    "interval_days" SMALLINT NOT NULL DEFAULT 1,
    "ease_factor" DECIMAL(4,2) NOT NULL DEFAULT 2.50,
    "repetitions" INTEGER NOT NULL DEFAULT 0,
    "next_review_at" TIMESTAMPTZ(3) NOT NULL,
    "last_reviewed_at" TIMESTAMPTZ(3),
    "status" "review_status" NOT NULL DEFAULT 'active',
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "review_schedules_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "review_logs" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "user_id" UUID NOT NULL,
    "flashcard_id" INTEGER NOT NULL,
    "reviewed_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "was_correct" BOOLEAN NOT NULL,
    "interval_before" SMALLINT NOT NULL,
    "interval_after" SMALLINT NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,

    CONSTRAINT "review_logs_pkey" PRIMARY KEY ("id")
);

-- CreateTable
CREATE TABLE "user_api_keys" (
    "id" UUID NOT NULL DEFAULT gen_random_uuid(),
    "user_id" UUID NOT NULL,
    "provider" VARCHAR(30) NOT NULL,
    "encrypted_key" BYTEA NOT NULL,
    "key_fingerprint" VARCHAR(64) NOT NULL,
    "created_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "updated_at" TIMESTAMPTZ(3) NOT NULL DEFAULT CURRENT_TIMESTAMP,
    "revoked_at" TIMESTAMPTZ(3),

    CONSTRAINT "user_api_keys_pkey" PRIMARY KEY ("id")
);

-- CreateIndex
CREATE UNIQUE INDEX "users_email_key" ON "users"("email");

-- CreateIndex
CREATE UNIQUE INDEX "users_cpf_hash_key" ON "users"("cpf_hash");

-- CreateIndex
CREATE INDEX "addresses_user_id_idx" ON "addresses"("user_id");

-- CreateIndex
CREATE UNIQUE INDEX "roles_code_key" ON "roles"("code");

-- CreateIndex
CREATE INDEX "user_roles_role_id_idx" ON "user_roles"("role_id");

-- CreateIndex
CREATE UNIQUE INDEX "refresh_tokens_token_hash_key" ON "refresh_tokens"("token_hash");

-- CreateIndex
CREATE INDEX "refresh_tokens_user_id_idx" ON "refresh_tokens"("user_id");

-- CreateIndex
CREATE UNIQUE INDEX "plans_code_key" ON "plans"("code");

-- CreateIndex
CREATE INDEX "subscriptions_user_id_idx" ON "subscriptions"("user_id");

-- CreateIndex
CREATE INDEX "subscriptions_plan_id_idx" ON "subscriptions"("plan_id");

-- CreateIndex
CREATE UNIQUE INDEX "payment_methods_card_token_key" ON "payment_methods"("card_token");

-- CreateIndex
CREATE INDEX "payment_methods_user_id_idx" ON "payment_methods"("user_id");

-- CreateIndex
CREATE UNIQUE INDEX "payments_gateway_payment_id_key" ON "payments"("gateway_payment_id");

-- CreateIndex
CREATE INDEX "payments_subscription_id_idx" ON "payments"("subscription_id");

-- CreateIndex
CREATE INDEX "payments_paid_at_idx" ON "payments"("paid_at");

-- CreateIndex
CREATE UNIQUE INDEX "categories_name_key" ON "categories"("name");

-- CreateIndex
CREATE UNIQUE INDEX "categories_slug_key" ON "categories"("slug");

-- CreateIndex
CREATE UNIQUE INDEX "categories_order_index_key" ON "categories"("order_index");

-- CreateIndex
CREATE UNIQUE INDEX "sections_category_id_order_index_key" ON "sections"("category_id", "order_index");

-- CreateIndex
CREATE UNIQUE INDEX "audio_contents_audio_url_key" ON "audio_contents"("audio_url");

-- CreateIndex
CREATE UNIQUE INDEX "audio_contents_section_id_order_index_key" ON "audio_contents"("section_id", "order_index");

-- CreateIndex
CREATE UNIQUE INDEX "flashcards_audio_content_id_order_index_key" ON "flashcards"("audio_content_id", "order_index");

-- CreateIndex
CREATE INDEX "user_progress_audio_content_id_idx" ON "user_progress"("audio_content_id");

-- CreateIndex
CREATE UNIQUE INDEX "user_progress_user_id_audio_content_id_key" ON "user_progress"("user_id", "audio_content_id");

-- CreateIndex
CREATE INDEX "listening_sessions_user_id_started_at_idx" ON "listening_sessions"("user_id", "started_at");

-- CreateIndex
CREATE INDEX "listening_sessions_audio_content_id_idx" ON "listening_sessions"("audio_content_id");

-- CreateIndex
CREATE INDEX "flashcard_sessions_user_id_audio_content_id_idx" ON "flashcard_sessions"("user_id", "audio_content_id");

-- CreateIndex
CREATE INDEX "flashcard_sessions_audio_content_id_idx" ON "flashcard_sessions"("audio_content_id");

-- CreateIndex
CREATE INDEX "flashcard_attempts_user_id_attempted_at_idx" ON "flashcard_attempts"("user_id", "attempted_at");

-- CreateIndex
CREATE INDEX "flashcard_attempts_flashcard_id_idx" ON "flashcard_attempts"("flashcard_id");

-- CreateIndex
CREATE INDEX "flashcard_attempts_api_key_id_idx" ON "flashcard_attempts"("api_key_id");

-- CreateIndex
CREATE UNIQUE INDEX "flashcard_attempts_session_id_flashcard_id_key" ON "flashcard_attempts"("session_id", "flashcard_id");

-- CreateIndex
CREATE INDEX "review_schedules_user_id_status_next_review_at_idx" ON "review_schedules"("user_id", "status", "next_review_at");

-- CreateIndex
CREATE INDEX "review_schedules_flashcard_id_idx" ON "review_schedules"("flashcard_id");

-- CreateIndex
CREATE UNIQUE INDEX "review_schedules_user_id_flashcard_id_key" ON "review_schedules"("user_id", "flashcard_id");

-- CreateIndex
CREATE INDEX "review_logs_user_id_flashcard_id_idx" ON "review_logs"("user_id", "flashcard_id");

-- CreateIndex
CREATE INDEX "review_logs_flashcard_id_idx" ON "review_logs"("flashcard_id");

-- CreateIndex
CREATE UNIQUE INDEX "user_api_keys_user_id_key_fingerprint_key" ON "user_api_keys"("user_id", "key_fingerprint");

-- AddForeignKey
ALTER TABLE "addresses" ADD CONSTRAINT "addresses_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "user_roles" ADD CONSTRAINT "user_roles_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "user_roles" ADD CONSTRAINT "user_roles_role_id_fkey" FOREIGN KEY ("role_id") REFERENCES "roles"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "refresh_tokens" ADD CONSTRAINT "refresh_tokens_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "subscriptions" ADD CONSTRAINT "subscriptions_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "subscriptions" ADD CONSTRAINT "subscriptions_plan_id_fkey" FOREIGN KEY ("plan_id") REFERENCES "plans"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "payment_methods" ADD CONSTRAINT "payment_methods_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "payments" ADD CONSTRAINT "payments_subscription_id_fkey" FOREIGN KEY ("subscription_id") REFERENCES "subscriptions"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "sections" ADD CONSTRAINT "sections_category_id_fkey" FOREIGN KEY ("category_id") REFERENCES "categories"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "audio_contents" ADD CONSTRAINT "audio_contents_section_id_fkey" FOREIGN KEY ("section_id") REFERENCES "sections"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "flashcards" ADD CONSTRAINT "flashcards_audio_content_id_fkey" FOREIGN KEY ("audio_content_id") REFERENCES "audio_contents"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "user_progress" ADD CONSTRAINT "user_progress_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "user_progress" ADD CONSTRAINT "user_progress_audio_content_id_fkey" FOREIGN KEY ("audio_content_id") REFERENCES "audio_contents"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "listening_sessions" ADD CONSTRAINT "listening_sessions_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "listening_sessions" ADD CONSTRAINT "listening_sessions_audio_content_id_fkey" FOREIGN KEY ("audio_content_id") REFERENCES "audio_contents"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "flashcard_sessions" ADD CONSTRAINT "flashcard_sessions_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "flashcard_sessions" ADD CONSTRAINT "flashcard_sessions_audio_content_id_fkey" FOREIGN KEY ("audio_content_id") REFERENCES "audio_contents"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "flashcard_attempts" ADD CONSTRAINT "flashcard_attempts_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "flashcard_attempts" ADD CONSTRAINT "flashcard_attempts_session_id_fkey" FOREIGN KEY ("session_id") REFERENCES "flashcard_sessions"("id") ON DELETE CASCADE ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "flashcard_attempts" ADD CONSTRAINT "flashcard_attempts_flashcard_id_fkey" FOREIGN KEY ("flashcard_id") REFERENCES "flashcards"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "flashcard_attempts" ADD CONSTRAINT "flashcard_attempts_api_key_id_fkey" FOREIGN KEY ("api_key_id") REFERENCES "user_api_keys"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "review_schedules" ADD CONSTRAINT "review_schedules_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "review_schedules" ADD CONSTRAINT "review_schedules_flashcard_id_fkey" FOREIGN KEY ("flashcard_id") REFERENCES "flashcards"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "review_logs" ADD CONSTRAINT "review_logs_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "review_logs" ADD CONSTRAINT "review_logs_flashcard_id_fkey" FOREIGN KEY ("flashcard_id") REFERENCES "flashcards"("id") ON DELETE RESTRICT ON UPDATE CASCADE;

-- AddForeignKey
ALTER TABLE "user_api_keys" ADD CONSTRAINT "user_api_keys_user_id_fkey" FOREIGN KEY ("user_id") REFERENCES "users"("id") ON DELETE RESTRICT ON UPDATE CASCADE;
-- >>> INICIO OBJETOS MANUAIS
-- =============================================================================
-- OBJETOS QUE O PRISMA NÃO GERA
-- Este bloco (até a marca FIM OBJETOS MANUAIS) é acrescentado ao final do
-- migration.sql gerado por `prisma migrate dev --create-only` (ver README/Etapa 4).
-- O motor do Prisma 5.17 ignora CHECKs, índices parciais, triggers e comentários
-- ao calcular migrations, então estes objetos não geram 'drift'.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- M1. Regras CHECK (domínios e regras de negócio)
-- -----------------------------------------------------------------------------

-- users
-- Nome com pelo menos 3 caracteres úteis.
ALTER TABLE users ADD CONSTRAINT ck_users_full_name CHECK (char_length(btrim(full_name)) >= 3);
-- E-mail em formato válido.
ALTER TABLE users ADD CONSTRAINT ck_users_email_format CHECK (email ~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$');
-- Telefone só com dígitos (e + opcional).
ALTER TABLE users ADD CONSTRAINT ck_users_phone_format CHECK (phone IS NULL OR phone ~ '^\+?[0-9]{10,15}$');
-- Data de nascimento plausível.
ALTER TABLE users ADD CONSTRAINT ck_users_birth_date CHECK (birth_date IS NULL OR birth_date >= DATE '1900-01-01');
-- Hash do CPF com 64 hexadecimais.
ALTER TABLE users ADD CONSTRAINT ck_users_cpf_hash_format CHECK (cpf_hash IS NULL OR cpf_hash ~ '^[0-9a-f]{64}$');
-- Últimos 3 dígitos numéricos.
ALTER TABLE users ADD CONSTRAINT ck_users_cpf_last3_format CHECK (cpf_last3 IS NULL OR cpf_last3 ~ '^[0-9]{3}$');
-- CPF informado tem hash e últimos dígitos juntos, ou nenhum dos dois.
ALTER TABLE users ADD CONSTRAINT ck_users_cpf_pair CHECK ((cpf_hash IS NULL) = (cpf_last3 IS NULL));

-- addresses
-- País com 2 letras maiúsculas.
ALTER TABLE addresses ADD CONSTRAINT ck_addresses_country_format CHECK (country ~ '^[A-Z]{2}$');
-- No Brasil, CEP com 8 dígitos.
ALTER TABLE addresses ADD CONSTRAINT ck_addresses_cep_br CHECK (country <> 'BR' OR cep ~ '^[0-9]{8}$');
-- No Brasil, UF com 2 letras.
ALTER TABLE addresses ADD CONSTRAINT ck_addresses_state_br CHECK (country <> 'BR' OR state ~ '^[A-Z]{2}$');

-- refresh_tokens
-- Hash com 64 hexadecimais.
ALTER TABLE refresh_tokens ADD CONSTRAINT ck_refresh_tokens_hash_format CHECK (token_hash ~ '^[0-9a-f]{64}$');
-- Expiração posterior à emissão.
ALTER TABLE refresh_tokens ADD CONSTRAINT ck_refresh_tokens_expiry CHECK (expires_at > created_at);

-- plans
-- Preço não negativo.
ALTER TABLE plans ADD CONSTRAINT ck_plans_price CHECK (price_cents >= 0);
-- Moeda com 3 letras.
ALTER TABLE plans ADD CONSTRAINT ck_plans_currency_format CHECK (currency ~ '^[A-Z]{3}$');
-- Ciclo mensal ou anual.
ALTER TABLE plans ADD CONSTRAINT ck_plans_cycle CHECK (cycle IN ('monthly', 'yearly'));
-- Limite positivo quando definido.
ALTER TABLE plans ADD CONSTRAINT ck_plans_limit_positive CHECK (flashcard_limit IS NULL OR flashcard_limit > 0);
-- Só é ilimitado o plano com API key própria (Pro).
ALTER TABLE plans ADD CONSTRAINT ck_plans_unlimited_requires_own_key CHECK (flashcard_limit IS NOT NULL OR allows_own_api_key);

-- subscriptions
-- Fim não anterior ao início.
ALTER TABLE subscriptions ADD CONSTRAINT ck_subscriptions_period CHECK (ended_at IS NULL OR ended_at >= started_at);
-- Vigentes (active/past_due) não têm fim; encerradas (canceled/expired) têm.
ALTER TABLE subscriptions ADD CONSTRAINT ck_subscriptions_status_end CHECK ((status IN ('active', 'past_due')) = (ended_at IS NULL));

-- payment_methods
-- Bloqueia gravação acidental de número de cartão (PAN) no lugar do token.
ALTER TABLE payment_methods ADD CONSTRAINT ck_payment_methods_token_not_pan CHECK (card_token !~ '^[0-9 -]{12,23}$');
-- Bandeiras aceitas.
ALTER TABLE payment_methods ADD CONSTRAINT ck_payment_methods_brand CHECK (brand IN ('visa', 'mastercard', 'amex', 'elo', 'hipercard', 'diners'));
-- Últimos 4 dígitos numéricos.
ALTER TABLE payment_methods ADD CONSTRAINT ck_payment_methods_last4 CHECK (last4 ~ '^[0-9]{4}$');
-- Mês válido.
ALTER TABLE payment_methods ADD CONSTRAINT ck_payment_methods_exp_month CHECK (exp_month BETWEEN 1 AND 12);
-- Ano com 4 dígitos.
ALTER TABLE payment_methods ADD CONSTRAINT ck_payment_methods_exp_year CHECK (exp_year BETWEEN 2000 AND 2100);

-- payments
-- Valor positivo.
ALTER TABLE payments ADD CONSTRAINT ck_payments_amount CHECK (amount_cents > 0);
-- Pago/estornado tem data de pagamento; pendente/falho não tem.
ALTER TABLE payments ADD CONSTRAINT ck_payments_paid_at CHECK ((status IN ('paid', 'refunded')) = (paid_at IS NOT NULL));

-- categories
-- Slug só com minúsculas, dígitos e hífens.
ALTER TABLE categories ADD CONSTRAINT ck_categories_slug_format CHECK (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$');
-- Ordem começa em 1.
ALTER TABLE categories ADD CONSTRAINT ck_categories_order_index CHECK (order_index >= 1);

-- sections
-- Ordem começa em 1.
ALTER TABLE sections ADD CONSTRAINT ck_sections_order_index CHECK (order_index >= 1);

-- audio_contents
-- URL do áudio com HTTPS.
ALTER TABLE audio_contents ADD CONSTRAINT ck_audio_contents_url CHECK (audio_url ~ '^https://');
-- URL da fonte com HTTPS.
ALTER TABLE audio_contents ADD CONSTRAINT ck_audio_contents_source_url CHECK (source_doc_url IS NULL OR source_doc_url ~ '^https://');
-- Duração positiva.
ALTER TABLE audio_contents ADD CONSTRAINT ck_audio_contents_duration CHECK (duration_seconds > 0);
-- Ordem começa em 1.
ALTER TABLE audio_contents ADD CONSTRAINT ck_audio_contents_order_index CHECK (order_index >= 1);

-- flashcards
-- Pergunta não vazia.
ALTER TABLE flashcards ADD CONSTRAINT ck_flashcards_question CHECK (char_length(btrim(question)) > 0);
-- Resposta de referência não vazia.
ALTER TABLE flashcards ADD CONSTRAINT ck_flashcards_expected_answer CHECK (char_length(btrim(expected_answer)) > 0);
-- Dificuldade de 1 a 3.
ALTER TABLE flashcards ADD CONSTRAINT ck_flashcards_difficulty CHECK (difficulty BETWEEN 1 AND 3);
-- Ordem começa em 1.
ALTER TABLE flashcards ADD CONSTRAINT ck_flashcards_order_index CHECK (order_index >= 1);

-- user_progress
-- Segundos não negativos.
ALTER TABLE user_progress ADD CONSTRAINT ck_user_progress_listened CHECK (listened_seconds >= 0);
-- Concluído tem data de conclusão; demais status não têm.
ALTER TABLE user_progress ADD CONSTRAINT ck_user_progress_completed CHECK ((status = 'completed') = (completed_at IS NOT NULL));

-- listening_sessions
-- Fim não anterior ao início.
ALTER TABLE listening_sessions ADD CONSTRAINT ck_listening_sessions_period CHECK (ended_at IS NULL OR ended_at >= started_at);
-- Segundos não negativos.
ALTER TABLE listening_sessions ADD CONSTRAINT ck_listening_sessions_seconds CHECK (seconds_played >= 0);

-- flashcard_sessions
-- Datas coerentes com a etapa: respondendo → aguardando IA → corrigido (com modelo informado).
ALTER TABLE flashcard_sessions ADD CONSTRAINT ck_flashcard_sessions_lifecycle CHECK ((status = 'in_progress' AND completed_at IS NULL AND reviewed_at IS NULL) OR (status = 'pending_review' AND completed_at IS NOT NULL AND reviewed_at IS NULL) OR (status = 'reviewed' AND completed_at IS NOT NULL AND reviewed_at IS NOT NULL AND ai_model IS NOT NULL));
-- Conclusão não anterior ao início.
ALTER TABLE flashcard_sessions ADD CONSTRAINT ck_flashcard_sessions_completed_order CHECK (completed_at IS NULL OR completed_at >= started_at);
-- Correção não anterior à conclusão.
ALTER TABLE flashcard_sessions ADD CONSTRAINT ck_flashcard_sessions_reviewed_order CHECK (reviewed_at IS NULL OR reviewed_at >= completed_at);

-- flashcard_attempts
-- Resposta não vazia, até 2000 caracteres.
ALTER TABLE flashcard_attempts ADD CONSTRAINT ck_flashcard_attempts_response CHECK (char_length(btrim(response_text)) BETWEEN 1 AND 2000);
-- Nota de 0 a 100.
ALTER TABLE flashcard_attempts ADD CONSTRAINT ck_flashcard_attempts_score CHECK (ai_score IS NULL OR ai_score BETWEEN 0 AND 100);
-- Nota e resultado são preenchidos juntos na correção.
ALTER TABLE flashcard_attempts ADD CONSTRAINT ck_flashcard_attempts_review_pair CHECK ((ai_score IS NULL) = (is_correct IS NULL));

-- review_schedules
-- Intervalo dentro do conjunto fixo.
ALTER TABLE review_schedules ADD CONSTRAINT ck_review_schedules_interval CHECK (interval_days IN (1, 3, 7, 14, 21, 30));
-- Fator positivo.
ALTER TABLE review_schedules ADD CONSTRAINT ck_review_schedules_ease CHECK (ease_factor > 0);
-- Repetições não negativas.
ALTER TABLE review_schedules ADD CONSTRAINT ck_review_schedules_repetitions CHECK (repetitions >= 0);
-- Só gradua quem chegou ao intervalo de 30 dias.
ALTER TABLE review_schedules ADD CONSTRAINT ck_review_schedules_graduated CHECK (status <> 'graduated' OR interval_days = 30);

-- review_logs
-- Intervalo anterior dentro do conjunto fixo.
ALTER TABLE review_logs ADD CONSTRAINT ck_review_logs_interval_before CHECK (interval_before IN (1, 3, 7, 14, 21, 30));
-- Intervalo posterior dentro do conjunto fixo.
ALTER TABLE review_logs ADD CONSTRAINT ck_review_logs_interval_after CHECK (interval_after IN (1, 3, 7, 14, 21, 30));
-- Errou → volta para 1 dia.
ALTER TABLE review_logs ADD CONSTRAINT ck_review_logs_wrong_resets CHECK (was_correct OR interval_after = 1);

-- user_api_keys
-- Nome do provedor normalizado.
ALTER TABLE user_api_keys ADD CONSTRAINT ck_user_api_keys_provider CHECK (provider ~ '^[a-z0-9_-]+$');
-- Tamanho mínimo de nonce (12) + tag (16) do AES-GCM.
ALTER TABLE user_api_keys ADD CONSTRAINT ck_user_api_keys_encrypted_len CHECK (octet_length(encrypted_key) >= 28);
-- Fingerprint em hexadecimal.
ALTER TABLE user_api_keys ADD CONSTRAINT ck_user_api_keys_fingerprint CHECK (key_fingerprint ~ '^[0-9a-f]{16,64}$');

-- -----------------------------------------------------------------------------
-- M2. Índices UNIQUE parciais (unicidade condicional)
-- -----------------------------------------------------------------------------

-- No máximo um endereço principal por usuário.
CREATE UNIQUE INDEX uq_addresses_one_default_per_user ON addresses (user_id) WHERE is_default;

-- No máximo uma assinatura vigente por usuário.
CREATE UNIQUE INDEX uq_subscriptions_one_current_per_user ON subscriptions (user_id) WHERE ended_at IS NULL AND deleted_at IS NULL;

-- No máximo um cartão principal por usuário.
CREATE UNIQUE INDEX uq_payment_methods_one_default_per_user ON payment_methods (user_id) WHERE is_default;

-- No máximo uma chave ativa por provedor para cada usuário.
CREATE UNIQUE INDEX uq_user_api_keys_one_active_per_provider ON user_api_keys (user_id, provider) WHERE revoked_at IS NULL;

-- -----------------------------------------------------------------------------
-- M3. Trigger de auditoria: mantém updated_at correto em qualquer UPDATE,
--     inclusive os feitos por SQL puro (o @updatedAt do Prisma só age via cliente).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_set_updated_at() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    NEW.updated_at := CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_users_updated_at BEFORE UPDATE ON users FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_addresses_updated_at BEFORE UPDATE ON addresses FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_roles_updated_at BEFORE UPDATE ON roles FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_user_roles_updated_at BEFORE UPDATE ON user_roles FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_refresh_tokens_updated_at BEFORE UPDATE ON refresh_tokens FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_plans_updated_at BEFORE UPDATE ON plans FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_subscriptions_updated_at BEFORE UPDATE ON subscriptions FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_payment_methods_updated_at BEFORE UPDATE ON payment_methods FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_payments_updated_at BEFORE UPDATE ON payments FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_categories_updated_at BEFORE UPDATE ON categories FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_sections_updated_at BEFORE UPDATE ON sections FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_audio_contents_updated_at BEFORE UPDATE ON audio_contents FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_flashcards_updated_at BEFORE UPDATE ON flashcards FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_user_progress_updated_at BEFORE UPDATE ON user_progress FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_listening_sessions_updated_at BEFORE UPDATE ON listening_sessions FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_flashcard_sessions_updated_at BEFORE UPDATE ON flashcard_sessions FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_flashcard_attempts_updated_at BEFORE UPDATE ON flashcard_attempts FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_review_schedules_updated_at BEFORE UPDATE ON review_schedules FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_review_logs_updated_at BEFORE UPDATE ON review_logs FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_user_api_keys_updated_at BEFORE UPDATE ON user_api_keys FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- -----------------------------------------------------------------------------
-- M4. Documentação no catálogo do banco (aparece no Adminer e no \d+ do psql)
-- -----------------------------------------------------------------------------
COMMENT ON FUNCTION fn_set_updated_at() IS 'Trigger de auditoria: grava CURRENT_TIMESTAMP em updated_at a cada UPDATE.';
COMMENT ON TYPE user_role IS 'Papéis de acesso ao sistema.';
COMMENT ON TYPE plan_code IS 'Códigos dos planos comerciais.';
COMMENT ON TYPE subscription_status IS 'Situação da assinatura.';
COMMENT ON TYPE payment_status IS 'Situação do pagamento no gateway.';
COMMENT ON TYPE progress_status IS 'Situação de um áudio para um usuário.';
COMMENT ON TYPE session_status IS 'Etapa da sessão de respostas (correção em lote pela IA).';
COMMENT ON TYPE review_status IS 'Situação do agendamento de revisão espaçada.';

COMMENT ON TABLE users IS 'Pessoa cadastrada no app (aluno, suporte ou administrador).';
COMMENT ON COLUMN users.id IS 'Identificador único do registro.';
COMMENT ON COLUMN users.full_name IS 'Nome completo do usuário.';
COMMENT ON COLUMN users.email IS 'E-mail de login; comparação sem distinção de maiúsculas.';
COMMENT ON COLUMN users.password_hash IS 'Hash da senha (bcrypt/argon2). A senha nunca é guardada.';
COMMENT ON COLUMN users.phone IS 'Telefone com DDI e DDD, só dígitos (opcional).';
COMMENT ON COLUMN users.birth_date IS 'Data de nascimento (opcional).';
COMMENT ON COLUMN users.cpf_hash IS 'HMAC-SHA256 do CPF em hexadecimal (opcional). O CPF nunca é guardado em claro.';
COMMENT ON COLUMN users.cpf_last3 IS 'Três últimos dígitos do CPF, para conferência visual.';
COMMENT ON COLUMN users.is_active IS 'Conta ativa (true) ou desativada (false).';
COMMENT ON COLUMN users.email_verified_at IS 'Quando o e-mail foi confirmado; NULL se ainda não.';
COMMENT ON COLUMN users.last_login_at IS 'Data/hora do último login.';
COMMENT ON COLUMN users.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN users.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';
COMMENT ON COLUMN users.deleted_at IS 'Soft delete: quando o usuário foi excluído logicamente; NULL se ativo.';

COMMENT ON TABLE addresses IS 'Endereços do usuário (1:N), com no máximo um principal.';
COMMENT ON COLUMN addresses.id IS 'Identificador único do registro.';
COMMENT ON COLUMN addresses.user_id IS 'Usuário dono do endereço.';
COMMENT ON COLUMN addresses.cep IS 'CEP (só dígitos) ou código postal estrangeiro.';
COMMENT ON COLUMN addresses.street IS 'Logradouro.';
COMMENT ON COLUMN addresses.number IS 'Número (aceita s/n).';
COMMENT ON COLUMN addresses.complement IS 'Complemento (opcional).';
COMMENT ON COLUMN addresses.neighborhood IS 'Bairro.';
COMMENT ON COLUMN addresses.city IS 'Cidade.';
COMMENT ON COLUMN addresses.state IS 'UF (Brasil) ou estado/província.';
COMMENT ON COLUMN addresses.country IS 'País no padrão ISO-3166 alfa-2.';
COMMENT ON COLUMN addresses.is_default IS 'Indica o endereço principal do usuário.';
COMMENT ON COLUMN addresses.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN addresses.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE roles IS 'Catálogo de papéis de acesso (admin, student, support).';
COMMENT ON COLUMN roles.id IS 'Identificador numérico do papel.';
COMMENT ON COLUMN roles.code IS 'Código do papel (enum).';
COMMENT ON COLUMN roles.name IS 'Nome de exibição do papel.';
COMMENT ON COLUMN roles.description IS 'Descrição das permissões do papel.';
COMMENT ON COLUMN roles.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN roles.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE user_roles IS 'Tabela associativa N:N entre usuários e papéis.';
COMMENT ON COLUMN user_roles.user_id IS 'Usuário que recebe o papel.';
COMMENT ON COLUMN user_roles.role_id IS 'Papel atribuído.';
COMMENT ON COLUMN user_roles.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN user_roles.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE refresh_tokens IS 'Tokens de renovação de sessão; guarda-se apenas o hash.';
COMMENT ON COLUMN refresh_tokens.id IS 'Identificador único do registro.';
COMMENT ON COLUMN refresh_tokens.user_id IS 'Usuário dono da sessão.';
COMMENT ON COLUMN refresh_tokens.token_hash IS 'SHA-256 do refresh token em hexadecimal.';
COMMENT ON COLUMN refresh_tokens.expires_at IS 'Data/hora de expiração do token.';
COMMENT ON COLUMN refresh_tokens.revoked_at IS 'Quando o token foi revogado (logout); NULL se válido.';
COMMENT ON COLUMN refresh_tokens.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN refresh_tokens.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE plans IS 'Catálogo de planos comerciais (Free, Premium, Pro).';
COMMENT ON COLUMN plans.id IS 'Identificador numérico do plano.';
COMMENT ON COLUMN plans.code IS 'Código do plano (enum).';
COMMENT ON COLUMN plans.name IS 'Nome comercial do plano.';
COMMENT ON COLUMN plans.price_cents IS 'Preço por ciclo, em centavos.';
COMMENT ON COLUMN plans.currency IS 'Moeda no padrão ISO-4217.';
COMMENT ON COLUMN plans.cycle IS 'Ciclo de cobrança.';
COMMENT ON COLUMN plans.flashcard_limit IS 'Tentativas de flashcard por mês; NULL = ilimitado.';
COMMENT ON COLUMN plans.has_full_content IS 'Acesso a todas as categorias (true) ou só às gratuitas.';
COMMENT ON COLUMN plans.allows_own_api_key IS 'Permite cadastrar API key própria de IA.';
COMMENT ON COLUMN plans.is_active IS 'Plano disponível para venda.';
COMMENT ON COLUMN plans.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN plans.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE subscriptions IS 'Histórico de assinaturas; troca de plano = novo registro + ended_at no anterior.';
COMMENT ON COLUMN subscriptions.id IS 'Identificador único do registro.';
COMMENT ON COLUMN subscriptions.user_id IS 'Usuário assinante.';
COMMENT ON COLUMN subscriptions.plan_id IS 'Plano contratado.';
COMMENT ON COLUMN subscriptions.status IS 'Situação da assinatura (enum).';
COMMENT ON COLUMN subscriptions.started_at IS 'Início da vigência.';
COMMENT ON COLUMN subscriptions.ended_at IS 'Fim da vigência; NULL enquanto vigente.';
COMMENT ON COLUMN subscriptions.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN subscriptions.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';
COMMENT ON COLUMN subscriptions.deleted_at IS 'Soft delete: quando a assinatura foi excluído logicamente; NULL se ativo.';

COMMENT ON TABLE payment_methods IS 'Cartões tokenizados pelo gateway (stub). Sem PAN e sem CVV.';
COMMENT ON COLUMN payment_methods.id IS 'Identificador único do registro.';
COMMENT ON COLUMN payment_methods.user_id IS 'Titular do meio de pagamento.';
COMMENT ON COLUMN payment_methods.gateway IS 'Gateway que emitiu o token (stub no projeto).';
COMMENT ON COLUMN payment_methods.gateway_customer_id IS 'Identificador do cliente no gateway.';
COMMENT ON COLUMN payment_methods.card_token IS 'Token do cartão emitido pelo gateway; substitui o número do cartão.';
COMMENT ON COLUMN payment_methods.brand IS 'Bandeira do cartão.';
COMMENT ON COLUMN payment_methods.last4 IS 'Quatro últimos dígitos do cartão.';
COMMENT ON COLUMN payment_methods.exp_month IS 'Mês de validade.';
COMMENT ON COLUMN payment_methods.exp_year IS 'Ano de validade (4 dígitos).';
COMMENT ON COLUMN payment_methods.is_default IS 'Meio de pagamento principal do usuário.';
COMMENT ON COLUMN payment_methods.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN payment_methods.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE payments IS 'Cobranças de uma assinatura paga.';
COMMENT ON COLUMN payments.id IS 'Identificador único do registro.';
COMMENT ON COLUMN payments.subscription_id IS 'Assinatura cobrada.';
COMMENT ON COLUMN payments.amount_cents IS 'Valor cobrado, em centavos.';
COMMENT ON COLUMN payments.status IS 'Situação do pagamento (enum).';
COMMENT ON COLUMN payments.paid_at IS 'Confirmação do pagamento; NULL se não pago.';
COMMENT ON COLUMN payments.gateway_payment_id IS 'Identificador da transação no gateway.';
COMMENT ON COLUMN payments.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN payments.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE categories IS 'As 9 trilhas de estudo do catálogo.';
COMMENT ON COLUMN categories.id IS 'Identificador numérico da categoria.';
COMMENT ON COLUMN categories.name IS 'Nome exibido da categoria.';
COMMENT ON COLUMN categories.slug IS 'Identificador amigável para URLs.';
COMMENT ON COLUMN categories.description IS 'Descrição da trilha.';
COMMENT ON COLUMN categories.is_free IS 'Liberada no plano Free (3 categorias).';
COMMENT ON COLUMN categories.order_index IS 'Posição de exibição no app.';
COMMENT ON COLUMN categories.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN categories.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE sections IS 'Módulos dentro de uma categoria.';
COMMENT ON COLUMN sections.id IS 'Identificador numérico da seção.';
COMMENT ON COLUMN sections.category_id IS 'Categoria a que a seção pertence.';
COMMENT ON COLUMN sections.name IS 'Nome exibido da seção.';
COMMENT ON COLUMN sections.description IS 'Descrição da seção.';
COMMENT ON COLUMN sections.order_index IS 'Posição dentro da categoria.';
COMMENT ON COLUMN sections.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN sections.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE audio_contents IS 'Episódios de áudio; unidade de progresso do aluno.';
COMMENT ON COLUMN audio_contents.id IS 'Identificador numérico do áudio.';
COMMENT ON COLUMN audio_contents.section_id IS 'Seção a que o áudio pertence.';
COMMENT ON COLUMN audio_contents.title IS 'Título do episódio.';
COMMENT ON COLUMN audio_contents.description IS 'Resumo do conteúdo.';
COMMENT ON COLUMN audio_contents.audio_url IS 'URL do arquivo de áudio na CDN.';
COMMENT ON COLUMN audio_contents.transcript_text IS 'Transcrição do áudio (acessibilidade e geração de flashcards).';
COMMENT ON COLUMN audio_contents.duration_seconds IS 'Duração do áudio em segundos.';
COMMENT ON COLUMN audio_contents.order_index IS 'Posição dentro da seção (define a sequência de desbloqueio).';
COMMENT ON COLUMN audio_contents.source_doc_url IS 'Documentação oficial usada como fonte.';
COMMENT ON COLUMN audio_contents.source_version IS 'Versão da documentação de origem.';
COMMENT ON COLUMN audio_contents.is_free IS 'Áudio de amostra liberado no Free mesmo em categoria paga.';
COMMENT ON COLUMN audio_contents.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN audio_contents.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE flashcards IS 'Perguntas geradas a partir de um áudio.';
COMMENT ON COLUMN flashcards.id IS 'Identificador numérico do flashcard.';
COMMENT ON COLUMN flashcards.audio_content_id IS 'Áudio que originou o flashcard.';
COMMENT ON COLUMN flashcards.question IS 'Pergunta exibida ao aluno.';
COMMENT ON COLUMN flashcards.expected_answer IS 'Resposta de referência para a correção da IA.';
COMMENT ON COLUMN flashcards.alternative_answers IS 'Outras formulações aceitas como corretas.';
COMMENT ON COLUMN flashcards.difficulty IS 'Dificuldade do card.';
COMMENT ON COLUMN flashcards.order_index IS 'Posição do card dentro do áudio.';
COMMENT ON COLUMN flashcards.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN flashcards.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE user_progress IS 'Situação de cada áudio para cada usuário (desbloqueio sequencial e conclusão).';
COMMENT ON COLUMN user_progress.id IS 'Identificador único do registro.';
COMMENT ON COLUMN user_progress.user_id IS 'Usuário.';
COMMENT ON COLUMN user_progress.audio_content_id IS 'Áudio acompanhado.';
COMMENT ON COLUMN user_progress.status IS 'Situação do áudio para o usuário (enum).';
COMMENT ON COLUMN user_progress.completed_at IS 'Data/hora da PRIMEIRA conclusão; reouvidas não alteram.';
COMMENT ON COLUMN user_progress.listened_seconds IS 'Maior posição já alcançada no áudio, em segundos.';
COMMENT ON COLUMN user_progress.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN user_progress.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE listening_sessions IS 'Cada reprodução de um áudio (inclusive reouvidas).';
COMMENT ON COLUMN listening_sessions.id IS 'Identificador único do registro.';
COMMENT ON COLUMN listening_sessions.user_id IS 'Usuário que ouviu.';
COMMENT ON COLUMN listening_sessions.audio_content_id IS 'Áudio reproduzido.';
COMMENT ON COLUMN listening_sessions.started_at IS 'Início da reprodução.';
COMMENT ON COLUMN listening_sessions.ended_at IS 'Fim da reprodução; NULL se interrompida sem registro.';
COMMENT ON COLUMN listening_sessions.seconds_played IS 'Segundos efetivamente tocados nesta sessão.';
COMMENT ON COLUMN listening_sessions.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN listening_sessions.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE flashcard_sessions IS 'Rodada de respostas a todos os flashcards de um áudio, corrigida em lote pela IA.';
COMMENT ON COLUMN flashcard_sessions.id IS 'Identificador único do registro.';
COMMENT ON COLUMN flashcard_sessions.user_id IS 'Usuário que respondeu.';
COMMENT ON COLUMN flashcard_sessions.audio_content_id IS 'Áudio cujos flashcards foram respondidos.';
COMMENT ON COLUMN flashcard_sessions.status IS 'Etapa da sessão (enum).';
COMMENT ON COLUMN flashcard_sessions.started_at IS 'Início das respostas.';
COMMENT ON COLUMN flashcard_sessions.completed_at IS 'Quando o usuário respondeu todos os cards.';
COMMENT ON COLUMN flashcard_sessions.reviewed_at IS 'Quando a IA terminou a correção do lote.';
COMMENT ON COLUMN flashcard_sessions.ai_model IS 'Modelo de IA que corrigiu o lote.';
COMMENT ON COLUMN flashcard_sessions.ai_feedback_batch IS 'Feedback geral do lote (resumo, pontos fortes, a revisar).';
COMMENT ON COLUMN flashcard_sessions.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN flashcard_sessions.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE flashcard_attempts IS 'Resposta de texto a um flashcard dentro de uma sessão; cada registro consome 1 crédito.';
COMMENT ON COLUMN flashcard_attempts.id IS 'Identificador único do registro.';
COMMENT ON COLUMN flashcard_attempts.user_id IS 'Usuário que respondeu (repetido da sessão para contar créditos sem JOIN).';
COMMENT ON COLUMN flashcard_attempts.session_id IS 'Sessão de respostas a que a tentativa pertence.';
COMMENT ON COLUMN flashcard_attempts.flashcard_id IS 'Flashcard respondido.';
COMMENT ON COLUMN flashcard_attempts.api_key_id IS 'Chave própria usada na correção (Pro); NULL = chave da plataforma.';
COMMENT ON COLUMN flashcard_attempts.response_text IS 'Resposta digitada pelo aluno. Áudio do usuário nunca é armazenado.';
COMMENT ON COLUMN flashcard_attempts.ai_feedback IS 'Feedback da IA para este card; NULL até a correção.';
COMMENT ON COLUMN flashcard_attempts.ai_score IS 'Nota atribuída pela IA; NULL até a correção.';
COMMENT ON COLUMN flashcard_attempts.ai_model IS 'Modelo de IA que corrigiu.';
COMMENT ON COLUMN flashcard_attempts.is_correct IS 'Resultado da correção; NULL até a IA corrigir.';
COMMENT ON COLUMN flashcard_attempts.attempted_at IS 'Momento da resposta; base da contagem mensal de créditos.';
COMMENT ON COLUMN flashcard_attempts.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN flashcard_attempts.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE review_schedules IS 'Próxima revisão espaçada de cada flashcard para cada usuário.';
COMMENT ON COLUMN review_schedules.id IS 'Identificador único do registro.';
COMMENT ON COLUMN review_schedules.user_id IS 'Usuário.';
COMMENT ON COLUMN review_schedules.flashcard_id IS 'Flashcard agendado.';
COMMENT ON COLUMN review_schedules.interval_days IS 'Intervalo atual em dias.';
COMMENT ON COLUMN review_schedules.ease_factor IS 'Fator de facilidade; fixo em 2.50, informativo (reservado para SM-2).';
COMMENT ON COLUMN review_schedules.repetitions IS 'Acertos consecutivos na revisão.';
COMMENT ON COLUMN review_schedules.next_review_at IS 'Data/hora da próxima revisão.';
COMMENT ON COLUMN review_schedules.last_reviewed_at IS 'Data/hora da última revisão; NULL se nunca revisado.';
COMMENT ON COLUMN review_schedules.status IS 'Situação do agendamento (enum).';
COMMENT ON COLUMN review_schedules.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN review_schedules.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE review_logs IS 'Histórico imutável de cada revisão espaçada realizada.';
COMMENT ON COLUMN review_logs.id IS 'Identificador único do registro.';
COMMENT ON COLUMN review_logs.user_id IS 'Usuário que revisou.';
COMMENT ON COLUMN review_logs.flashcard_id IS 'Flashcard revisado.';
COMMENT ON COLUMN review_logs.reviewed_at IS 'Momento da revisão.';
COMMENT ON COLUMN review_logs.was_correct IS 'Acertou (true) ou errou (false) na revisão.';
COMMENT ON COLUMN review_logs.interval_before IS 'Intervalo antes da revisão, em dias.';
COMMENT ON COLUMN review_logs.interval_after IS 'Intervalo depois da revisão, em dias.';
COMMENT ON COLUMN review_logs.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN review_logs.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE user_api_keys IS 'API keys de IA de usuários Pro, cifradas; revogadas, nunca apagadas.';
COMMENT ON COLUMN user_api_keys.id IS 'Identificador único do registro.';
COMMENT ON COLUMN user_api_keys.user_id IS 'Usuário Pro dono da chave.';
COMMENT ON COLUMN user_api_keys.provider IS 'Provedor de IA da chave.';
COMMENT ON COLUMN user_api_keys.encrypted_key IS 'Chave cifrada com AES-GCM (nonce + texto cifrado + tag). A chave de cifra fica fora do banco.';
COMMENT ON COLUMN user_api_keys.key_fingerprint IS 'Impressão digital (SHA-256 truncado) para identificar a chave sem decifrar.';
COMMENT ON COLUMN user_api_keys.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN user_api_keys.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';
COMMENT ON COLUMN user_api_keys.revoked_at IS 'Quando a chave foi revogada; NULL se ativa.';

-- <<< FIM OBJETOS MANUAIS
-- =============================================================================
-- 04_views.sql — Views do banco AudioPython
-- -----------------------------------------------------------------------------
-- v_user_daily_activity: base da aba "Calendário" do app e da query Q8.
-- Uma linha por (usuário, dia) em que houve QUALQUER atividade:
--   - áudios concluídos pela primeira vez   (user_progress.completed_at)
--   - flashcards respondidos e acertos      (flashcard_attempts)
--   - minutos ouvidos, incluindo reouvidas  (listening_sessions)
--
-- O dia é calculado SEMPRE no fuso America/Sao_Paulo (AT TIME ZONE), para o
-- resultado não depender do fuso da conexão (psql, Prisma ou Adminer).
--
-- Este arquivo é acrescentado ao final do migration.sql (Etapa 4) e também
-- pode ser executado sozinho depois do 01_ddl.sql:
--   docker compose exec postgres psql -U audiopython -d <banco> -v ON_ERROR_STOP=1 -f /sql/04_views.sql
-- =============================================================================

CREATE OR REPLACE VIEW v_user_daily_activity AS
WITH
-- Minutos ouvidos por usuário e dia (todas as sessões de escuta, inclusive reouvidas)
listening AS (
    SELECT
        ls.user_id,
        (ls.started_at AT TIME ZONE 'America/Sao_Paulo')::date AS activity_date,
        SUM(ls.seconds_played)                                 AS seconds_listened
    FROM listening_sessions ls
    GROUP BY ls.user_id, (ls.started_at AT TIME ZONE 'America/Sao_Paulo')::date
),
-- Áudios concluídos pela PRIMEIRA vez em cada dia (completed_at não muda em reouvidas)
completions AS (
    SELECT
        up.user_id,
        (up.completed_at AT TIME ZONE 'America/Sao_Paulo')::date AS activity_date,
        COUNT(*)                                                 AS audios_completed
    FROM user_progress up
    WHERE up.completed_at IS NOT NULL
    GROUP BY up.user_id, (up.completed_at AT TIME ZONE 'America/Sao_Paulo')::date
),
-- Flashcards respondidos, já corrigidos pela IA e acertados, por usuário e dia
attempts AS (
    SELECT
        fa.user_id,
        (fa.attempted_at AT TIME ZONE 'America/Sao_Paulo')::date AS activity_date,
        COUNT(*)                                                 AS flashcards_answered,
        COUNT(*) FILTER (WHERE fa.is_correct IS NOT NULL)        AS flashcards_reviewed,
        COUNT(*) FILTER (WHERE fa.is_correct)                    AS flashcards_correct
    FROM flashcard_attempts fa
    GROUP BY fa.user_id, (fa.attempted_at AT TIME ZONE 'America/Sao_Paulo')::date
),
-- Todos os pares (usuário, dia) com alguma atividade
active_days AS (
    SELECT user_id, activity_date FROM listening
    UNION
    SELECT user_id, activity_date FROM completions
    UNION
    SELECT user_id, activity_date FROM attempts
)
SELECT
    d.user_id,
    d.activity_date,
    COALESCE(c.audios_completed, 0)::integer      AS audios_completed,
    COALESCE(a.flashcards_answered, 0)::integer   AS flashcards_answered,
    COALESCE(a.flashcards_correct, 0)::integer    AS flashcards_correct,
    -- Taxa de acerto sobre as tentativas JÁ corrigidas; NULL se nenhuma foi corrigida no dia
    CASE
        WHEN COALESCE(a.flashcards_reviewed, 0) = 0 THEN NULL
        ELSE ROUND(100.0 * a.flashcards_correct / a.flashcards_reviewed, 1)
    END                                           AS accuracy_pct,
    ROUND(COALESCE(l.seconds_listened, 0) / 60.0, 1) AS minutes_listened
FROM active_days d
LEFT JOIN listening   l ON l.user_id = d.user_id AND l.activity_date = d.activity_date
LEFT JOIN completions c ON c.user_id = d.user_id AND c.activity_date = d.activity_date
LEFT JOIN attempts    a ON a.user_id = d.user_id AND a.activity_date = d.activity_date;

-- Documentação no catálogo (aparece no Adminer e no \d+ do psql)
COMMENT ON VIEW v_user_daily_activity IS 'Atividade diária por usuário (calendário): áudios concluídos, flashcards respondidos, taxa de acerto e minutos ouvidos. Dia no fuso America/Sao_Paulo.';
COMMENT ON COLUMN v_user_daily_activity.user_id IS 'Usuário da atividade.';
COMMENT ON COLUMN v_user_daily_activity.activity_date IS 'Dia da atividade (fuso America/Sao_Paulo).';
COMMENT ON COLUMN v_user_daily_activity.audios_completed IS 'Áudios concluídos pela primeira vez no dia.';
COMMENT ON COLUMN v_user_daily_activity.flashcards_answered IS 'Tentativas de flashcard registradas no dia (cada uma consome 1 crédito).';
COMMENT ON COLUMN v_user_daily_activity.flashcards_correct IS 'Tentativas do dia corrigidas como corretas pela IA.';
COMMENT ON COLUMN v_user_daily_activity.accuracy_pct IS 'Percentual de acerto sobre as tentativas já corrigidas; NULL se nenhuma foi corrigida.';
COMMENT ON COLUMN v_user_daily_activity.minutes_listened IS 'Minutos ouvidos no dia, incluindo reouvidas.';
-- >>> INICIO OBJETOS MANUAIS
-- =============================================================================
-- OBJETOS QUE O PRISMA NÃO GERA
-- Este bloco (até a marca FIM OBJETOS MANUAIS) é acrescentado ao final do
-- migration.sql gerado por `prisma migrate dev --create-only` (ver README/Etapa 4).
-- O motor do Prisma 5.17 ignora CHECKs, índices parciais, triggers e comentários
-- ao calcular migrations, então estes objetos não geram 'drift'.
-- =============================================================================

-- -----------------------------------------------------------------------------
-- M1. Regras CHECK (domínios e regras de negócio)
-- -----------------------------------------------------------------------------

-- users
-- Nome com pelo menos 3 caracteres úteis.
ALTER TABLE users ADD CONSTRAINT ck_users_full_name CHECK (char_length(btrim(full_name)) >= 3);
-- E-mail em formato válido.
ALTER TABLE users ADD CONSTRAINT ck_users_email_format CHECK (email ~ '^[^@[:space:]]+@[^@[:space:]]+\.[^@[:space:]]+$');
-- Telefone só com dígitos (e + opcional).
ALTER TABLE users ADD CONSTRAINT ck_users_phone_format CHECK (phone IS NULL OR phone ~ '^\+?[0-9]{10,15}$');
-- Data de nascimento plausível.
ALTER TABLE users ADD CONSTRAINT ck_users_birth_date CHECK (birth_date IS NULL OR birth_date >= DATE '1900-01-01');
-- Hash do CPF com 64 hexadecimais.
ALTER TABLE users ADD CONSTRAINT ck_users_cpf_hash_format CHECK (cpf_hash IS NULL OR cpf_hash ~ '^[0-9a-f]{64}$');
-- Últimos 3 dígitos numéricos.
ALTER TABLE users ADD CONSTRAINT ck_users_cpf_last3_format CHECK (cpf_last3 IS NULL OR cpf_last3 ~ '^[0-9]{3}$');
-- CPF informado tem hash e últimos dígitos juntos, ou nenhum dos dois.
ALTER TABLE users ADD CONSTRAINT ck_users_cpf_pair CHECK ((cpf_hash IS NULL) = (cpf_last3 IS NULL));

-- addresses
-- País com 2 letras maiúsculas.
ALTER TABLE addresses ADD CONSTRAINT ck_addresses_country_format CHECK (country ~ '^[A-Z]{2}$');
-- No Brasil, CEP com 8 dígitos.
ALTER TABLE addresses ADD CONSTRAINT ck_addresses_cep_br CHECK (country <> 'BR' OR cep ~ '^[0-9]{8}$');
-- No Brasil, UF com 2 letras.
ALTER TABLE addresses ADD CONSTRAINT ck_addresses_state_br CHECK (country <> 'BR' OR state ~ '^[A-Z]{2}$');

-- refresh_tokens
-- Hash com 64 hexadecimais.
ALTER TABLE refresh_tokens ADD CONSTRAINT ck_refresh_tokens_hash_format CHECK (token_hash ~ '^[0-9a-f]{64}$');
-- Expiração posterior à emissão.
ALTER TABLE refresh_tokens ADD CONSTRAINT ck_refresh_tokens_expiry CHECK (expires_at > created_at);

-- plans
-- Preço não negativo.
ALTER TABLE plans ADD CONSTRAINT ck_plans_price CHECK (price_cents >= 0);
-- Moeda com 3 letras.
ALTER TABLE plans ADD CONSTRAINT ck_plans_currency_format CHECK (currency ~ '^[A-Z]{3}$');
-- Ciclo mensal ou anual.
ALTER TABLE plans ADD CONSTRAINT ck_plans_cycle CHECK (cycle IN ('monthly', 'yearly'));
-- Limite positivo quando definido.
ALTER TABLE plans ADD CONSTRAINT ck_plans_limit_positive CHECK (flashcard_limit IS NULL OR flashcard_limit > 0);
-- Só é ilimitado o plano com API key própria (Pro).
ALTER TABLE plans ADD CONSTRAINT ck_plans_unlimited_requires_own_key CHECK (flashcard_limit IS NOT NULL OR allows_own_api_key);

-- subscriptions
-- Fim não anterior ao início.
ALTER TABLE subscriptions ADD CONSTRAINT ck_subscriptions_period CHECK (ended_at IS NULL OR ended_at >= started_at);
-- Vigentes (active/past_due) não têm fim; encerradas (canceled/expired) têm.
ALTER TABLE subscriptions ADD CONSTRAINT ck_subscriptions_status_end CHECK ((status IN ('active', 'past_due')) = (ended_at IS NULL));

-- payment_methods
-- Bloqueia gravação acidental de número de cartão (PAN) no lugar do token.
ALTER TABLE payment_methods ADD CONSTRAINT ck_payment_methods_token_not_pan CHECK (card_token !~ '^[0-9 -]{12,23}$');
-- Bandeiras aceitas.
ALTER TABLE payment_methods ADD CONSTRAINT ck_payment_methods_brand CHECK (brand IN ('visa', 'mastercard', 'amex', 'elo', 'hipercard', 'diners'));
-- Últimos 4 dígitos numéricos.
ALTER TABLE payment_methods ADD CONSTRAINT ck_payment_methods_last4 CHECK (last4 ~ '^[0-9]{4}$');
-- Mês válido.
ALTER TABLE payment_methods ADD CONSTRAINT ck_payment_methods_exp_month CHECK (exp_month BETWEEN 1 AND 12);
-- Ano com 4 dígitos.
ALTER TABLE payment_methods ADD CONSTRAINT ck_payment_methods_exp_year CHECK (exp_year BETWEEN 2000 AND 2100);

-- payments
-- Valor positivo.
ALTER TABLE payments ADD CONSTRAINT ck_payments_amount CHECK (amount_cents > 0);
-- Pago/estornado tem data de pagamento; pendente/falho não tem.
ALTER TABLE payments ADD CONSTRAINT ck_payments_paid_at CHECK ((status IN ('paid', 'refunded')) = (paid_at IS NOT NULL));

-- categories
-- Slug só com minúsculas, dígitos e hífens.
ALTER TABLE categories ADD CONSTRAINT ck_categories_slug_format CHECK (slug ~ '^[a-z0-9]+(-[a-z0-9]+)*$');
-- Ordem começa em 1.
ALTER TABLE categories ADD CONSTRAINT ck_categories_order_index CHECK (order_index >= 1);

-- sections
-- Ordem começa em 1.
ALTER TABLE sections ADD CONSTRAINT ck_sections_order_index CHECK (order_index >= 1);

-- audio_contents
-- URL do áudio com HTTPS.
ALTER TABLE audio_contents ADD CONSTRAINT ck_audio_contents_url CHECK (audio_url ~ '^https://');
-- URL da fonte com HTTPS.
ALTER TABLE audio_contents ADD CONSTRAINT ck_audio_contents_source_url CHECK (source_doc_url IS NULL OR source_doc_url ~ '^https://');
-- Duração positiva.
ALTER TABLE audio_contents ADD CONSTRAINT ck_audio_contents_duration CHECK (duration_seconds > 0);
-- Ordem começa em 1.
ALTER TABLE audio_contents ADD CONSTRAINT ck_audio_contents_order_index CHECK (order_index >= 1);

-- flashcards
-- Pergunta não vazia.
ALTER TABLE flashcards ADD CONSTRAINT ck_flashcards_question CHECK (char_length(btrim(question)) > 0);
-- Resposta de referência não vazia.
ALTER TABLE flashcards ADD CONSTRAINT ck_flashcards_expected_answer CHECK (char_length(btrim(expected_answer)) > 0);
-- Dificuldade de 1 a 3.
ALTER TABLE flashcards ADD CONSTRAINT ck_flashcards_difficulty CHECK (difficulty BETWEEN 1 AND 3);
-- Ordem começa em 1.
ALTER TABLE flashcards ADD CONSTRAINT ck_flashcards_order_index CHECK (order_index >= 1);

-- user_progress
-- Segundos não negativos.
ALTER TABLE user_progress ADD CONSTRAINT ck_user_progress_listened CHECK (listened_seconds >= 0);
-- Concluído tem data de conclusão; demais status não têm.
ALTER TABLE user_progress ADD CONSTRAINT ck_user_progress_completed CHECK ((status = 'completed') = (completed_at IS NOT NULL));

-- listening_sessions
-- Fim não anterior ao início.
ALTER TABLE listening_sessions ADD CONSTRAINT ck_listening_sessions_period CHECK (ended_at IS NULL OR ended_at >= started_at);
-- Segundos não negativos.
ALTER TABLE listening_sessions ADD CONSTRAINT ck_listening_sessions_seconds CHECK (seconds_played >= 0);

-- flashcard_sessions
-- Datas coerentes com a etapa: respondendo → aguardando IA → corrigido (com modelo informado).
ALTER TABLE flashcard_sessions ADD CONSTRAINT ck_flashcard_sessions_lifecycle CHECK ((status = 'in_progress' AND completed_at IS NULL AND reviewed_at IS NULL) OR (status = 'pending_review' AND completed_at IS NOT NULL AND reviewed_at IS NULL) OR (status = 'reviewed' AND completed_at IS NOT NULL AND reviewed_at IS NOT NULL AND ai_model IS NOT NULL));
-- Conclusão não anterior ao início.
ALTER TABLE flashcard_sessions ADD CONSTRAINT ck_flashcard_sessions_completed_order CHECK (completed_at IS NULL OR completed_at >= started_at);
-- Correção não anterior à conclusão.
ALTER TABLE flashcard_sessions ADD CONSTRAINT ck_flashcard_sessions_reviewed_order CHECK (reviewed_at IS NULL OR reviewed_at >= completed_at);

-- flashcard_attempts
-- Resposta não vazia, até 2000 caracteres.
ALTER TABLE flashcard_attempts ADD CONSTRAINT ck_flashcard_attempts_response CHECK (char_length(btrim(response_text)) BETWEEN 1 AND 2000);
-- Nota de 0 a 100.
ALTER TABLE flashcard_attempts ADD CONSTRAINT ck_flashcard_attempts_score CHECK (ai_score IS NULL OR ai_score BETWEEN 0 AND 100);
-- Nota e resultado são preenchidos juntos na correção.
ALTER TABLE flashcard_attempts ADD CONSTRAINT ck_flashcard_attempts_review_pair CHECK ((ai_score IS NULL) = (is_correct IS NULL));

-- review_schedules
-- Intervalo dentro do conjunto fixo.
ALTER TABLE review_schedules ADD CONSTRAINT ck_review_schedules_interval CHECK (interval_days IN (1, 3, 7, 14, 21, 30));
-- Fator positivo.
ALTER TABLE review_schedules ADD CONSTRAINT ck_review_schedules_ease CHECK (ease_factor > 0);
-- Repetições não negativas.
ALTER TABLE review_schedules ADD CONSTRAINT ck_review_schedules_repetitions CHECK (repetitions >= 0);
-- Só gradua quem chegou ao intervalo de 30 dias.
ALTER TABLE review_schedules ADD CONSTRAINT ck_review_schedules_graduated CHECK (status <> 'graduated' OR interval_days = 30);

-- review_logs
-- Intervalo anterior dentro do conjunto fixo.
ALTER TABLE review_logs ADD CONSTRAINT ck_review_logs_interval_before CHECK (interval_before IN (1, 3, 7, 14, 21, 30));
-- Intervalo posterior dentro do conjunto fixo.
ALTER TABLE review_logs ADD CONSTRAINT ck_review_logs_interval_after CHECK (interval_after IN (1, 3, 7, 14, 21, 30));
-- Errou → volta para 1 dia.
ALTER TABLE review_logs ADD CONSTRAINT ck_review_logs_wrong_resets CHECK (was_correct OR interval_after = 1);

-- user_api_keys
-- Nome do provedor normalizado.
ALTER TABLE user_api_keys ADD CONSTRAINT ck_user_api_keys_provider CHECK (provider ~ '^[a-z0-9_-]+$');
-- Tamanho mínimo de nonce (12) + tag (16) do AES-GCM.
ALTER TABLE user_api_keys ADD CONSTRAINT ck_user_api_keys_encrypted_len CHECK (octet_length(encrypted_key) >= 28);
-- Fingerprint em hexadecimal.
ALTER TABLE user_api_keys ADD CONSTRAINT ck_user_api_keys_fingerprint CHECK (key_fingerprint ~ '^[0-9a-f]{16,64}$');

-- -----------------------------------------------------------------------------
-- M2. Índices UNIQUE parciais (unicidade condicional)
-- -----------------------------------------------------------------------------

-- No máximo um endereço principal por usuário.
CREATE UNIQUE INDEX uq_addresses_one_default_per_user ON addresses (user_id) WHERE is_default;

-- No máximo uma assinatura vigente por usuário.
CREATE UNIQUE INDEX uq_subscriptions_one_current_per_user ON subscriptions (user_id) WHERE ended_at IS NULL AND deleted_at IS NULL;

-- No máximo um cartão principal por usuário.
CREATE UNIQUE INDEX uq_payment_methods_one_default_per_user ON payment_methods (user_id) WHERE is_default;

-- No máximo uma chave ativa por provedor para cada usuário.
CREATE UNIQUE INDEX uq_user_api_keys_one_active_per_provider ON user_api_keys (user_id, provider) WHERE revoked_at IS NULL;

-- -----------------------------------------------------------------------------
-- M3. Trigger de auditoria: mantém updated_at correto em qualquer UPDATE,
--     inclusive os feitos por SQL puro (o @updatedAt do Prisma só age via cliente).
-- -----------------------------------------------------------------------------
CREATE OR REPLACE FUNCTION fn_set_updated_at() RETURNS trigger
LANGUAGE plpgsql AS $$
BEGIN
    NEW.updated_at := CURRENT_TIMESTAMP;
    RETURN NEW;
END;
$$;

CREATE TRIGGER trg_users_updated_at BEFORE UPDATE ON users FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_addresses_updated_at BEFORE UPDATE ON addresses FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_roles_updated_at BEFORE UPDATE ON roles FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_user_roles_updated_at BEFORE UPDATE ON user_roles FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_refresh_tokens_updated_at BEFORE UPDATE ON refresh_tokens FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_plans_updated_at BEFORE UPDATE ON plans FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_subscriptions_updated_at BEFORE UPDATE ON subscriptions FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_payment_methods_updated_at BEFORE UPDATE ON payment_methods FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_payments_updated_at BEFORE UPDATE ON payments FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_categories_updated_at BEFORE UPDATE ON categories FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_sections_updated_at BEFORE UPDATE ON sections FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_audio_contents_updated_at BEFORE UPDATE ON audio_contents FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_flashcards_updated_at BEFORE UPDATE ON flashcards FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_user_progress_updated_at BEFORE UPDATE ON user_progress FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_listening_sessions_updated_at BEFORE UPDATE ON listening_sessions FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_flashcard_sessions_updated_at BEFORE UPDATE ON flashcard_sessions FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_flashcard_attempts_updated_at BEFORE UPDATE ON flashcard_attempts FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_review_schedules_updated_at BEFORE UPDATE ON review_schedules FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_review_logs_updated_at BEFORE UPDATE ON review_logs FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();
CREATE TRIGGER trg_user_api_keys_updated_at BEFORE UPDATE ON user_api_keys FOR EACH ROW EXECUTE FUNCTION fn_set_updated_at();

-- -----------------------------------------------------------------------------
-- M4. Documentação no catálogo do banco (aparece no Adminer e no \d+ do psql)
-- -----------------------------------------------------------------------------
COMMENT ON FUNCTION fn_set_updated_at() IS 'Trigger de auditoria: grava CURRENT_TIMESTAMP em updated_at a cada UPDATE.';
COMMENT ON TYPE user_role IS 'Papéis de acesso ao sistema.';
COMMENT ON TYPE plan_code IS 'Códigos dos planos comerciais.';
COMMENT ON TYPE subscription_status IS 'Situação da assinatura.';
COMMENT ON TYPE payment_status IS 'Situação do pagamento no gateway.';
COMMENT ON TYPE progress_status IS 'Situação de um áudio para um usuário.';
COMMENT ON TYPE session_status IS 'Etapa da sessão de respostas (correção em lote pela IA).';
COMMENT ON TYPE review_status IS 'Situação do agendamento de revisão espaçada.';

COMMENT ON TABLE users IS 'Pessoa cadastrada no app (aluno, suporte ou administrador).';
COMMENT ON COLUMN users.id IS 'Identificador único do registro.';
COMMENT ON COLUMN users.full_name IS 'Nome completo do usuário.';
COMMENT ON COLUMN users.email IS 'E-mail de login; comparação sem distinção de maiúsculas.';
COMMENT ON COLUMN users.password_hash IS 'Hash da senha (bcrypt/argon2). A senha nunca é guardada.';
COMMENT ON COLUMN users.phone IS 'Telefone com DDI e DDD, só dígitos (opcional).';
COMMENT ON COLUMN users.birth_date IS 'Data de nascimento (opcional).';
COMMENT ON COLUMN users.cpf_hash IS 'HMAC-SHA256 do CPF em hexadecimal (opcional). O CPF nunca é guardado em claro.';
COMMENT ON COLUMN users.cpf_last3 IS 'Três últimos dígitos do CPF, para conferência visual.';
COMMENT ON COLUMN users.is_active IS 'Conta ativa (true) ou desativada (false).';
COMMENT ON COLUMN users.email_verified_at IS 'Quando o e-mail foi confirmado; NULL se ainda não.';
COMMENT ON COLUMN users.last_login_at IS 'Data/hora do último login.';
COMMENT ON COLUMN users.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN users.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';
COMMENT ON COLUMN users.deleted_at IS 'Soft delete: quando o usuário foi excluído logicamente; NULL se ativo.';

COMMENT ON TABLE addresses IS 'Endereços do usuário (1:N), com no máximo um principal.';
COMMENT ON COLUMN addresses.id IS 'Identificador único do registro.';
COMMENT ON COLUMN addresses.user_id IS 'Usuário dono do endereço.';
COMMENT ON COLUMN addresses.cep IS 'CEP (só dígitos) ou código postal estrangeiro.';
COMMENT ON COLUMN addresses.street IS 'Logradouro.';
COMMENT ON COLUMN addresses.number IS 'Número (aceita s/n).';
COMMENT ON COLUMN addresses.complement IS 'Complemento (opcional).';
COMMENT ON COLUMN addresses.neighborhood IS 'Bairro.';
COMMENT ON COLUMN addresses.city IS 'Cidade.';
COMMENT ON COLUMN addresses.state IS 'UF (Brasil) ou estado/província.';
COMMENT ON COLUMN addresses.country IS 'País no padrão ISO-3166 alfa-2.';
COMMENT ON COLUMN addresses.is_default IS 'Indica o endereço principal do usuário.';
COMMENT ON COLUMN addresses.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN addresses.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE roles IS 'Catálogo de papéis de acesso (admin, student, support).';
COMMENT ON COLUMN roles.id IS 'Identificador numérico do papel.';
COMMENT ON COLUMN roles.code IS 'Código do papel (enum).';
COMMENT ON COLUMN roles.name IS 'Nome de exibição do papel.';
COMMENT ON COLUMN roles.description IS 'Descrição das permissões do papel.';
COMMENT ON COLUMN roles.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN roles.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE user_roles IS 'Tabela associativa N:N entre usuários e papéis.';
COMMENT ON COLUMN user_roles.user_id IS 'Usuário que recebe o papel.';
COMMENT ON COLUMN user_roles.role_id IS 'Papel atribuído.';
COMMENT ON COLUMN user_roles.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN user_roles.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE refresh_tokens IS 'Tokens de renovação de sessão; guarda-se apenas o hash.';
COMMENT ON COLUMN refresh_tokens.id IS 'Identificador único do registro.';
COMMENT ON COLUMN refresh_tokens.user_id IS 'Usuário dono da sessão.';
COMMENT ON COLUMN refresh_tokens.token_hash IS 'SHA-256 do refresh token em hexadecimal.';
COMMENT ON COLUMN refresh_tokens.expires_at IS 'Data/hora de expiração do token.';
COMMENT ON COLUMN refresh_tokens.revoked_at IS 'Quando o token foi revogado (logout); NULL se válido.';
COMMENT ON COLUMN refresh_tokens.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN refresh_tokens.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE plans IS 'Catálogo de planos comerciais (Free, Premium, Pro).';
COMMENT ON COLUMN plans.id IS 'Identificador numérico do plano.';
COMMENT ON COLUMN plans.code IS 'Código do plano (enum).';
COMMENT ON COLUMN plans.name IS 'Nome comercial do plano.';
COMMENT ON COLUMN plans.price_cents IS 'Preço por ciclo, em centavos.';
COMMENT ON COLUMN plans.currency IS 'Moeda no padrão ISO-4217.';
COMMENT ON COLUMN plans.cycle IS 'Ciclo de cobrança.';
COMMENT ON COLUMN plans.flashcard_limit IS 'Tentativas de flashcard por mês; NULL = ilimitado.';
COMMENT ON COLUMN plans.has_full_content IS 'Acesso a todas as categorias (true) ou só às gratuitas.';
COMMENT ON COLUMN plans.allows_own_api_key IS 'Permite cadastrar API key própria de IA.';
COMMENT ON COLUMN plans.is_active IS 'Plano disponível para venda.';
COMMENT ON COLUMN plans.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN plans.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE subscriptions IS 'Histórico de assinaturas; troca de plano = novo registro + ended_at no anterior.';
COMMENT ON COLUMN subscriptions.id IS 'Identificador único do registro.';
COMMENT ON COLUMN subscriptions.user_id IS 'Usuário assinante.';
COMMENT ON COLUMN subscriptions.plan_id IS 'Plano contratado.';
COMMENT ON COLUMN subscriptions.status IS 'Situação da assinatura (enum).';
COMMENT ON COLUMN subscriptions.started_at IS 'Início da vigência.';
COMMENT ON COLUMN subscriptions.ended_at IS 'Fim da vigência; NULL enquanto vigente.';
COMMENT ON COLUMN subscriptions.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN subscriptions.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';
COMMENT ON COLUMN subscriptions.deleted_at IS 'Soft delete: quando a assinatura foi excluído logicamente; NULL se ativo.';

COMMENT ON TABLE payment_methods IS 'Cartões tokenizados pelo gateway (stub). Sem PAN e sem CVV.';
COMMENT ON COLUMN payment_methods.id IS 'Identificador único do registro.';
COMMENT ON COLUMN payment_methods.user_id IS 'Titular do meio de pagamento.';
COMMENT ON COLUMN payment_methods.gateway IS 'Gateway que emitiu o token (stub no projeto).';
COMMENT ON COLUMN payment_methods.gateway_customer_id IS 'Identificador do cliente no gateway.';
COMMENT ON COLUMN payment_methods.card_token IS 'Token do cartão emitido pelo gateway; substitui o número do cartão.';
COMMENT ON COLUMN payment_methods.brand IS 'Bandeira do cartão.';
COMMENT ON COLUMN payment_methods.last4 IS 'Quatro últimos dígitos do cartão.';
COMMENT ON COLUMN payment_methods.exp_month IS 'Mês de validade.';
COMMENT ON COLUMN payment_methods.exp_year IS 'Ano de validade (4 dígitos).';
COMMENT ON COLUMN payment_methods.is_default IS 'Meio de pagamento principal do usuário.';
COMMENT ON COLUMN payment_methods.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN payment_methods.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE payments IS 'Cobranças de uma assinatura paga.';
COMMENT ON COLUMN payments.id IS 'Identificador único do registro.';
COMMENT ON COLUMN payments.subscription_id IS 'Assinatura cobrada.';
COMMENT ON COLUMN payments.amount_cents IS 'Valor cobrado, em centavos.';
COMMENT ON COLUMN payments.status IS 'Situação do pagamento (enum).';
COMMENT ON COLUMN payments.paid_at IS 'Confirmação do pagamento; NULL se não pago.';
COMMENT ON COLUMN payments.gateway_payment_id IS 'Identificador da transação no gateway.';
COMMENT ON COLUMN payments.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN payments.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE categories IS 'As 9 trilhas de estudo do catálogo.';
COMMENT ON COLUMN categories.id IS 'Identificador numérico da categoria.';
COMMENT ON COLUMN categories.name IS 'Nome exibido da categoria.';
COMMENT ON COLUMN categories.slug IS 'Identificador amigável para URLs.';
COMMENT ON COLUMN categories.description IS 'Descrição da trilha.';
COMMENT ON COLUMN categories.is_free IS 'Liberada no plano Free (3 categorias).';
COMMENT ON COLUMN categories.order_index IS 'Posição de exibição no app.';
COMMENT ON COLUMN categories.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN categories.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE sections IS 'Módulos dentro de uma categoria.';
COMMENT ON COLUMN sections.id IS 'Identificador numérico da seção.';
COMMENT ON COLUMN sections.category_id IS 'Categoria a que a seção pertence.';
COMMENT ON COLUMN sections.name IS 'Nome exibido da seção.';
COMMENT ON COLUMN sections.description IS 'Descrição da seção.';
COMMENT ON COLUMN sections.order_index IS 'Posição dentro da categoria.';
COMMENT ON COLUMN sections.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN sections.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE audio_contents IS 'Episódios de áudio; unidade de progresso do aluno.';
COMMENT ON COLUMN audio_contents.id IS 'Identificador numérico do áudio.';
COMMENT ON COLUMN audio_contents.section_id IS 'Seção a que o áudio pertence.';
COMMENT ON COLUMN audio_contents.title IS 'Título do episódio.';
COMMENT ON COLUMN audio_contents.description IS 'Resumo do conteúdo.';
COMMENT ON COLUMN audio_contents.audio_url IS 'URL do arquivo de áudio na CDN.';
COMMENT ON COLUMN audio_contents.transcript_text IS 'Transcrição do áudio (acessibilidade e geração de flashcards).';
COMMENT ON COLUMN audio_contents.duration_seconds IS 'Duração do áudio em segundos.';
COMMENT ON COLUMN audio_contents.order_index IS 'Posição dentro da seção (define a sequência de desbloqueio).';
COMMENT ON COLUMN audio_contents.source_doc_url IS 'Documentação oficial usada como fonte.';
COMMENT ON COLUMN audio_contents.source_version IS 'Versão da documentação de origem.';
COMMENT ON COLUMN audio_contents.is_free IS 'Áudio de amostra liberado no Free mesmo em categoria paga.';
COMMENT ON COLUMN audio_contents.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN audio_contents.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE flashcards IS 'Perguntas geradas a partir de um áudio.';
COMMENT ON COLUMN flashcards.id IS 'Identificador numérico do flashcard.';
COMMENT ON COLUMN flashcards.audio_content_id IS 'Áudio que originou o flashcard.';
COMMENT ON COLUMN flashcards.question IS 'Pergunta exibida ao aluno.';
COMMENT ON COLUMN flashcards.expected_answer IS 'Resposta de referência para a correção da IA.';
COMMENT ON COLUMN flashcards.alternative_answers IS 'Outras formulações aceitas como corretas.';
COMMENT ON COLUMN flashcards.difficulty IS 'Dificuldade do card.';
COMMENT ON COLUMN flashcards.order_index IS 'Posição do card dentro do áudio.';
COMMENT ON COLUMN flashcards.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN flashcards.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE user_progress IS 'Situação de cada áudio para cada usuário (desbloqueio sequencial e conclusão).';
COMMENT ON COLUMN user_progress.id IS 'Identificador único do registro.';
COMMENT ON COLUMN user_progress.user_id IS 'Usuário.';
COMMENT ON COLUMN user_progress.audio_content_id IS 'Áudio acompanhado.';
COMMENT ON COLUMN user_progress.status IS 'Situação do áudio para o usuário (enum).';
COMMENT ON COLUMN user_progress.completed_at IS 'Data/hora da PRIMEIRA conclusão; reouvidas não alteram.';
COMMENT ON COLUMN user_progress.listened_seconds IS 'Maior posição já alcançada no áudio, em segundos.';
COMMENT ON COLUMN user_progress.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN user_progress.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE listening_sessions IS 'Cada reprodução de um áudio (inclusive reouvidas).';
COMMENT ON COLUMN listening_sessions.id IS 'Identificador único do registro.';
COMMENT ON COLUMN listening_sessions.user_id IS 'Usuário que ouviu.';
COMMENT ON COLUMN listening_sessions.audio_content_id IS 'Áudio reproduzido.';
COMMENT ON COLUMN listening_sessions.started_at IS 'Início da reprodução.';
COMMENT ON COLUMN listening_sessions.ended_at IS 'Fim da reprodução; NULL se interrompida sem registro.';
COMMENT ON COLUMN listening_sessions.seconds_played IS 'Segundos efetivamente tocados nesta sessão.';
COMMENT ON COLUMN listening_sessions.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN listening_sessions.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE flashcard_sessions IS 'Rodada de respostas a todos os flashcards de um áudio, corrigida em lote pela IA.';
COMMENT ON COLUMN flashcard_sessions.id IS 'Identificador único do registro.';
COMMENT ON COLUMN flashcard_sessions.user_id IS 'Usuário que respondeu.';
COMMENT ON COLUMN flashcard_sessions.audio_content_id IS 'Áudio cujos flashcards foram respondidos.';
COMMENT ON COLUMN flashcard_sessions.status IS 'Etapa da sessão (enum).';
COMMENT ON COLUMN flashcard_sessions.started_at IS 'Início das respostas.';
COMMENT ON COLUMN flashcard_sessions.completed_at IS 'Quando o usuário respondeu todos os cards.';
COMMENT ON COLUMN flashcard_sessions.reviewed_at IS 'Quando a IA terminou a correção do lote.';
COMMENT ON COLUMN flashcard_sessions.ai_model IS 'Modelo de IA que corrigiu o lote.';
COMMENT ON COLUMN flashcard_sessions.ai_feedback_batch IS 'Feedback geral do lote (resumo, pontos fortes, a revisar).';
COMMENT ON COLUMN flashcard_sessions.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN flashcard_sessions.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE flashcard_attempts IS 'Resposta de texto a um flashcard dentro de uma sessão; cada registro consome 1 crédito.';
COMMENT ON COLUMN flashcard_attempts.id IS 'Identificador único do registro.';
COMMENT ON COLUMN flashcard_attempts.user_id IS 'Usuário que respondeu (repetido da sessão para contar créditos sem JOIN).';
COMMENT ON COLUMN flashcard_attempts.session_id IS 'Sessão de respostas a que a tentativa pertence.';
COMMENT ON COLUMN flashcard_attempts.flashcard_id IS 'Flashcard respondido.';
COMMENT ON COLUMN flashcard_attempts.api_key_id IS 'Chave própria usada na correção (Pro); NULL = chave da plataforma.';
COMMENT ON COLUMN flashcard_attempts.response_text IS 'Resposta digitada pelo aluno. Áudio do usuário nunca é armazenado.';
COMMENT ON COLUMN flashcard_attempts.ai_feedback IS 'Feedback da IA para este card; NULL até a correção.';
COMMENT ON COLUMN flashcard_attempts.ai_score IS 'Nota atribuída pela IA; NULL até a correção.';
COMMENT ON COLUMN flashcard_attempts.ai_model IS 'Modelo de IA que corrigiu.';
COMMENT ON COLUMN flashcard_attempts.is_correct IS 'Resultado da correção; NULL até a IA corrigir.';
COMMENT ON COLUMN flashcard_attempts.attempted_at IS 'Momento da resposta; base da contagem mensal de créditos.';
COMMENT ON COLUMN flashcard_attempts.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN flashcard_attempts.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE review_schedules IS 'Próxima revisão espaçada de cada flashcard para cada usuário.';
COMMENT ON COLUMN review_schedules.id IS 'Identificador único do registro.';
COMMENT ON COLUMN review_schedules.user_id IS 'Usuário.';
COMMENT ON COLUMN review_schedules.flashcard_id IS 'Flashcard agendado.';
COMMENT ON COLUMN review_schedules.interval_days IS 'Intervalo atual em dias.';
COMMENT ON COLUMN review_schedules.ease_factor IS 'Fator de facilidade; fixo em 2.50, informativo (reservado para SM-2).';
COMMENT ON COLUMN review_schedules.repetitions IS 'Acertos consecutivos na revisão.';
COMMENT ON COLUMN review_schedules.next_review_at IS 'Data/hora da próxima revisão.';
COMMENT ON COLUMN review_schedules.last_reviewed_at IS 'Data/hora da última revisão; NULL se nunca revisado.';
COMMENT ON COLUMN review_schedules.status IS 'Situação do agendamento (enum).';
COMMENT ON COLUMN review_schedules.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN review_schedules.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE review_logs IS 'Histórico imutável de cada revisão espaçada realizada.';
COMMENT ON COLUMN review_logs.id IS 'Identificador único do registro.';
COMMENT ON COLUMN review_logs.user_id IS 'Usuário que revisou.';
COMMENT ON COLUMN review_logs.flashcard_id IS 'Flashcard revisado.';
COMMENT ON COLUMN review_logs.reviewed_at IS 'Momento da revisão.';
COMMENT ON COLUMN review_logs.was_correct IS 'Acertou (true) ou errou (false) na revisão.';
COMMENT ON COLUMN review_logs.interval_before IS 'Intervalo antes da revisão, em dias.';
COMMENT ON COLUMN review_logs.interval_after IS 'Intervalo depois da revisão, em dias.';
COMMENT ON COLUMN review_logs.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN review_logs.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';

COMMENT ON TABLE user_api_keys IS 'API keys de IA de usuários Pro, cifradas; revogadas, nunca apagadas.';
COMMENT ON COLUMN user_api_keys.id IS 'Identificador único do registro.';
COMMENT ON COLUMN user_api_keys.user_id IS 'Usuário Pro dono da chave.';
COMMENT ON COLUMN user_api_keys.provider IS 'Provedor de IA da chave.';
COMMENT ON COLUMN user_api_keys.encrypted_key IS 'Chave cifrada com AES-GCM (nonce + texto cifrado + tag). A chave de cifra fica fora do banco.';
COMMENT ON COLUMN user_api_keys.key_fingerprint IS 'Impressão digital (SHA-256 truncado) para identificar a chave sem decifrar.';
COMMENT ON COLUMN user_api_keys.created_at IS 'Data/hora de criação do registro.';
COMMENT ON COLUMN user_api_keys.updated_at IS 'Data/hora da última alteração (atualizada pelo Prisma e por trigger).';
COMMENT ON COLUMN user_api_keys.revoked_at IS 'Quando a chave foi revogada; NULL se ativa.';

-- <<< FIM OBJETOS MANUAIS
-- =============================================================================
-- 04_views.sql — Views do banco AudioPython
-- -----------------------------------------------------------------------------
-- v_user_daily_activity: base da aba "Calendário" do app e da query Q8.
-- Uma linha por (usuário, dia) em que houve QUALQUER atividade:
--   - áudios concluídos pela primeira vez   (user_progress.completed_at)
--   - flashcards respondidos e acertos      (flashcard_attempts)
--   - minutos ouvidos, incluindo reouvidas  (listening_sessions)
--
-- O dia é calculado SEMPRE no fuso America/Sao_Paulo (AT TIME ZONE), para o
-- resultado não depender do fuso da conexão (psql, Prisma ou Adminer).
--
-- Este arquivo é acrescentado ao final do migration.sql (Etapa 4) e também
-- pode ser executado sozinho depois do 01_ddl.sql:
--   docker compose exec postgres psql -U audiopython -d <banco> -v ON_ERROR_STOP=1 -f /sql/04_views.sql
-- =============================================================================

CREATE OR REPLACE VIEW v_user_daily_activity AS
WITH
-- Minutos ouvidos por usuário e dia (todas as sessões de escuta, inclusive reouvidas)
listening AS (
    SELECT
        ls.user_id,
        (ls.started_at AT TIME ZONE 'America/Sao_Paulo')::date AS activity_date,
        SUM(ls.seconds_played)                                 AS seconds_listened
    FROM listening_sessions ls
    GROUP BY ls.user_id, (ls.started_at AT TIME ZONE 'America/Sao_Paulo')::date
),
-- Áudios concluídos pela PRIMEIRA vez em cada dia (completed_at não muda em reouvidas)
completions AS (
    SELECT
        up.user_id,
        (up.completed_at AT TIME ZONE 'America/Sao_Paulo')::date AS activity_date,
        COUNT(*)                                                 AS audios_completed
    FROM user_progress up
    WHERE up.completed_at IS NOT NULL
    GROUP BY up.user_id, (up.completed_at AT TIME ZONE 'America/Sao_Paulo')::date
),
-- Flashcards respondidos, já corrigidos pela IA e acertados, por usuário e dia
attempts AS (
    SELECT
        fa.user_id,
        (fa.attempted_at AT TIME ZONE 'America/Sao_Paulo')::date AS activity_date,
        COUNT(*)                                                 AS flashcards_answered,
        COUNT(*) FILTER (WHERE fa.is_correct IS NOT NULL)        AS flashcards_reviewed,
        COUNT(*) FILTER (WHERE fa.is_correct)                    AS flashcards_correct
    FROM flashcard_attempts fa
    GROUP BY fa.user_id, (fa.attempted_at AT TIME ZONE 'America/Sao_Paulo')::date
),
-- Todos os pares (usuário, dia) com alguma atividade
active_days AS (
    SELECT user_id, activity_date FROM listening
    UNION
    SELECT user_id, activity_date FROM completions
    UNION
    SELECT user_id, activity_date FROM attempts
)
SELECT
    d.user_id,
    d.activity_date,
    COALESCE(c.audios_completed, 0)::integer      AS audios_completed,
    COALESCE(a.flashcards_answered, 0)::integer   AS flashcards_answered,
    COALESCE(a.flashcards_correct, 0)::integer    AS flashcards_correct,
    -- Taxa de acerto sobre as tentativas JÁ corrigidas; NULL se nenhuma foi corrigida no dia
    CASE
        WHEN COALESCE(a.flashcards_reviewed, 0) = 0 THEN NULL
        ELSE ROUND(100.0 * a.flashcards_correct / a.flashcards_reviewed, 1)
    END                                           AS accuracy_pct,
    ROUND(COALESCE(l.seconds_listened, 0) / 60.0, 1) AS minutes_listened
FROM active_days d
LEFT JOIN listening   l ON l.user_id = d.user_id AND l.activity_date = d.activity_date
LEFT JOIN completions c ON c.user_id = d.user_id AND c.activity_date = d.activity_date
LEFT JOIN attempts    a ON a.user_id = d.user_id AND a.activity_date = d.activity_date;

-- Documentação no catálogo (aparece no Adminer e no \d+ do psql)
COMMENT ON VIEW v_user_daily_activity IS 'Atividade diária por usuário (calendário): áudios concluídos, flashcards respondidos, taxa de acerto e minutos ouvidos. Dia no fuso America/Sao_Paulo.';
COMMENT ON COLUMN v_user_daily_activity.user_id IS 'Usuário da atividade.';
COMMENT ON COLUMN v_user_daily_activity.activity_date IS 'Dia da atividade (fuso America/Sao_Paulo).';
COMMENT ON COLUMN v_user_daily_activity.audios_completed IS 'Áudios concluídos pela primeira vez no dia.';
COMMENT ON COLUMN v_user_daily_activity.flashcards_answered IS 'Tentativas de flashcard registradas no dia (cada uma consome 1 crédito).';
COMMENT ON COLUMN v_user_daily_activity.flashcards_correct IS 'Tentativas do dia corrigidas como corretas pela IA.';
COMMENT ON COLUMN v_user_daily_activity.accuracy_pct IS 'Percentual de acerto sobre as tentativas já corrigidas; NULL se nenhuma foi corrigida.';
COMMENT ON COLUMN v_user_daily_activity.minutes_listened IS 'Minutos ouvidos no dia, incluindo reouvidas.';
