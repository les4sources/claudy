# This file is auto-generated from the current state of the database. Instead
# of editing this file, please use the migrations feature of Active Record to
# incrementally modify your database, and then regenerate this schema definition.
#
# This file is the source Rails uses to define your schema when running `bin/rails
# db:schema:load`. When creating a new database, `bin/rails db:schema:load` tends to
# be faster and is potentially less error prone than running all of your
# migrations from scratch. Old migrations may fail to apply correctly if those
# migrations use external dependencies or application code.
#
# It's strongly recommended that you check this file into your version control system.

ActiveRecord::Schema[8.1].define(version: 2026_12_31_090000) do
  # These are extensions that must be enabled in order to support this database
  enable_extension "citext"
  enable_extension "pg_catalog.plpgsql"
  enable_extension "pg_trgm"
  enable_extension "pgcrypto"

  create_table "account_entries", force: :cascade do |t|
    t.bigint "account_settlement_id"
    t.bigint "account_statement_id"
    t.bigint "amount_cents", null: false
    t.bigint "catalog_item_id"
    t.string "client_uuid"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.date "entry_date", null: false
    t.string "flow"
    t.string "idempotency_key"
    t.string "kind"
    t.string "label"
    t.datetime "locked_at"
    t.bigint "member_account_id", null: false
    t.bigint "paper_sheet_id"
    t.datetime "posted_at"
    t.string "price_basis"
    t.decimal "quantity", precision: 12, scale: 3
    t.bigint "reversal_of_id"
    t.string "source"
    t.integer "unit_price_cents"
    t.datetime "updated_at", null: false
    t.index ["account_settlement_id"], name: "index_account_entries_on_account_settlement_id"
    t.index ["account_statement_id"], name: "index_account_entries_on_account_statement_id"
    t.index ["catalog_item_id"], name: "index_account_entries_on_catalog_item_id"
    t.index ["client_uuid"], name: "index_account_entries_on_client_uuid", unique: true
    t.index ["deleted_at"], name: "index_account_entries_on_deleted_at"
    t.index ["idempotency_key"], name: "index_account_entries_on_idempotency_key", unique: true
    t.index ["member_account_id", "entry_date"], name: "index_account_entries_on_member_account_id_and_entry_date"
    t.index ["paper_sheet_id"], name: "index_account_entries_on_paper_sheet_id"
    t.index ["reversal_of_id"], name: "index_account_entries_on_reversal_of_id"
    t.check_constraint "amount_cents <> 0", name: "account_entries_amount_not_zero_check"
  end

  create_table "account_reviews", force: :cascade do |t|
    t.bigint "fiscal_year_id", null: false
    t.bigint "general_account_id", null: false
    t.bigint "user_id"
    t.bigint "line_ids", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fiscal_year_id", "general_account_id"], name: "index_account_reviews_on_fiscal_year_id_and_general_account_id", unique: true
    t.index ["general_account_id"], name: "index_account_reviews_on_general_account_id"
    t.index ["user_id"], name: "index_account_reviews_on_user_id"
  end

  create_table "account_settlements", force: :cascade do |t|
    t.bigint "account_entry_id"
    t.bigint "amount_cents", null: false
    t.string "bank_reference"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "member_account_id", null: false
    t.string "method", default: "bank_transfer", null: false
    t.text "notes"
    t.string "received_channel", default: "bank", null: false
    t.date "received_on", null: false
    t.string "reference"
    t.datetime "updated_at", null: false
    t.index ["account_entry_id"], name: "index_account_settlements_on_account_entry_id"
    t.index ["deleted_at"], name: "index_account_settlements_on_deleted_at"
    t.index ["member_account_id"], name: "index_account_settlements_on_member_account_id"
    t.index ["received_on"], name: "index_account_settlements_on_received_on"
  end

  create_table "account_statements", force: :cascade do |t|
    t.bigint "closing_balance_cents", default: 0, null: false
    t.datetime "created_at", null: false
    t.bigint "credits_cents", default: 0, null: false
    t.bigint "debits_cents", default: 0, null: false
    t.datetime "deleted_at"
    t.datetime "issued_at"
    t.datetime "last_reminder_at"
    t.bigint "member_account_id", null: false
    t.bigint "opening_balance_cents", default: 0, null: false
    t.date "period_month", null: false
    t.integer "reminders_count", default: 0, null: false
    t.datetime "sent_at"
    t.string "status", default: "draft", null: false
    t.string "token", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_account_statements_on_deleted_at"
    t.index ["member_account_id", "period_month"], name: "index_account_statements_on_member_account_id_and_period_month", unique: true, where: "(deleted_at IS NULL)"
    t.index ["member_account_id"], name: "index_account_statements_on_member_account_id"
    t.index ["token"], name: "index_account_statements_on_token", unique: true
  end

  create_table "action_text_rich_texts", force: :cascade do |t|
    t.text "body"
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.datetime "updated_at", null: false
    t.index ["record_type", "record_id", "name"], name: "index_action_text_rich_texts_uniqueness", unique: true
  end

  create_table "active_storage_attachments", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.bigint "record_id", null: false
    t.string "record_type", null: false
    t.index ["blob_id"], name: "index_active_storage_attachments_on_blob_id"
    t.index ["record_type", "record_id", "name", "blob_id"], name: "index_active_storage_attachments_uniqueness", unique: true
  end

  create_table "active_storage_blobs", force: :cascade do |t|
    t.bigint "byte_size", null: false
    t.string "checksum"
    t.string "content_type"
    t.datetime "created_at", null: false
    t.string "filename", null: false
    t.string "key", null: false
    t.text "metadata"
    t.string "service_name", null: false
    t.index ["key"], name: "index_active_storage_blobs_on_key", unique: true
  end

  create_table "active_storage_variant_records", force: :cascade do |t|
    t.bigint "blob_id", null: false
    t.string "variation_digest", null: false
    t.index ["blob_id", "variation_digest"], name: "index_active_storage_variant_records_uniqueness", unique: true
  end

  create_table "activities", id: :serial, force: :cascade do |t|
    t.datetime "created_at", precision: nil, null: false
    t.string "key"
    t.integer "owner_id"
    t.string "owner_type"
    t.text "parameters"
    t.integer "recipient_id"
    t.string "recipient_type"
    t.integer "trackable_id"
    t.string "trackable_type"
    t.datetime "updated_at", precision: nil, null: false
    t.index ["owner_id", "owner_type"], name: "index_activities_on_owner_id_and_owner_type"
    t.index ["owner_type", "owner_id"], name: "index_activities_on_owner_type_and_owner_id"
    t.index ["recipient_id", "recipient_type"], name: "index_activities_on_recipient_id_and_recipient_type"
    t.index ["recipient_type", "recipient_id"], name: "index_activities_on_recipient_type_and_recipient_id"
    t.index ["trackable_id", "trackable_type"], name: "index_activities_on_trackable_id_and_trackable_type"
    t.index ["trackable_type", "trackable_id"], name: "index_activities_on_trackable_type_and_trackable_id"
  end

  create_table "agenda_item_notes", force: :cascade do |t|
    t.bigint "agenda_item_id", null: false
    t.datetime "created_at", null: false
    t.bigint "gathering_id", null: false
    t.datetime "updated_at", null: false
    t.index ["agenda_item_id", "gathering_id"], name: "index_agenda_item_notes_on_agenda_item_id_and_gathering_id", unique: true
    t.index ["agenda_item_id"], name: "index_agenda_item_notes_on_agenda_item_id"
    t.index ["gathering_id"], name: "index_agenda_item_notes_on_gathering_id"
  end

  create_table "agenda_items", force: :cascade do |t|
    t.bigint "author_id", null: false
    t.bigint "carrier_id"
    t.boolean "completed", default: false, null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "gathering_id", null: false
    t.integer "list", default: 0, null: false
    t.integer "position", default: 0, null: false
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.index ["author_id"], name: "index_agenda_items_on_author_id"
    t.index ["carrier_id"], name: "index_agenda_items_on_carrier_id"
    t.index ["gathering_id", "list", "position"], name: "index_agenda_items_on_gathering_id_and_list_and_position"
    t.index ["gathering_id", "position"], name: "index_agenda_items_on_gathering_id_and_position"
    t.index ["gathering_id"], name: "index_agenda_items_on_gathering_id"
  end

  create_table "airbnb_reservations", force: :cascade do |t|
    t.bigint "lodging_id", null: false
    t.string "external_id", null: false
    t.string "code"
    t.date "from_date", null: false
    t.date "to_date", null: false
    t.string "url"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["from_date"], name: "index_airbnb_reservations_on_from_date"
    t.index ["lodging_id", "external_id"], name: "index_airbnb_reservations_on_lodging_id_and_external_id", unique: true
    t.index ["lodging_id"], name: "index_airbnb_reservations_on_lodging_id"
  end

  create_table "allocation_rules", force: :cascade do |t|
    t.integer "accepted_count", default: 0, null: false
    t.boolean "active", default: true, null: false
    t.bigint "analytic_account_id"
    t.bigint "cash_account_id"
    t.string "communication_contains"
    t.integer "confidence", default: 80, null: false
    t.string "counterparty_iban"
    t.string "counterparty_name_contains"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "direction"
    t.bigint "event_id"
    t.bigint "general_account_id", null: false
    t.string "label", null: false
    t.bigint "legal_entity_id", null: false
    t.bigint "max_amount_cents"
    t.bigint "min_amount_cents"
    t.integer "position", default: 0, null: false
    t.integer "rejected_count", default: 0, null: false
    t.bigint "team_id"
    t.string "transaction_code"
    t.datetime "updated_at", null: false
    t.index ["analytic_account_id"], name: "index_allocation_rules_on_analytic_account_id"
    t.index ["cash_account_id"], name: "index_allocation_rules_on_cash_account_id"
    t.index ["deleted_at"], name: "index_allocation_rules_on_deleted_at"
    t.index ["event_id"], name: "index_allocation_rules_on_event_id"
    t.index ["general_account_id"], name: "index_allocation_rules_on_general_account_id"
    t.index ["legal_entity_id"], name: "index_allocation_rules_on_legal_entity_id"
    t.index ["position"], name: "index_allocation_rules_on_position"
    t.index ["team_id"], name: "index_allocation_rules_on_team_id"
  end

  create_table "allocation_suggestions", force: :cascade do |t|
    t.bigint "allocation_rule_id"
    t.bigint "amount_cents", null: false
    t.bigint "analytic_account_id"
    t.bigint "cash_entry_id", null: false
    t.integer "confidence", default: 50, null: false
    t.datetime "created_at", null: false
    t.datetime "decided_at"
    t.string "decided_by"
    t.datetime "deleted_at"
    t.bigint "event_id"
    t.bigint "general_account_id", null: false
    t.bigint "legal_entity_id", null: false
    t.text "rationale", null: false
    t.string "source", default: "rule", null: false
    t.string "status", default: "pending", null: false
    t.bigint "team_id"
    t.datetime "updated_at", null: false
    t.index ["allocation_rule_id"], name: "index_allocation_suggestions_on_allocation_rule_id"
    t.index ["analytic_account_id"], name: "index_allocation_suggestions_on_analytic_account_id"
    t.index ["cash_entry_id", "status"], name: "index_allocation_suggestions_on_cash_entry_id_and_status"
    t.index ["cash_entry_id"], name: "index_allocation_suggestions_on_cash_entry_id"
    t.index ["cash_entry_id"], name: "index_one_pending_suggestion_per_entry", unique: true, where: "(((status)::text = 'pending'::text) AND (deleted_at IS NULL))"
    t.index ["deleted_at"], name: "index_allocation_suggestions_on_deleted_at"
    t.index ["event_id"], name: "index_allocation_suggestions_on_event_id"
    t.index ["general_account_id"], name: "index_allocation_suggestions_on_general_account_id"
    t.index ["legal_entity_id"], name: "index_allocation_suggestions_on_legal_entity_id"
    t.index ["team_id"], name: "index_allocation_suggestions_on_team_id"
  end

  create_table "analytic_accounts", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.string "code", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "name", null: false
    t.bigint "team_id"
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_analytic_accounts_on_code", unique: true
    t.index ["deleted_at"], name: "index_analytic_accounts_on_deleted_at"
    t.index ["team_id"], name: "index_analytic_accounts_on_team_id"
  end

  create_table "approved_balances", force: :cascade do |t|
    t.bigint "approved_statement_id", null: false
    t.bigint "general_account_id", null: false
    t.bigint "balance_cents", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["approved_statement_id", "general_account_id"], name: "index_approved_balances_one_per_account", unique: true
    t.index ["general_account_id"], name: "index_approved_balances_on_general_account_id"
  end

  create_table "approved_statements", force: :cascade do |t|
    t.bigint "fiscal_year_id", null: false
    t.string "source", null: false
    t.date "approved_on"
    t.text "note"
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["fiscal_year_id"], name: "index_approved_statements_one_per_year", unique: true, where: "(deleted_at IS NULL)"
  end

  create_table "bar_consumptions", force: :cascade do |t|
    t.bigint "catalog_item_id", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "label", null: false
    t.integer "price_cents", null: false
    t.integer "quantity", null: false
    t.bigint "stay_id", null: false
    t.integer "unit_price_cents", null: false
    t.datetime "updated_at", null: false
    t.index ["catalog_item_id"], name: "index_bar_consumptions_on_catalog_item_id"
    t.index ["deleted_at"], name: "index_bar_consumptions_on_deleted_at"
    t.index ["stay_id", "catalog_item_id"], name: "index_bar_consumptions_on_stay_and_item_live", unique: true, where: "(deleted_at IS NULL)"
    t.index ["stay_id"], name: "index_bar_consumptions_on_stay_id"
  end

  create_table "batch_cooking_cooks", force: :cascade do |t|
    t.bigint "batch_cooking_session_id", null: false
    t.datetime "created_at", null: false
    t.bigint "human_id", null: false
    t.decimal "portions", precision: 12, scale: 3, default: "0.0", null: false
    t.datetime "updated_at", null: false
    t.index ["batch_cooking_session_id", "human_id"], name: "index_bc_cooks_unique", unique: true
    t.index ["batch_cooking_session_id"], name: "index_bc_cooks_on_session"
    t.index ["human_id"], name: "index_batch_cooking_cooks_on_human_id"
    t.check_constraint "portions >= 0::numeric", name: "bc_cooks_portions_not_negative"
  end

  create_table "batch_cooking_servings", force: :cascade do |t|
    t.bigint "batch_cooking_session_id", null: false
    t.datetime "created_at", null: false
    t.bigint "member_account_id", null: false
    t.integer "people", null: false
    t.datetime "updated_at", null: false
    t.index ["batch_cooking_session_id", "member_account_id"], name: "index_bc_servings_unique", unique: true
    t.index ["batch_cooking_session_id"], name: "index_bc_servings_on_session"
    t.index ["member_account_id"], name: "index_batch_cooking_servings_on_member_account_id"
    t.check_constraint "people > 0", name: "bc_servings_people_positive"
  end

  create_table "batch_cooking_sessions", force: :cascade do |t|
    t.date "cooked_on", null: false
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.datetime "deleted_at"
    t.string "label"
    t.integer "meals_count", default: 5, null: false
    t.text "notes"
    t.integer "total_portions", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["cooked_on"], name: "index_batch_cooking_sessions_on_cooked_on"
    t.index ["created_by_id"], name: "index_batch_cooking_sessions_on_created_by_id"
    t.index ["deleted_at"], name: "index_batch_cooking_sessions_on_deleted_at"
  end

  create_table "bioindicator_species", force: :cascade do |t|
    t.string "agronomy"
    t.text "biotope_primary"
    t.text "biotope_secondary"
    t.text "common_names"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.text "description"
    t.string "ecology"
    t.string "family"
    t.text "indicator_traits"
    t.jsonb "indicators", default: [], null: false
    t.string "latin_name", null: false
    t.string "name", null: false
    t.text "notes"
    t.datetime "updated_at", null: false
    t.index "lower((latin_name)::text)", name: "index_bioindicator_species_on_lower_latin_name_alive", unique: true, where: "(deleted_at IS NULL)"
    t.index ["deleted_at"], name: "index_bioindicator_species_on_deleted_at"
  end

  create_table "booking_page_views", force: :cascade do |t|
    t.bigint "booking_id", null: false
    t.datetime "created_at", null: false
    t.string "ip_address"
    t.datetime "updated_at", null: false
    t.string "user_agent"
    t.index ["booking_id"], name: "index_booking_page_views_on_booking_id"
  end

  create_table "bookings", force: :cascade do |t|
    t.integer "adults"
    t.integer "babies", default: 0
    t.boolean "bedsheets"
    t.string "booking_type"
    t.integer "children"
    t.text "comments"
    t.string "contract_status"
    t.datetime "created_at", null: false
    t.datetime "deleted_at", precision: nil
    t.string "departure_time"
    t.string "email"
    t.string "estimated_arrival"
    t.string "firstname"
    t.date "from_date"
    t.string "group_name"
    t.string "invoice_status"
    t.string "lastname"
    t.bigint "lodging_id"
    t.text "notes"
    t.boolean "option_babysitting"
    t.boolean "option_bread"
    t.boolean "option_discgolf"
    t.boolean "option_partyhall"
    t.boolean "option_pizza_party"
    t.string "payment_method"
    t.string "payment_status"
    t.string "phone"
    t.string "platform"
    t.integer "price_cents"
    t.text "public_notes"
    t.integer "shown_price_cents", default: 0, null: false
    t.string "status"
    t.string "tier"
    t.date "to_date"
    t.string "token"
    t.boolean "towels"
    t.datetime "updated_at", null: false
    t.boolean "wifi", default: false
    t.index ["lodging_id"], name: "index_bookings_on_lodging_id"
  end

  create_table "budget_lines", force: :cascade do |t|
    t.bigint "amount_cents", default: 0, null: false
    t.datetime "created_at", null: false
    t.bigint "general_account_id", null: false
    t.bigint "legal_entity_id", null: false
    t.bigint "team_id"
    t.datetime "updated_at", null: false
    t.integer "year", null: false
    t.index "year, legal_entity_id, COALESCE(team_id, (0)::bigint), general_account_id", name: "index_budget_lines_unique_cell", unique: true
    t.index ["general_account_id"], name: "index_budget_lines_on_general_account_id"
    t.index ["legal_entity_id"], name: "index_budget_lines_on_legal_entity_id"
    t.index ["team_id"], name: "index_budget_lines_on_team_id"
  end

  create_table "bundles", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "name"
    t.integer "position"
    t.bigint "project_id"
    t.bigint "team_id"
    t.datetime "updated_at", null: false
    t.index ["project_id"], name: "index_bundles_on_project_id"
    t.index ["team_id"], name: "index_bundles_on_team_id"
  end

  create_table "camping_bookings", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "email"
    t.string "firstname"
    t.date "from_date"
    t.string "group_name"
    t.string "kind", default: "tente", null: false
    t.string "lastname"
    t.text "notes"
    t.integer "people", default: 1, null: false
    t.string "phone"
    t.integer "price_cents"
    t.string "status"
    t.date "to_date"
    t.string "token"
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_camping_bookings_on_deleted_at"
    t.index ["from_date", "to_date"], name: "index_camping_bookings_on_from_date_and_to_date"
  end

  create_table "carrier_statement_lines", force: :cascade do |t|
    t.bigint "carrier_statement_id", null: false
    t.datetime "created_at", null: false
    t.bigint "experience_booking_id"
    t.integer "fee_cents", default: 0, null: false
    t.string "label"
    t.date "occurred_on"
    t.datetime "updated_at", null: false
    t.bigint "meal_order_id"
    t.index ["carrier_statement_id"], name: "index_carrier_statement_lines_on_carrier_statement_id"
    t.index ["experience_booking_id"], name: "index_carrier_statement_lines_on_booking_unique", unique: true
    t.index ["experience_booking_id"], name: "index_carrier_statement_lines_on_experience_booking_id"
    t.index ["meal_order_id"], name: "index_carrier_statement_lines_on_meal_order_id", unique: true
    t.check_constraint "num_nonnulls(experience_booking_id, meal_order_id) = 1", name: "carrier_statement_lines_one_source"
  end

  create_table "carrier_statements", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "human_id", null: false
    t.datetime "issued_at"
    t.date "paid_on"
    t.date "period_from", null: false
    t.date "period_to", null: false
    t.datetime "posted_at"
    t.datetime "sent_at"
    t.string "status", default: "draft", null: false
    t.bigint "third_party_id"
    t.string "token", null: false
    t.integer "total_fee_cents", default: 0, null: false
    t.datetime "updated_at", null: false
    t.decimal "vat_rate", precision: 5, scale: 2, default: "0.0", null: false
    t.integer "vat_cents", default: 0, null: false
    t.bigint "purchase_invoice_id"
    t.index ["deleted_at"], name: "index_carrier_statements_on_deleted_at"
    t.index ["human_id"], name: "index_carrier_statements_on_human_id"
    t.index ["purchase_invoice_id"], name: "index_carrier_statements_on_purchase_invoice_id"
    t.index ["status"], name: "index_carrier_statements_on_status"
    t.index ["third_party_id"], name: "index_carrier_statements_on_third_party_id"
    t.index ["token"], name: "index_carrier_statements_on_token", unique: true
  end

  create_table "cash_accounts", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "general_account_id", null: false
    t.string "iban"
    t.string "kind", null: false
    t.bigint "legal_entity_id", null: false
    t.string "name", null: false
    t.string "stripe_account_key"
    t.string "stripe_mode", default: "per_payout", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_cash_accounts_on_deleted_at"
    t.index ["general_account_id"], name: "index_cash_accounts_on_general_account_id"
    t.index ["legal_entity_id"], name: "index_cash_accounts_on_legal_entity_id"
    t.index ["name"], name: "index_cash_accounts_on_name", unique: true
    t.index ["stripe_account_key"], name: "index_cash_accounts_on_stripe_account_key", unique: true, where: "(stripe_account_key IS NOT NULL)"
  end

  create_table "cash_allocations", force: :cascade do |t|
    t.bigint "amount_cents", null: false
    t.bigint "analytic_account_id"
    t.bigint "cash_entry_id", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "document_id"
    t.string "document_type"
    t.bigint "general_account_id", null: false
    t.string "label"
    t.bigint "legal_entity_id", null: false
    t.bigint "team_id"
    t.bigint "third_party_id"
    t.datetime "updated_at", null: false
    t.index ["analytic_account_id"], name: "index_cash_allocations_on_analytic_account_id"
    t.index ["cash_entry_id"], name: "index_cash_allocations_on_cash_entry_id"
    t.index ["deleted_at"], name: "index_cash_allocations_on_deleted_at"
    t.index ["document_type", "document_id"], name: "index_cash_allocations_on_document_type_and_document_id"
    t.index ["general_account_id"], name: "index_cash_allocations_on_general_account_id"
    t.index ["legal_entity_id"], name: "index_cash_allocations_on_legal_entity_id"
    t.index ["team_id"], name: "index_cash_allocations_on_team_id"
    t.index ["third_party_id"], name: "index_cash_allocations_on_third_party_id"
    t.check_constraint "amount_cents <> 0", name: "cash_allocations_non_zero"
  end

  create_table "cash_counts", force: :cascade do |t|
    t.bigint "adjustment_cash_entry_id"
    t.bigint "cash_account_id", null: false
    t.text "comment"
    t.bigint "counted_by_id"
    t.integer "counted_cents", default: 0, null: false
    t.date "counted_on", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.jsonb "denominations", default: {}, null: false
    t.integer "difference_cents", default: 0, null: false
    t.integer "expected_cents", default: 0, null: false
    t.string "resolution"
    t.string "status", default: "draft", null: false
    t.datetime "updated_at", null: false
    t.datetime "validated_at"
    t.index ["adjustment_cash_entry_id"], name: "index_cash_counts_on_adjustment_cash_entry_id"
    t.index ["cash_account_id", "counted_on"], name: "index_cash_counts_on_cash_account_id_and_counted_on"
    t.index ["cash_account_id"], name: "index_cash_counts_on_cash_account_id"
    t.index ["counted_by_id"], name: "index_cash_counts_on_counted_by_id"
    t.index ["deleted_at"], name: "index_cash_counts_on_deleted_at"
  end

  create_table "cash_entries", force: :cascade do |t|
    t.datetime "allocated_at"
    t.bigint "amount_cents", null: false
    t.bigint "cash_account_id", null: false
    t.bigint "cash_motif_id"
    t.string "communication"
    t.bigint "consignor_id"
    t.string "counterparty_iban"
    t.string "counterparty_name"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.date "entry_date", null: false
    t.string "excluded_reason"
    t.string "external_ref"
    t.string "fingerprint"
    t.datetime "jev_checked_at"
    t.string "label", null: false
    t.text "notes"
    t.bigint "source_id"
    t.string "source_type"
    t.string "statement_ref"
    t.string "status", default: "pending", null: false
    t.string "transaction_code"
    t.datetime "updated_at", null: false
    t.date "value_date"
    t.index "translate(lower((COALESCE(communication, ''::character varying))::text), 'àâäáãåçèéêëìíîïñòóôöõùúûüýÿ'::text, 'aaaaaaceeeeiiiinooooouuuuyy'::text) gin_trgm_ops", name: "index_cash_entries_on_communication_trgm", using: :gin
    t.index "translate(lower((COALESCE(counterparty_name, ''::character varying))::text), 'àâäáãåçèéêëìíîïñòóôöõùúûüýÿ'::text, 'aaaaaaceeeeiiiinooooouuuuyy'::text) gin_trgm_ops", name: "index_cash_entries_on_counterparty_name_trgm", using: :gin
    t.index "translate(lower((COALESCE(label, ''::character varying))::text), 'àâäáãåçèéêëìíîïñòóôöõùúûüýÿ'::text, 'aaaaaaceeeeiiiinooooouuuuyy'::text) gin_trgm_ops", name: "index_cash_entries_on_label_trgm", using: :gin
    t.index ["cash_account_id", "external_ref"], name: "index_cash_entries_on_external_ref", unique: true, where: "(external_ref IS NOT NULL)"
    t.index ["cash_account_id", "fingerprint"], name: "index_cash_entries_on_fingerprint", unique: true, where: "(fingerprint IS NOT NULL)"
    t.index ["cash_account_id"], name: "index_cash_entries_on_cash_account_id"
    t.index ["cash_motif_id"], name: "index_cash_entries_on_cash_motif_id"
    t.index ["consignor_id"], name: "index_cash_entries_on_consignor_id"
    t.index ["deleted_at"], name: "index_cash_entries_on_deleted_at"
    t.index ["entry_date"], name: "index_cash_entries_on_entry_date"
    t.index ["source_type", "source_id"], name: "index_cash_entries_on_source"
    t.index ["status"], name: "index_cash_entries_on_status"
    t.index ["transaction_code"], name: "index_cash_entries_on_transaction_code"
    t.check_constraint "amount_cents <> 0", name: "cash_entries_non_zero"
  end

  create_table "cash_motifs", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "direction", default: "both", null: false
    t.bigint "general_account_id", null: false
    t.string "label", null: false
    t.bigint "legal_entity_id", null: false
    t.integer "position", default: 0, null: false
    t.bigint "team_id"
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_cash_motifs_on_deleted_at"
    t.index ["general_account_id"], name: "index_cash_motifs_on_general_account_id"
    t.index ["legal_entity_id"], name: "index_cash_motifs_on_legal_entity_id"
    t.index ["position", "id"], name: "index_cash_motifs_on_position_and_id"
    t.index ["team_id"], name: "index_cash_motifs_on_team_id"
  end

  create_table "cash_sheet_photos", force: :cascade do |t|
    t.bigint "cash_account_id", null: false
    t.date "month", null: false
    t.bigint "uploaded_by_id"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["cash_account_id", "month"], name: "index_cash_sheet_photos_on_cash_account_id_and_month", unique: true
    t.index ["cash_account_id"], name: "index_cash_sheet_photos_on_cash_account_id"
    t.index ["uploaded_by_id"], name: "index_cash_sheet_photos_on_uploaded_by_id"
  end

  create_table "catalog_items", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.string "category"
    t.string "channel", null: false
    t.bigint "consignor_id"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "name", null: false
    t.string "reference"
    t.string "unit", default: "piece", null: false
    t.datetime "updated_at", null: false
    t.index ["channel", "name"], name: "index_catalog_items_on_channel_and_name"
    t.index ["consignor_id"], name: "index_catalog_items_on_consignor_id"
    t.index ["deleted_at"], name: "index_catalog_items_on_deleted_at"
  end

  create_table "catalog_prices", force: :cascade do |t|
    t.date "active_from", null: false
    t.date "active_until"
    t.bigint "catalog_item_id", null: false
    t.datetime "created_at", null: false
    t.integer "member_price_cents", null: false
    t.string "note"
    t.integer "public_price_cents"
    t.integer "purchase_price_cents"
    t.integer "reference_price_cents"
    t.bigint "third_party_id"
    t.datetime "updated_at", null: false
    t.index ["catalog_item_id", "active_from"], name: "index_catalog_prices_on_catalog_item_id_and_active_from", unique: true
    t.index ["catalog_item_id"], name: "index_catalog_prices_on_catalog_item_id"
    t.index ["third_party_id"], name: "index_catalog_prices_on_third_party_id"
  end

  create_table "chat_conversations", force: :cascade do |t|
    t.string "kind", null: false
    t.string "name"
    t.string "about"
    t.string "access_roles", default: [], null: false, array: true
    t.bigint "creator_id"
    t.string "ping_key"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["creator_id"], name: "index_chat_conversations_on_creator_id"
    t.index ["ping_key"], name: "index_chat_conversations_on_ping_key", unique: true
  end

  create_table "chat_files", force: :cascade do |t|
    t.bigint "message_id", null: false
    t.string "name", null: false
    t.string "kind", null: false
    t.integer "position", default: 0, null: false
    t.integer "width"
    t.integer "height"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["message_id"], name: "index_chat_files_on_message_id"
  end

  create_table "chat_memberships", force: :cascade do |t|
    t.bigint "conversation_id", null: false
    t.bigint "user_id", null: false
    t.boolean "favorite", default: false, null: false
    t.string "notify", default: "all", null: false
    t.bigint "last_read_id", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["conversation_id", "user_id"], name: "index_chat_memberships_on_conversation_id_and_user_id", unique: true
    t.index ["user_id"], name: "index_chat_memberships_on_user_id"
  end

  create_table "chat_messages", force: :cascade do |t|
    t.bigint "conversation_id", null: false
    t.bigint "author_id"
    t.bigint "parent_id"
    t.boolean "also_in_channel", default: false, null: false
    t.text "body_html", default: "", null: false
    t.text "body_text", default: "", null: false
    t.bigint "mentions", default: [], null: false, array: true
    t.boolean "mentions_all", default: false, null: false
    t.string "client_key"
    t.datetime "edited_at"
    t.datetime "deleted_at"
    t.datetime "touched_at", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["author_id", "client_key"], name: "index_chat_messages_on_author_id_and_client_key", unique: true, where: "(client_key IS NOT NULL)"
    t.index ["author_id"], name: "index_chat_messages_on_author_id"
    t.index ["conversation_id", "id"], name: "index_chat_messages_on_conversation_id_and_id"
    t.index ["parent_id", "id"], name: "index_chat_messages_on_parent_id_and_id"
    t.index ["touched_at"], name: "index_chat_messages_on_touched_at"
  end

  create_table "chat_reactions", force: :cascade do |t|
    t.bigint "message_id", null: false
    t.bigint "user_id", null: false
    t.string "emoji", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["message_id", "user_id", "emoji"], name: "index_chat_reactions_on_message_id_and_user_id_and_emoji", unique: true
    t.index ["user_id"], name: "index_chat_reactions_on_user_id"
  end

  create_table "chat_saved_messages", force: :cascade do |t|
    t.bigint "message_id", null: false
    t.bigint "user_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["message_id"], name: "index_chat_saved_messages_on_message_id"
    t.index ["user_id", "message_id"], name: "index_chat_saved_messages_on_user_id_and_message_id", unique: true
  end

  create_table "chat_thread_follows", force: :cascade do |t|
    t.bigint "message_id", null: false
    t.bigint "user_id", null: false
    t.bigint "last_read_id", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["message_id"], name: "index_chat_thread_follows_on_message_id"
    t.index ["user_id", "message_id"], name: "index_chat_thread_follows_on_user_id_and_message_id", unique: true
  end

  create_table "coda_imports", force: :cascade do |t|
    t.text "content", null: false
    t.datetime "created_at", null: false
    t.date "creation_date"
    t.datetime "deleted_at"
    t.integer "entries_count", default: 0, null: false
    t.string "file_reference"
    t.string "filename", null: false
    t.datetime "imported_at"
    t.text "report"
    t.string "sha256", null: false
    t.integer "statements_count", default: 0, null: false
    t.string "status", default: "pending", null: false
    t.datetime "updated_at", null: false
    t.string "whodunnit"
    t.index ["deleted_at"], name: "index_coda_imports_on_deleted_at"
    t.index ["sha256"], name: "index_coda_imports_on_sha256", unique: true
  end

  create_table "coda_statements", force: :cascade do |t|
    t.bigint "cash_account_id", null: false
    t.bigint "coda_import_id", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.integer "entries_count", default: 0, null: false
    t.bigint "new_balance_cents", null: false
    t.date "new_balance_date"
    t.bigint "old_balance_cents", null: false
    t.date "old_balance_date"
    t.integer "period_year", null: false
    t.string "sequence_number", null: false
    t.datetime "updated_at", null: false
    t.index ["cash_account_id"], name: "index_coda_statements_on_cash_account_id"
    t.index ["coda_import_id", "cash_account_id", "sequence_number"], name: "index_coda_statements_on_import_and_sequence", unique: true
    t.index ["coda_import_id"], name: "index_coda_statements_on_coda_import_id"
    t.index ["deleted_at"], name: "index_coda_statements_on_deleted_at"
  end

  create_table "comments", force: :cascade do |t|
    t.bigint "author_id", null: false
    t.bigint "commentable_id", null: false
    t.string "commentable_type", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.datetime "updated_at", null: false
    t.index ["author_id"], name: "index_comments_on_author_id"
    t.index ["commentable_type", "commentable_id", "created_at"], name: "index_comments_on_commentable_and_created_at"
    t.index ["commentable_type", "commentable_id"], name: "index_comments_on_commentable"
    t.index ["deleted_at"], name: "index_comments_on_deleted_at"
  end

  create_table "compliance_deadlines", force: :cascade do |t|
    t.bigint "compliance_obligation_id", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "done_by_user_id"
    t.date "done_on"
    t.date "due_on", null: false
    t.date "last_reminded_on"
    t.string "last_reminder_stage"
    t.text "note"
    t.date "period_start", null: false
    t.bigint "purchase_invoice_id"
    t.string "status", default: "todo", null: false
    t.datetime "updated_at", null: false
    t.index ["compliance_obligation_id", "period_start"], name: "index_compliance_deadlines_on_obligation_and_period", unique: true, where: "(deleted_at IS NULL)"
    t.index ["compliance_obligation_id"], name: "index_compliance_deadlines_on_compliance_obligation_id"
    t.index ["deleted_at"], name: "index_compliance_deadlines_on_deleted_at"
    t.index ["done_by_user_id"], name: "index_compliance_deadlines_on_done_by_user_id"
    t.index ["due_on"], name: "index_compliance_deadlines_on_due_on"
    t.index ["purchase_invoice_id"], name: "index_compliance_deadlines_on_purchase_invoice_id"
  end

  create_table "compliance_obligations", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.string "covers", default: "previous", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.date "ends_on"
    t.date "first_due_on", null: false
    t.string "frequency", default: "yearly", null: false
    t.text "instructions"
    t.bigint "legal_entity_id", null: false
    t.boolean "payment", default: false, null: false
    t.bigint "responsible_user_id"
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_compliance_obligations_on_deleted_at"
    t.index ["legal_entity_id", "title"], name: "index_compliance_obligations_on_entity_and_title", unique: true, where: "(deleted_at IS NULL)"
    t.index ["legal_entity_id"], name: "index_compliance_obligations_on_legal_entity_id"
    t.index ["responsible_user_id"], name: "index_compliance_obligations_on_responsible_user_id"
  end

  create_table "consignment_report_lines", force: :cascade do |t|
    t.integer "amount_cents", default: 0, null: false
    t.bigint "catalog_item_id"
    t.bigint "consignment_report_id", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "label", null: false
    t.string "payment_method"
    t.integer "position", default: 0, null: false
    t.integer "quantity", default: 1, null: false
    t.integer "unit_price_cents", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["catalog_item_id"], name: "index_consignment_lines_on_catalog_item"
    t.index ["consignment_report_id"], name: "index_consignment_lines_on_report"
    t.index ["deleted_at"], name: "index_consignment_lines_on_deleted_at"
  end

  create_table "consignment_reports", force: :cascade do |t|
    t.integer "commission_cents", default: 0, null: false
    t.integer "commission_percent"
    t.bigint "consignor_id", null: false
    t.datetime "created_at", null: false
    t.datetime "declared_at"
    t.datetime "deleted_at"
    t.integer "gross_cents", default: 0, null: false
    t.bigint "legal_entity_id"
    t.integer "net_cents", default: 0, null: false
    t.text "notes"
    t.date "period_month", null: false
    t.datetime "posted_at"
    t.bigint "purchase_invoice_id"
    t.datetime "requested_at"
    t.date "settled_on"
    t.string "sheet_numbers"
    t.string "status", default: "requested", null: false
    t.string "token", null: false
    t.datetime "updated_at", null: false
    t.datetime "verified_at"
    t.bigint "verified_by_id"
    t.index ["consignor_id", "period_month"], name: "index_consignment_reports_on_consignor_and_month", unique: true, where: "(deleted_at IS NULL)"
    t.index ["consignor_id"], name: "index_consignment_reports_on_consignor_id"
    t.index ["deleted_at"], name: "index_consignment_reports_on_deleted_at"
    t.index ["legal_entity_id"], name: "index_consignment_reports_on_legal_entity_id"
    t.index ["purchase_invoice_id"], name: "index_consignment_reports_on_purchase_invoice_id"
    t.index ["token"], name: "index_consignment_reports_on_token", unique: true
    t.index ["verified_by_id"], name: "index_consignment_reports_on_verified_by_id"
  end

  create_table "consignors", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.integer "commission_percent", default: 20, null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "email"
    t.date "ends_on"
    t.bigint "human_id"
    t.text "iban"
    t.string "name", null: false
    t.text "notes"
    t.boolean "portal_enabled", default: false, null: false
    t.string "settlement_mode", default: "transfer", null: false
    t.integer "sheets_printed_count", default: 0, null: false
    t.date "starts_on"
    t.string "tagline"
    t.bigint "third_party_id"
    t.datetime "updated_at", null: false
    t.index ["active"], name: "index_consignors_on_active"
    t.index ["deleted_at"], name: "index_consignors_on_deleted_at"
    t.index ["human_id"], name: "index_consignors_on_human_id"
    t.index ["third_party_id"], name: "index_consignors_on_third_party_id"
  end

  create_table "coworking_packs", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "customer_id", null: false
    t.integer "days_total", null: false
    t.datetime "deleted_at"
    t.datetime "expires_at", null: false
    t.datetime "expiry_reminder_sent_at"
    t.string "payment_method", null: false
    t.integer "price_cents", default: 0, null: false
    t.datetime "purchased_at", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id"], name: "index_coworking_packs_on_customer_id"
    t.index ["deleted_at"], name: "index_coworking_packs_on_deleted_at"
    t.index ["expires_at"], name: "index_coworking_packs_on_expires_at"
  end

  create_table "coworking_reservations", force: :cascade do |t|
    t.bigint "coworking_pack_id", null: false
    t.datetime "created_at", null: false
    t.bigint "customer_id", null: false
    t.date "date", null: false
    t.datetime "deleted_at"
    t.datetime "updated_at", null: false
    t.index ["coworking_pack_id"], name: "index_coworking_reservations_on_coworking_pack_id"
    t.index ["customer_id"], name: "index_coworking_reservations_on_customer_id"
    t.index ["date"], name: "index_coworking_reservations_on_date"
    t.index ["deleted_at"], name: "index_coworking_reservations_on_deleted_at"
  end

  create_table "customer_bank_accounts", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "customer_id", null: false
    t.datetime "deleted_at"
    t.string "holder_name"
    t.string "iban", null: false
    t.datetime "last_matched_at"
    t.integer "matches_count", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id"], name: "index_customer_bank_accounts_on_customer_id"
    t.index ["deleted_at"], name: "index_customer_bank_accounts_on_deleted_at"
    t.index ["iban", "customer_id"], name: "index_customer_bank_accounts_on_iban_and_customer_id", unique: true
  end

  create_table "customers", force: :cascade do |t|
    t.string "address_city"
    t.string "address_country"
    t.string "address_line"
    t.string "address_zip"
    t.datetime "created_at", null: false
    t.string "customer_type", default: "individual", null: false
    t.datetime "deleted_at"
    t.citext "email"
    t.string "first_name"
    t.bigint "human_id"
    t.boolean "internal", default: false, null: false
    t.string "language", default: "fr", null: false
    t.string "last_name"
    t.boolean "marketing_consent", default: false, null: false
    t.boolean "nps_eligible", default: false, null: false
    t.string "organization_name"
    t.string "peppol_id"
    t.string "phone"
    t.string "stripe_customer_id"
    t.datetime "updated_at", null: false
    t.string "vat_number"
    t.index ["customer_type"], name: "index_customers_on_customer_type"
    t.index ["email"], name: "index_customers_on_email_unique_live", unique: true, where: "(deleted_at IS NULL)"
    t.index ["human_id"], name: "index_customers_on_human_id"
  end

  create_table "cycle_actions", force: :cascade do |t|
    t.decimal "actual_hours", precision: 5, scale: 2, default: "0.0", null: false
    t.datetime "archived_at"
    t.integer "category", default: 0, null: false
    t.boolean "completed", default: false
    t.integer "completed_occurrences", default: 0, null: false
    t.bigint "copied_from_id"
    t.datetime "created_at", null: false
    t.bigint "cycle_id"
    t.integer "deferral_count", default: 0, null: false
    t.bigint "deferred_from_id"
    t.bigint "delegate_to_human_id"
    t.datetime "deleted_at"
    t.boolean "economic", default: false, null: false
    t.decimal "hours", precision: 5, scale: 2
    t.bigint "human_id", null: false
    t.string "label", null: false
    t.integer "occurrences", default: 1, null: false
    t.integer "outcome"
    t.integer "position", default: 0, null: false
    t.bigint "team_id"
    t.decimal "unit_hours", precision: 5, scale: 2
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_cycle_actions_on_category"
    t.index ["completed"], name: "index_cycle_actions_on_completed"
    t.index ["copied_from_id"], name: "index_cycle_actions_on_copied_from_id", unique: true, where: "(deleted_at IS NULL)"
    t.index ["cycle_id", "human_id"], name: "index_cycle_actions_on_cycle_id_and_human_id"
    t.index ["cycle_id"], name: "index_cycle_actions_on_cycle_id"
    t.index ["deferred_from_id"], name: "index_cycle_actions_on_deferred_from_id"
    t.index ["delegate_to_human_id"], name: "index_cycle_actions_on_delegate_to_human_id"
    t.index ["economic"], name: "index_cycle_actions_on_economic"
    t.index ["human_id", "archived_at"], name: "index_cycle_actions_on_human_id_and_archived_at"
    t.index ["human_id", "category", "position"], name: "index_cycle_actions_on_human_id_and_category_and_position"
    t.index ["human_id"], name: "index_cycle_actions_on_human_id"
    t.index ["team_id"], name: "index_cycle_actions_on_team_id"
  end

  create_table "cycle_targets", force: :cascade do |t|
    t.datetime "achieved_at"
    t.datetime "created_at", null: false
    t.bigint "cycle_id", null: false
    t.bigint "human_id", null: false
    t.string "label", null: false
    t.integer "position", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["cycle_id"], name: "index_cycle_targets_on_cycle_id"
    t.index ["human_id", "cycle_id", "position"], name: "index_cycle_targets_on_human_id_and_cycle_id_and_position"
    t.index ["human_id"], name: "index_cycle_targets_on_human_id"
  end

  create_table "cycles", force: :cascade do |t|
    t.datetime "closed_at"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.date "end_date", null: false
    t.string "name", null: false
    t.date "start_date", null: false
    t.datetime "updated_at", null: false
    t.index ["start_date", "end_date"], name: "index_cycles_on_start_date_and_end_date"
  end

  create_table "decisions", force: :cascade do |t|
    t.bigint "agenda_item_id"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "gathering_id"
    t.bigint "recorded_by_id", null: false
    t.string "summary", null: false
    t.date "taken_at", null: false
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.bigint "project_id"
    t.bigint "project_topic_id"
    t.index ["agenda_item_id"], name: "index_decisions_on_agenda_item_id"
    t.index ["gathering_id"], name: "index_decisions_on_gathering_id"
    t.index ["project_id"], name: "index_decisions_on_project_id"
    t.index ["project_topic_id"], name: "index_decisions_on_project_topic_id"
    t.index ["recorded_by_id"], name: "index_decisions_on_recorded_by_id"
    t.index ["taken_at"], name: "index_decisions_on_taken_at", order: :desc
  end

  create_table "document_files", force: :cascade do |t|
    t.string "name", null: false
    t.bigint "document_folder_id"
    t.bigint "uploaded_by_id"
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.bigint "ledger_document_id"
    t.index ["deleted_at"], name: "index_document_files_on_deleted_at"
    t.index ["document_folder_id"], name: "index_document_files_on_document_folder_id"
    t.index ["ledger_document_id"], name: "index_document_files_on_ledger_document_id"
    t.index ["uploaded_by_id"], name: "index_document_files_on_uploaded_by_id"
  end

  create_table "document_folders", force: :cascade do |t|
    t.string "name", null: false
    t.bigint "parent_id"
    t.bigint "created_by_id"
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_document_folders_on_created_by_id"
    t.index ["deleted_at"], name: "index_document_folders_on_deleted_at"
    t.index ["parent_id"], name: "index_document_folders_on_parent_id"
  end

  create_table "event_categories", force: :cascade do |t|
    t.string "color"
    t.datetime "created_at", null: false
    t.datetime "deleted_at", precision: nil
    t.string "name"
    t.string "pole"
    t.string "slug"
    t.datetime "updated_at", null: false
    t.index ["slug"], name: "index_event_categories_on_slug", unique: true
  end

  create_table "event_costs", force: :cascade do |t|
    t.integer "amount_cents", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "event_id", null: false
    t.string "kind", default: "other", null: false
    t.string "label", null: false
    t.bigint "source_id"
    t.string "source_type"
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_event_costs_on_deleted_at"
    t.index ["event_id"], name: "index_event_costs_on_event_id"
    t.index ["source_type", "source_id"], name: "index_event_costs_on_source"
  end

  create_table "event_organizers", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "event_id", null: false
    t.bigint "human_id", null: false
    t.datetime "updated_at", null: false
    t.integer "weight", default: 1, null: false
    t.index ["event_id", "human_id"], name: "index_event_organizers_on_event_id_and_human_id", unique: true
    t.index ["event_id"], name: "index_event_organizers_on_event_id"
    t.index ["human_id"], name: "index_event_organizers_on_human_id"
  end

  create_table "event_settlement_lines", force: :cascade do |t|
    t.integer "amount_cents", default: 0, null: false
    t.datetime "created_at", null: false
    t.bigint "event_settlement_id", null: false
    t.bigint "human_id", null: false
    t.date "paid_on"
    t.bigint "purchase_invoice_id"
    t.bigint "third_party_id"
    t.datetime "updated_at", null: false
    t.integer "weight", default: 1, null: false
    t.index ["event_settlement_id", "human_id"], name: "index_event_settlement_lines_on_settlement_and_human", unique: true
    t.index ["event_settlement_id"], name: "index_event_settlement_lines_on_event_settlement_id"
    t.index ["human_id"], name: "index_event_settlement_lines_on_human_id"
    t.index ["purchase_invoice_id"], name: "index_event_settlement_lines_on_purchase_invoice_id"
    t.index ["third_party_id"], name: "index_event_settlement_lines_on_third_party_id"
  end

  create_table "event_settlements", force: :cascade do |t|
    t.integer "base_cents", default: 0, null: false
    t.integer "costs_cents", default: 0, null: false
    t.datetime "created_at", null: false
    t.bigint "event_id", null: false
    t.integer "house_cents", default: 0, null: false
    t.datetime "issued_at"
    t.integer "organizer_share_percent", default: 0, null: false
    t.integer "organizers_cents", default: 0, null: false
    t.datetime "posted_at"
    t.integer "revenue_cents", default: 0, null: false
    t.string "status", default: "issued", null: false
    t.datetime "updated_at", null: false
    t.index ["event_id"], name: "index_event_settlements_on_event_id", unique: true
    t.index ["status"], name: "index_event_settlements_on_status"
  end

  create_table "events", force: :cascade do |t|
    t.integer "attendees"
    t.datetime "created_at", null: false
    t.datetime "deleted_at", precision: nil
    t.datetime "ends_at"
    t.bigint "event_category_id", null: false
    t.string "location"
    t.string "name"
    t.text "notes"
    t.integer "organizer_share_percent"
    t.string "price_text"
    t.datetime "published_at"
    t.integer "sales_amount_cents"
    t.string "slug"
    t.datetime "starts_at"
    t.string "status"
    t.string "summary"
    t.bigint "team_id"
    t.datetime "updated_at", null: false
    t.string "url"
    t.string "video_url"
    t.string "web_page_url"
    t.index ["event_category_id"], name: "index_events_on_event_category_id"
    t.index ["slug"], name: "index_events_on_slug", unique: true
    t.index ["team_id"], name: "index_events_on_team_id"
  end

  create_table "expense_lines", force: :cascade do |t|
    t.bigint "amount_cents", default: 0, null: false
    t.bigint "analytic_account_id"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.decimal "distance_km", precision: 8, scale: 1
    t.string "doc_kind"
    t.bigint "expense_report_id", null: false
    t.bigint "general_account_id"
    t.string "label", null: false
    t.integer "position", default: 0, null: false
    t.bigint "purchase_invoice_id"
    t.integer "rate_cents_per_km"
    t.integer "receipt_number"
    t.boolean "receipt_on_paper", default: false, null: false
    t.date "spent_on", null: false
    t.string "supplier_name"
    t.bigint "team_id"
    t.datetime "updated_at", null: false
    t.index ["analytic_account_id"], name: "index_expense_lines_on_analytic_account_id"
    t.index ["deleted_at"], name: "index_expense_lines_on_deleted_at"
    t.index ["expense_report_id"], name: "index_expense_lines_on_expense_report_id"
    t.index ["general_account_id"], name: "index_expense_lines_on_general_account_id"
    t.index ["purchase_invoice_id"], name: "index_expense_lines_on_purchase_invoice_id"
    t.index ["team_id"], name: "index_expense_lines_on_team_id"
  end

  create_table "expense_reports", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.datetime "deleted_at"
    t.bigint "fiscal_year_id"
    t.bigint "human_id", null: false
    t.string "kind", default: "expenses", null: false
    t.bigint "legal_entity_id", null: false
    t.text "notes"
    t.datetime "paid_notified_at"
    t.date "paid_on"
    t.datetime "posted_at"
    t.date "processed_on"
    t.string "reference"
    t.text "rejection_reason"
    t.integer "sequence_number"
    t.string "status", default: "recorded", null: false
    t.date "submitted_on"
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_expense_reports_on_created_by_id"
    t.index ["deleted_at"], name: "index_expense_reports_on_deleted_at"
    t.index ["fiscal_year_id", "kind", "sequence_number"], name: "index_expense_reports_on_sequence", unique: true
    t.index ["fiscal_year_id"], name: "index_expense_reports_on_fiscal_year_id"
    t.index ["human_id"], name: "index_expense_reports_on_human_id"
    t.index ["legal_entity_id"], name: "index_expense_reports_on_legal_entity_id"
    t.index ["reference"], name: "index_expense_reports_on_reference", unique: true
    t.index ["status"], name: "index_expense_reports_on_status"
  end

  create_table "experience_availabilities", force: :cascade do |t|
    t.date "available_on"
    t.datetime "created_at", null: false
    t.integer "duration_minutes"
    t.bigint "experience_id", null: false
    t.boolean "for_group", default: false, null: false
    t.integer "max_participants"
    t.string "notes"
    t.string "starts_at"
    t.datetime "updated_at", null: false
    t.index ["experience_id"], name: "index_experience_availabilities_on_experience_id"
  end

  create_table "experience_bookings", force: :cascade do |t|
    t.integer "carrier_fee_cents"
    t.datetime "created_at", null: false
    t.integer "duration_minutes"
    t.bigint "experience_availability_id", null: false
    t.text "notes"
    t.string "outcome"
    t.datetime "outcome_recorded_at"
    t.bigint "outcome_recorded_by_id"
    t.integer "participants"
    t.bigint "performed_by_id"
    t.text "refusal_reason"
    t.string "status"
    t.bigint "stay_id", null: false
    t.datetime "updated_at", null: false
    t.index ["experience_availability_id"], name: "index_experience_bookings_on_experience_availability_id"
    t.index ["outcome"], name: "index_experience_bookings_on_outcome"
    t.index ["outcome_recorded_by_id"], name: "index_experience_bookings_on_outcome_recorded_by_id"
    t.index ["performed_by_id"], name: "index_experience_bookings_on_performed_by_id"
    t.index ["stay_id"], name: "index_experience_bookings_on_stay_id"
  end

  create_table "experience_carriers", force: :cascade do |t|
    t.bigint "experience_id", null: false
    t.bigint "human_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["experience_id", "human_id"], name: "index_experience_carriers_on_experience_id_and_human_id", unique: true
    t.index ["human_id"], name: "index_experience_carriers_on_human_id"
  end

  create_table "experiences", force: :cascade do |t|
    t.integer "carrier_hourly_rate_cents"
    t.string "color"
    t.datetime "created_at", null: false
    t.datetime "deleted_at", precision: nil
    t.text "description"
    t.string "duration"
    t.decimal "duration_hours", precision: 4, scale: 2
    t.integer "fixed_price_cents", default: 0
    t.bigint "human_id"
    t.integer "max_participants"
    t.integer "min_participants"
    t.string "name"
    t.string "photo"
    t.integer "price_cents"
    t.datetime "published_at"
    t.string "slug"
    t.string "summary"
    t.bigint "team_id"
    t.datetime "updated_at", null: false
    t.integer "minimum_price_cents"
    t.index ["human_id"], name: "index_experiences_on_human_id"
    t.index ["slug"], name: "index_experiences_on_slug", unique: true
    t.index ["team_id"], name: "index_experiences_on_team_id"
  end

  create_table "fiscal_years", force: :cascade do |t|
    t.datetime "closed_at"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.date "ends_on", null: false
    t.bigint "legal_entity_id", null: false
    t.date "starts_on", null: false
    t.string "status", default: "open", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_fiscal_years_on_deleted_at"
    t.index ["legal_entity_id", "starts_on"], name: "index_fiscal_years_on_legal_entity_id_and_starts_on", unique: true
    t.index ["legal_entity_id"], name: "index_fiscal_years_on_legal_entity_id"
  end

  create_table "fixed_asset_depreciations", force: :cascade do |t|
    t.bigint "amount_cents", null: false
    t.datetime "created_at", null: false
    t.bigint "fiscal_year_id", null: false
    t.bigint "fixed_asset_id", null: false
    t.datetime "updated_at", null: false
    t.index ["fiscal_year_id"], name: "index_fixed_asset_depreciations_on_fiscal_year_id"
    t.index ["fixed_asset_id", "fiscal_year_id"], name: "index_fixed_asset_depreciations_unique_year", unique: true
    t.index ["fixed_asset_id"], name: "index_fixed_asset_depreciations_on_fixed_asset_id"
  end

  create_table "fixed_assets", force: :cascade do |t|
    t.date "acquired_on", null: false
    t.bigint "acquisition_cents", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "depreciation_account_id", null: false
    t.date "disposed_on"
    t.bigint "expense_account_id", null: false
    t.bigint "general_account_id", null: false
    t.bigint "legal_entity_id", null: false
    t.string "name", null: false
    t.text "notes"
    t.bigint "prior_depreciation_cents", default: 0, null: false
    t.bigint "team_id"
    t.datetime "updated_at", null: false
    t.integer "useful_life_years", null: false
    t.index ["deleted_at"], name: "index_fixed_assets_on_deleted_at"
    t.index ["depreciation_account_id"], name: "index_fixed_assets_on_depreciation_account_id"
    t.index ["expense_account_id"], name: "index_fixed_assets_on_expense_account_id"
    t.index ["general_account_id"], name: "index_fixed_assets_on_general_account_id"
    t.index ["legal_entity_id"], name: "index_fixed_assets_on_legal_entity_id"
    t.index ["team_id"], name: "index_fixed_assets_on_team_id"
  end

  create_table "gathering_action_humans", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "gathering_action_id", null: false
    t.bigint "human_id", null: false
    t.datetime "updated_at", null: false
    t.index ["gathering_action_id", "human_id"], name: "index_gathering_action_humans_uniqueness", unique: true
    t.index ["gathering_action_id"], name: "index_gathering_action_humans_on_gathering_action_id"
    t.index ["human_id"], name: "index_gathering_action_humans_on_human_id"
  end

  create_table "gathering_actions", force: :cascade do |t|
    t.boolean "completed", default: false, null: false
    t.datetime "completed_at"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "gathering_id", null: false
    t.string "label", null: false
    t.integer "position", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_gathering_actions_on_deleted_at"
    t.index ["gathering_id", "position"], name: "index_gathering_actions_on_gathering_id_and_position"
    t.index ["gathering_id"], name: "index_gathering_actions_on_gathering_id"
  end

  create_table "gathering_categories", force: :cascade do |t|
    t.boolean "actions_enabled", default: true, null: false
    t.boolean "agenda_enabled", default: true, null: false
    t.string "color", null: false
    t.datetime "created_at", null: false
    t.integer "default_duration_minutes"
    t.time "default_start_time"
    t.datetime "deleted_at"
    t.string "kind", default: "gathering", null: false
    t.string "name", null: false
    t.boolean "notes_enabled", default: true, null: false
    t.boolean "report_enabled", default: true, null: false
    t.datetime "updated_at", null: false
  end

  create_table "gathering_teams", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "gathering_id", null: false
    t.bigint "team_id", null: false
    t.datetime "updated_at", null: false
    t.index ["gathering_id", "team_id"], name: "index_gathering_teams_on_gathering_id_and_team_id", unique: true
    t.index ["gathering_id"], name: "index_gathering_teams_on_gathering_id"
    t.index ["team_id"], name: "index_gathering_teams_on_team_id"
  end

  create_table "gatherings", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.datetime "ends_at", null: false
    t.bigint "gathering_category_id", null: false
    t.string "location"
    t.string "name"
    t.datetime "starts_at", null: false
    t.datetime "updated_at", null: false
    t.index ["gathering_category_id"], name: "index_gatherings_on_gathering_category_id"
    t.index ["starts_at", "ends_at"], name: "index_gatherings_on_starts_at_and_ends_at"
  end

  create_table "general_accounts", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.string "code", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.integer "klass", null: false
    t.boolean "long_term", default: false, null: false
    t.string "name", null: false
    t.string "nature", null: false
    t.boolean "reconcilable", default: false, null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_general_accounts_on_code", unique: true
    t.index ["deleted_at"], name: "index_general_accounts_on_deleted_at"
    t.index ["klass"], name: "index_general_accounts_on_klass"
  end

  create_table "gift_voucher_redemptions", force: :cascade do |t|
    t.bigint "gift_voucher_id", null: false
    t.bigint "stay_id"
    t.bigint "coworking_pack_id"
    t.uuid "payment_id"
    t.bigint "journal_entry_id"
    t.bigint "user_id"
    t.integer "amount_cents", null: false
    t.date "redeemed_on", null: false
    t.jsonb "ventilation", default: {}, null: false
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["coworking_pack_id"], name: "index_gift_voucher_redemptions_on_coworking_pack_id"
    t.index ["deleted_at"], name: "index_gift_voucher_redemptions_on_deleted_at"
    t.index ["gift_voucher_id"], name: "index_gift_voucher_redemptions_on_gift_voucher_id"
    t.index ["journal_entry_id"], name: "index_gift_voucher_redemptions_on_journal_entry_id"
    t.index ["payment_id"], name: "index_gift_voucher_redemptions_on_payment_id"
    t.index ["stay_id"], name: "index_gift_voucher_redemptions_on_stay_id"
    t.index ["user_id"], name: "index_gift_voucher_redemptions_on_user_id"
  end

  create_table "gift_vouchers", force: :cascade do |t|
    t.string "code", null: false
    t.string "token", null: false
    t.integer "amount_cents", null: false
    t.string "buyer_name", null: false
    t.string "buyer_email", null: false
    t.string "recipient_name"
    t.text "message"
    t.string "sale_channel", default: "online", null: false
    t.string "payment_method", default: "card", null: false
    t.datetime "paid_at"
    t.date "expires_on"
    t.string "stripe_checkout_session_id"
    t.string "stripe_payment_intent_id"
    t.datetime "purchase_email_sent_at"
    t.string "recipient_email"
    t.date "send_on"
    t.datetime "recipient_email_sent_at"
    t.text "notes"
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_gift_vouchers_on_code", unique: true
    t.index ["deleted_at"], name: "index_gift_vouchers_on_deleted_at"
    t.index ["paid_at"], name: "index_gift_vouchers_on_paid_at"
    t.index ["send_on"], name: "index_gift_vouchers_on_send_on"
    t.index ["token"], name: "index_gift_vouchers_on_token", unique: true
  end

  create_table "guide_chapters", force: :cascade do |t|
    t.string "access_roles", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.text "description"
    t.boolean "draft", default: false, null: false
    t.integer "position", default: 0, null: false
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_guide_chapters_on_deleted_at"
    t.index ["position"], name: "index_guide_chapters_on_position"
  end

  create_table "guide_page_revisions", force: :cascade do |t|
    t.text "body", default: "", null: false
    t.datetime "created_at", null: false
    t.bigint "guide_page_id", null: false
    t.string "source", default: "web", null: false
    t.string "summary"
    t.string "title", null: false
    t.bigint "user_id"
    t.index ["guide_page_id", "created_at"], name: "index_guide_page_revisions_on_guide_page_id_and_created_at"
    t.index ["user_id"], name: "index_guide_page_revisions_on_user_id"
  end

  create_table "guide_pages", force: :cascade do |t|
    t.text "body", default: "", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "guide_chapter_id", null: false
    t.datetime "last_edited_at"
    t.bigint "last_editor_id"
    t.integer "position", default: 0, null: false
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_guide_pages_on_deleted_at"
    t.index ["guide_chapter_id", "position"], name: "index_guide_pages_on_guide_chapter_id_and_position"
    t.index ["last_editor_id"], name: "index_guide_pages_on_last_editor_id"
  end

  create_table "guide_screen_links", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "guide_page_id", null: false
    t.string "label"
    t.string "path"
    t.string "screen", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.index ["guide_page_id"], name: "index_guide_screen_links_on_guide_page_id"
    t.index ["screen"], name: "index_guide_screen_links_on_screen", unique: true
    t.index ["user_id"], name: "index_guide_screen_links_on_user_id"
  end

  create_table "guide_table_comments", force: :cascade do |t|
    t.bigint "guide_table_row_id", null: false
    t.bigint "user_id"
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["guide_table_row_id"], name: "index_guide_table_comments_on_guide_table_row_id"
    t.index ["user_id"], name: "index_guide_table_comments_on_user_id"
  end

  create_table "guide_table_rows", force: :cascade do |t|
    t.bigint "guide_table_id", null: false
    t.jsonb "values", default: {}, null: false
    t.integer "position", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["guide_table_id", "position"], name: "index_guide_table_rows_on_guide_table_id_and_position"
    t.index ["guide_table_id"], name: "index_guide_table_rows_on_guide_table_id"
  end

  create_table "guide_tables", force: :cascade do |t|
    t.bigint "guide_chapter_id", null: false
    t.string "title", null: false
    t.text "description"
    t.jsonb "columns", default: [], null: false
    t.integer "frozen_columns", default: 0, null: false
    t.integer "position", default: 0, null: false
    t.bigint "created_by_id"
    t.bigint "last_editor_id"
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_guide_tables_on_created_by_id"
    t.index ["deleted_at"], name: "index_guide_tables_on_deleted_at"
    t.index ["guide_chapter_id"], name: "index_guide_tables_on_guide_chapter_id"
    t.index ["last_editor_id"], name: "index_guide_tables_on_last_editor_id"
  end

  create_table "hamac_bookings", force: :cascade do |t|
    t.integer "count", default: 1, null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "email"
    t.string "firstname"
    t.date "from_date"
    t.string "group_name"
    t.string "kind", default: "simple", null: false
    t.string "lastname"
    t.text "notes"
    t.string "phone"
    t.integer "price_cents"
    t.string "status"
    t.date "to_date"
    t.string "token"
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_hamac_bookings_on_deleted_at"
    t.index ["from_date", "to_date"], name: "index_hamac_bookings_on_from_date_and_to_date"
    t.index ["token"], name: "index_hamac_bookings_on_token", unique: true
  end

  create_table "household_members", force: :cascade do |t|
    t.date "born_on"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.date "ended_on"
    t.bigint "household_id", null: false
    t.bigint "human_id"
    t.string "kind", default: "adult", null: false
    t.string "name", null: false
    t.date "started_on", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_household_members_on_deleted_at"
    t.index ["household_id", "started_on"], name: "index_household_members_on_household_id_and_started_on"
    t.index ["household_id"], name: "index_household_members_on_household_id"
    t.index ["human_id"], name: "index_household_members_on_human_id"
  end

  create_table "households", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "kind", default: "resident", null: false
    t.date "moved_in_on"
    t.date "moved_out_on"
    t.string "name", null: false
    t.text "notes"
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_households_on_deleted_at"
  end

  create_table "human_roles", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "date"
    t.bigint "human_id", null: false
    t.boolean "phone_holder", default: false, null: false
    t.bigint "role_id", null: false
    t.integer "status", default: 1, null: false
    t.datetime "updated_at", null: false
    t.index ["human_id"], name: "index_human_roles_on_human_id"
    t.index ["role_id"], name: "index_human_roles_on_role_id"
  end

  create_table "humans", force: :cascade do |t|
    t.bigint "carrier_payee_id"
    t.datetime "created_at", null: false
    t.boolean "cycle_active", default: false
    t.datetime "deleted_at", precision: nil
    t.text "description"
    t.string "email"
    t.text "iban"
    t.string "iban_holder_name"
    t.string "name"
    t.string "phone"
    t.string "photo"
    t.boolean "roles_enabled", default: true, null: false
    t.string "status", default: "active"
    t.string "summary"
    t.datetime "updated_at", null: false
    t.boolean "actions_enabled", default: true, null: false
    t.index ["carrier_payee_id"], name: "index_humans_on_carrier_payee_id"
  end

  create_table "humans_tasks", id: false, force: :cascade do |t|
    t.bigint "human_id", null: false
    t.bigint "task_id", null: false
    t.index ["human_id", "task_id"], name: "index_humans_tasks_on_human_id_and_task_id"
    t.index ["task_id", "human_id"], name: "index_humans_tasks_on_task_id_and_human_id"
  end

  create_table "journal_entries", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.date "entry_date", null: false
    t.bigint "fiscal_year_id", null: false
    t.string "journal", null: false
    t.string "label", null: false
    t.bigint "legal_entity_id", null: false
    t.datetime "locked_at"
    t.integer "number", null: false
    t.datetime "posted_at", null: false
    t.bigint "reversal_of_id"
    t.bigint "source_id"
    t.string "source_type"
    t.datetime "updated_at", null: false
    t.string "whodunnit"
    t.index ["deleted_at"], name: "index_journal_entries_on_deleted_at"
    t.index ["entry_date"], name: "index_journal_entries_on_entry_date"
    t.index ["fiscal_year_id", "journal", "number"], name: "index_journal_entries_on_sequence", unique: true
    t.index ["fiscal_year_id"], name: "index_journal_entries_on_fiscal_year_id"
    t.index ["legal_entity_id"], name: "index_journal_entries_on_legal_entity_id"
    t.index ["reversal_of_id"], name: "index_journal_entries_on_single_reversal", unique: true, where: "(reversal_of_id IS NOT NULL)"
    t.index ["source_type", "source_id", "journal"], name: "index_journal_entries_on_source", unique: true, where: "(source_id IS NOT NULL)"
  end

  create_table "journal_lines", force: :cascade do |t|
    t.bigint "analytic_account_id"
    t.datetime "created_at", null: false
    t.bigint "credit_cents", default: 0, null: false
    t.bigint "debit_cents", default: 0, null: false
    t.datetime "deleted_at"
    t.bigint "general_account_id", null: false
    t.bigint "journal_entry_id", null: false
    t.string "label"
    t.bigint "lettering_id"
    t.bigint "team_id"
    t.bigint "third_party_id"
    t.datetime "updated_at", null: false
    t.index ["analytic_account_id"], name: "index_journal_lines_on_analytic_account_id"
    t.index ["deleted_at"], name: "index_journal_lines_on_deleted_at"
    t.index ["general_account_id"], name: "index_journal_lines_on_general_account_id"
    t.index ["journal_entry_id"], name: "index_journal_lines_on_journal_entry_id"
    t.index ["lettering_id"], name: "index_journal_lines_on_lettering_id"
    t.index ["team_id"], name: "index_journal_lines_on_team_id"
    t.index ["third_party_id"], name: "index_journal_lines_on_third_party_id"
    t.check_constraint "debit_cents >= 0 AND credit_cents >= 0 AND (debit_cents = 0 OR credit_cents = 0) AND (debit_cents > 0 OR credit_cents > 0)", name: "journal_lines_one_side_only"
  end

  create_table "kitchen_products", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.string "name", null: false
    t.string "note"
    t.integer "position"
    t.jsonb "quantities", default: {}, null: false
    t.string "unit", null: false
    t.datetime "updated_at", null: false
    t.index ["quantities"], name: "index_kitchen_products_on_quantities", using: :gin
  end

  create_table "ledger_documents", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.date "document_date", null: false
    t.string "external_ref", null: false
    t.string "label", null: false
    t.jsonb "payload", default: {}, null: false
    t.string "source_system", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_ledger_documents_on_deleted_at"
    t.index ["source_system", "external_ref"], name: "index_ledger_documents_on_source_system_and_external_ref", unique: true
  end

  create_table "legal_entities", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "form", null: false
    t.jsonb "minutes_defaults", default: {}, null: false
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.string "vat_number"
    t.string "vat_regime", default: "exempt", null: false
    t.index ["deleted_at"], name: "index_legal_entities_on_deleted_at"
    t.index ["name"], name: "index_legal_entities_on_name", unique: true
  end

  create_table "letterings", force: :cascade do |t|
    t.string "code", null: false
    t.datetime "created_at", null: false
    t.bigint "general_account_id", null: false
    t.bigint "legal_entity_id", null: false
    t.bigint "third_party_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.index ["general_account_id"], name: "index_letterings_on_general_account_id"
    t.index ["legal_entity_id", "general_account_id", "code"], name: "idx_on_legal_entity_id_general_account_id_code_99f635310b", unique: true
    t.index ["legal_entity_id"], name: "index_letterings_on_legal_entity_id"
    t.index ["third_party_id"], name: "index_letterings_on_third_party_id"
    t.index ["user_id"], name: "index_letterings_on_user_id"
  end

  create_table "liabilities", force: :cascade do |t|
    t.bigint "claimed_cents"
    t.date "closed_on"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.date "expected_on"
    t.bigint "general_account_id"
    t.bigint "high_cents"
    t.integer "installments", default: 1, null: false
    t.string "kind", default: "debt", null: false
    t.string "label", null: false
    t.bigint "legal_entity_id", null: false
    t.bigint "low_cents"
    t.text "notes"
    t.bigint "paid_cents", default: 0, null: false
    t.bigint "retained_cents", null: false
    t.string "status", default: "open", null: false
    t.bigint "team_id"
    t.bigint "third_party_id"
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_liabilities_on_deleted_at"
    t.index ["general_account_id"], name: "index_liabilities_on_general_account_id"
    t.index ["legal_entity_id"], name: "index_liabilities_on_legal_entity_id"
    t.index ["status"], name: "index_liabilities_on_status"
    t.index ["team_id"], name: "index_liabilities_on_team_id"
    t.index ["third_party_id"], name: "index_liabilities_on_third_party_id"
  end

  create_table "linen_orders", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "kind", null: false
    t.integer "price_cents"
    t.integer "quantity", default: 1, null: false
    t.bigint "stay_id", null: false
    t.integer "unit_price_cents"
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_linen_orders_on_deleted_at"
    t.index ["stay_id", "kind"], name: "index_linen_orders_on_stay_and_kind_unique_live", unique: true, where: "(deleted_at IS NULL)"
    t.index ["stay_id"], name: "index_linen_orders_on_stay_id"
  end

  create_table "lodging_compositions", force: :cascade do |t|
    t.bigint "component_lodging_id", null: false
    t.bigint "composite_lodging_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["component_lodging_id"], name: "index_lodging_compositions_on_component_lodging_id"
    t.index ["composite_lodging_id", "component_lodging_id"], name: "index_lodging_compositions_unique_pair", unique: true
    t.index ["composite_lodging_id"], name: "index_lodging_compositions_on_composite_lodging_id"
  end

  create_table "lodging_rooms", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "lodging_id", null: false
    t.bigint "room_id", null: false
    t.datetime "updated_at", null: false
    t.index ["lodging_id"], name: "index_lodging_rooms_on_lodging_id"
    t.index ["room_id"], name: "index_lodging_rooms_on_room_id"
  end

  create_table "lodgings", force: :cascade do |t|
    t.boolean "available_for_bookings"
    t.datetime "created_at", null: false
    t.datetime "deleted_at", precision: nil
    t.text "description"
    t.string "name"
    t.boolean "party_hall_availability"
    t.integer "price_night_cents", default: 0, null: false
    t.boolean "show_on_reports", default: true
    t.string "summary"
    t.datetime "updated_at", null: false
    t.integer "weekend_discount_cents", default: 0, null: false
    t.string "airbnb_ical_url"
    t.datetime "airbnb_checked_at"
    t.datetime "airbnb_synced_at"
    t.string "airbnb_sync_error"
  end

  create_table "mail_accounts", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.string "address", null: false
    t.datetime "created_at", null: false
    t.string "folder", default: "INBOX", null: false
    t.string "imap_host", default: "box.les4sources.be", null: false
    t.text "last_error"
    t.datetime "last_synced_at"
    t.bigint "last_uid", default: 0, null: false
    t.string "purpose", null: false
    t.bigint "uid_validity"
    t.datetime "updated_at", null: false
    t.index ["address"], name: "index_mail_accounts_on_address", unique: true
  end

  create_table "mail_attachments", force: :cascade do |t|
    t.string "content_type", null: false
    t.datetime "created_at", null: false
    t.bigint "embedded_in_id"
    t.string "filename", null: false
    t.bigint "mail_message_id", null: false
    t.jsonb "proposal", default: {}, null: false
    t.bigint "purchase_invoice_id"
    t.string "sha256", null: false
    t.text "text_content"
    t.datetime "updated_at", null: false
    t.index ["embedded_in_id"], name: "index_mail_attachments_on_embedded_in_id"
    t.index ["mail_message_id"], name: "index_mail_attachments_on_mail_message_id"
    t.index ["purchase_invoice_id"], name: "index_mail_attachments_on_purchase_invoice_id"
    t.index ["sha256"], name: "index_mail_attachments_on_sha256"
  end

  create_table "mail_messages", force: :cascade do |t|
    t.datetime "analyzed_at"
    t.text "body_text"
    t.datetime "created_at", null: false
    t.string "from_address"
    t.string "from_name"
    t.datetime "handled_at"
    t.bigint "handled_by_id"
    t.bigint "imap_uid"
    t.bigint "mail_account_id", null: false
    t.string "message_id", null: false
    t.datetime "received_at", null: false
    t.string "status", default: "pending", null: false
    t.string "subject"
    t.jsonb "triage", default: {}, null: false
    t.datetime "updated_at", null: false
    t.index ["handled_by_id"], name: "index_mail_messages_on_handled_by_id"
    t.index ["mail_account_id", "message_id"], name: "index_mail_messages_on_mail_account_id_and_message_id", unique: true
    t.index ["mail_account_id"], name: "index_mail_messages_on_mail_account_id"
    t.index ["status", "received_at"], name: "index_mail_messages_on_status_and_received_at"
  end

  create_table "manual_entries", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "entry_date", null: false
    t.bigint "extourne_of_id"
    t.string "label", null: false
    t.bigint "legal_entity_id", null: false
    t.text "reason", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id"
    t.index ["extourne_of_id"], name: "index_manual_entries_on_extourne_of_id", unique: true, where: "(extourne_of_id IS NOT NULL)"
    t.index ["legal_entity_id"], name: "index_manual_entries_on_legal_entity_id"
    t.index ["user_id"], name: "index_manual_entries_on_user_id"
  end

  create_table "map_base_layers", force: :cascade do |t|
    t.jsonb "bounds", default: {}, null: false
    t.date "captured_on"
    t.datetime "created_at", null: false
    t.boolean "default", default: false, null: false
    t.boolean "has_relief", default: false, null: false
    t.string "key", null: false
    t.integer "max_zoom"
    t.integer "min_zoom"
    t.string "name", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_map_base_layers_on_key", unique: true
  end

  create_table "map_comments", force: :cascade do |t|
    t.bigint "author_id", null: false
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "map_feature_id", null: false
    t.bigint "parent_id"
    t.datetime "resolved_at"
    t.datetime "updated_at", null: false
    t.index ["author_id"], name: "index_map_comments_on_author_id"
    t.index ["deleted_at"], name: "index_map_comments_on_deleted_at"
    t.index ["map_feature_id"], name: "index_map_comments_on_map_feature_id"
    t.index ["parent_id"], name: "index_map_comments_on_parent_id"
  end

  create_table "map_feature_venues", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "map_feature_id", null: false
    t.datetime "updated_at", null: false
    t.bigint "venue_id", null: false
    t.string "venue_type", null: false
    t.index ["map_feature_id"], name: "index_map_feature_venues_on_map_feature_id"
    t.index ["venue_type", "venue_id"], name: "index_map_feature_venues_on_venue_type_and_venue_id", unique: true
  end

  create_table "map_features", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.datetime "deleted_at"
    t.jsonb "description_i18n", default: {}, null: false
    t.string "feature_kind", null: false
    t.jsonb "geometry", null: false
    t.bigint "linked_id"
    t.string "linked_type"
    t.bigint "map_layer_id", null: false
    t.jsonb "name_i18n", default: {}, null: false
    t.integer "position", default: 0, null: false
    t.jsonb "properties", default: {}, null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_map_features_on_created_by_id"
    t.index ["deleted_at"], name: "index_map_features_on_deleted_at"
    t.index ["feature_kind"], name: "index_map_features_on_feature_kind"
    t.index ["linked_type", "linked_id"], name: "index_map_features_on_linked"
    t.index ["map_layer_id"], name: "index_map_features_on_map_layer_id"
  end

  create_table "map_layers", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.datetime "deleted_at"
    t.string "kind", null: false
    t.string "name", null: false
    t.integer "position", default: 0, null: false
    t.jsonb "settings", default: {}, null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_map_layers_on_created_by_id"
    t.index ["deleted_at"], name: "index_map_layers_on_deleted_at"
    t.index ["kind"], name: "index_map_layers_on_kind"
    t.index ["kind"], name: "index_map_layers_on_kind_unique_live", unique: true, where: "((deleted_at IS NULL) AND ((kind)::text <> ALL (ARRAY[('network'::character varying)::text, ('sketch'::character varying)::text])))"
  end

  create_table "map_notes", force: :cascade do |t|
    t.bigint "author_id"
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.date "noted_on", default: -> { "CURRENT_DATE" }, null: false
    t.bigint "subject_id", null: false
    t.string "subject_type", null: false
    t.datetime "updated_at", null: false
    t.index ["author_id"], name: "index_map_notes_on_author_id"
    t.index ["deleted_at"], name: "index_map_notes_on_deleted_at"
    t.index ["subject_type", "subject_id", "noted_on"], name: "index_map_notes_on_subject_type_and_subject_id_and_noted_on"
  end

  create_table "map_sketches", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.datetime "deleted_at"
    t.string "folder"
    t.integer "lock_version", default: 0, null: false
    t.string "name", null: false
    t.jsonb "strokes", default: [], null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_map_sketches_on_created_by_id"
    t.index ["deleted_at"], name: "index_map_sketches_on_deleted_at"
  end

  create_table "map_tasks", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.datetime "deleted_at"
    t.string "frequency"
    t.string "label", null: false
    t.integer "months", default: [], null: false, array: true
    t.text "notes"
    t.integer "position"
    t.string "sector", null: false
    t.bigint "subject_id", null: false
    t.string "subject_type", null: false
    t.datetime "updated_at", null: false
    t.index ["created_by_id"], name: "index_map_tasks_on_created_by_id"
    t.index ["deleted_at"], name: "index_map_tasks_on_deleted_at"
    t.index ["months"], name: "index_map_tasks_on_months", using: :gin
    t.index ["subject_type", "subject_id"], name: "index_map_tasks_on_subject_type_and_subject_id"
  end

  create_table "mcp_clients", force: :cascade do |t|
    t.string "client_id", null: false
    t.datetime "created_at", null: false
    t.string "name"
    t.string "redirect_uris", default: [], null: false, array: true
    t.datetime "updated_at", null: false
    t.index ["client_id"], name: "index_mcp_clients_on_client_id", unique: true
  end

  create_table "mcp_grants", force: :cascade do |t|
    t.string "code_challenge", null: false
    t.string "code_digest", null: false
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.bigint "mcp_client_id", null: false
    t.string "redirect_uri", null: false
    t.datetime "updated_at", null: false
    t.datetime "used_at"
    t.bigint "user_id", null: false
    t.index ["code_digest"], name: "index_mcp_grants_on_code_digest", unique: true
    t.index ["mcp_client_id"], name: "index_mcp_grants_on_mcp_client_id"
    t.index ["user_id"], name: "index_mcp_grants_on_user_id"
  end

  create_table "mcp_tokens", force: :cascade do |t|
    t.string "access_digest", null: false
    t.datetime "access_expires_at", null: false
    t.datetime "created_at", null: false
    t.datetime "last_used_at"
    t.bigint "mcp_client_id", null: false
    t.string "refresh_digest", null: false
    t.datetime "refresh_expires_at", null: false
    t.datetime "revoked_at"
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["access_digest"], name: "index_mcp_tokens_on_access_digest", unique: true
    t.index ["mcp_client_id"], name: "index_mcp_tokens_on_mcp_client_id"
    t.index ["refresh_digest"], name: "index_mcp_tokens_on_refresh_digest", unique: true
    t.index ["user_id"], name: "index_mcp_tokens_on_user_id"
  end

  create_table "meal_orders", force: :cascade do |t|
    t.datetime "bread_reminder_sent_at"
    t.text "cancellation_reason"
    t.string "contact_label"
    t.integer "cost_cents"
    t.text "cost_notes"
    t.datetime "created_at", null: false
    t.date "date"
    t.datetime "deleted_at"
    t.string "kind"
    t.string "moment"
    t.text "notes"
    t.string "origin", default: "client", null: false
    t.integer "people", default: 1, null: false
    t.integer "price_cents"
    t.text "refusal_reason"
    t.bigint "responsible_human_id"
    t.string "status", default: "requested", null: false
    t.bigint "stay_id"
    t.integer "unit_price_cents"
    t.datetime "updated_at", null: false
    t.datetime "validated_at"
    t.string "validation", default: "pending", null: false
    t.integer "cook_fee_cents"
    t.date "cook_settled_on"
    t.index ["deleted_at"], name: "index_meal_orders_on_deleted_at"
    t.index ["origin"], name: "index_meal_orders_on_origin"
    t.index ["responsible_human_id"], name: "index_meal_orders_on_responsible_human_id"
    t.index ["status"], name: "index_meal_orders_on_status"
    t.index ["stay_id"], name: "index_meal_orders_on_stay_id"
    t.index ["validation"], name: "index_meal_orders_on_validation"
  end

  create_table "member_accounts", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.string "code", null: false
    t.string "contact_email"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "household_id"
    t.bigint "human_id"
    t.string "kind", null: false
    t.string "name", null: false
    t.boolean "on_bar_sheet", default: true, null: false
    t.bigint "opening_balance_cents", default: 0, null: false
    t.date "opening_balance_on"
    t.datetime "updated_at", null: false
    t.index ["code"], name: "index_member_accounts_on_code", unique: true
    t.index ["deleted_at"], name: "index_member_accounts_on_deleted_at"
    t.index ["household_id"], name: "index_member_accounts_on_household_id"
    t.index ["human_id"], name: "index_member_accounts_on_human_id"
    t.check_constraint "kind::text = 'household'::text AND household_id IS NOT NULL AND human_id IS NULL OR kind::text = 'human'::text AND human_id IS NOT NULL AND household_id IS NULL OR kind::text = 'entity'::text AND household_id IS NULL AND human_id IS NULL", name: "member_accounts_anchor_check"
  end

  create_table "month_closings", force: :cascade do |t|
    t.datetime "closed_at", null: false
    t.string "closed_by"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.text "notes"
    t.date "period_month", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_month_closings_on_deleted_at"
    t.index ["period_month"], name: "index_month_closings_on_period_month", unique: true, where: "(deleted_at IS NULL)"
  end

  create_table "notes", force: :cascade do |t|
    t.text "body"
    t.string "color"
    t.datetime "created_at", null: false
    t.date "date"
    t.datetime "deleted_at", precision: nil
    t.string "external_ref"
    t.datetime "updated_at", null: false
    t.index ["external_ref"], name: "index_notes_on_external_ref_unique_live", unique: true, where: "((deleted_at IS NULL) AND (external_ref IS NOT NULL))"
  end

  create_table "notifications", force: :cascade do |t|
    t.bigint "actor_id"
    t.text "body"
    t.datetime "created_at", null: false
    t.datetime "emailed_at"
    t.string "kind", null: false
    t.bigint "notifiable_id"
    t.string "notifiable_type"
    t.datetime "read_at"
    t.bigint "recipient_id", null: false
    t.string "title", null: false
    t.datetime "updated_at", null: false
    t.string "url", null: false
    t.index ["actor_id"], name: "index_notifications_on_actor_id"
    t.index ["notifiable_type", "notifiable_id"], name: "index_notifications_on_notifiable"
    t.index ["recipient_id", "created_at"], name: "index_notifications_on_recipient_id_and_created_at"
    t.index ["recipient_id", "read_at"], name: "index_notifications_on_recipient_id_and_read_at"
    t.index ["recipient_id"], name: "index_notifications_on_recipient_id"
  end

  create_table "paper_sheets", force: :cascade do |t|
    t.string "channel", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.datetime "encoded_at"
    t.bigint "encoded_by_id"
    t.string "entry_mode", default: "quantity", null: false
    t.bigint "member_account_id"
    t.text "notes"
    t.date "period_month", null: false
    t.string "status", default: "open", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_paper_sheets_on_deleted_at"
    t.index ["encoded_by_id"], name: "index_paper_sheets_on_encoded_by_id"
    t.index ["member_account_id"], name: "index_paper_sheets_on_member_account_id"
    t.index ["period_month", "channel"], name: "index_paper_sheets_on_period_month_and_channel"
  end

  create_table "party_reservations", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "external_admin_url"
    t.integer "external_id", null: false
    t.string "external_number"
    t.datetime "external_paid_at"
    t.datetime "external_refunded_at"
    t.boolean "forfait", default: false, null: false
    t.string "group_name"
    t.date "held_on"
    t.boolean "paid", default: true, null: false
    t.boolean "paid_with_stay", default: false, null: false
    t.jsonb "payload"
    t.uuid "payment_id"
    t.integer "persons"
    t.integer "price_cents", default: 0, null: false
    t.string "slot"
    t.string "source", default: "tranchesdevie", null: false
    t.string "status", default: "active", null: false
    t.bigint "stay_id", null: false
    t.datetime "synced_at"
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_party_reservations_on_deleted_at"
    t.index ["payment_id"], name: "index_party_reservations_on_payment_id"
    t.index ["source", "external_id"], name: "index_party_reservations_on_source_and_external_id_live", unique: true, where: "(deleted_at IS NULL)"
    t.index ["status"], name: "index_party_reservations_on_status"
    t.index ["stay_id"], name: "index_party_reservations_on_stay_id"
  end

  create_table "payment_versions", force: :cascade do |t|
    t.datetime "created_at"
    t.string "event", null: false
    t.uuid "item_id", null: false
    t.string "item_type", null: false
    t.text "object"
    t.text "object_changes"
    t.string "whodunnit"
    t.index ["item_type", "item_id"], name: "index_payment_versions_on_item_type_and_item_id"
  end

  create_table "payments", id: :uuid, default: -> { "gen_random_uuid()" }, force: :cascade do |t|
    t.integer "amount_cents", default: 0, null: false
    t.bigint "booking_id"
    t.bigint "cash_entry_id"
    t.bigint "coworking_pack_id"
    t.datetime "created_at", null: false
    t.boolean "created_from_cash_entry", default: false, null: false
    t.datetime "deleted_at", precision: nil
    t.date "paid_on"
    t.string "payment_method"
    t.bigint "space_booking_id"
    t.string "status"
    t.bigint "stay_id"
    t.string "stripe_checkout_session_id"
    t.string "stripe_payment_intent_id"
    t.datetime "updated_at", null: false
    t.index ["booking_id"], name: "index_payments_on_booking_id"
    t.index ["cash_entry_id"], name: "index_payments_on_cash_entry_id"
    t.index ["coworking_pack_id"], name: "index_payments_on_coworking_pack_id"
    t.index ["id"], name: "index_payments_on_id", unique: true
    t.index ["space_booking_id"], name: "index_payments_on_space_booking_id"
    t.index ["stay_id"], name: "index_payments_on_stay_id"
  end

  create_table "phone_calls", force: :cascade do |t|
    t.jsonb "attempts", default: [], null: false
    t.string "call_sid", null: false
    t.datetime "created_at", null: false
    t.integer "dial_call_duration"
    t.string "dial_call_status"
    t.date "duty_date"
    t.text "error"
    t.string "from_number"
    t.bigint "on_call_human_id"
    t.string "outcome"
    t.datetime "updated_at", null: false
    t.index ["call_sid"], name: "index_phone_calls_on_call_sid", unique: true
    t.index ["created_at"], name: "index_phone_calls_on_created_at"
    t.index ["on_call_human_id"], name: "index_phone_calls_on_on_call_human_id"
  end

  create_table "plant_harvest_windows", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.integer "months", default: [], null: false, array: true
    t.bigint "owner_id", null: false
    t.string "owner_type", null: false
    t.string "part", null: false
    t.datetime "updated_at", null: false
    t.index ["months"], name: "index_plant_harvest_windows_on_months", using: :gin
    t.index ["owner_type", "owner_id", "part"], name: "idx_on_owner_type_owner_id_part_b3dcce28e0", unique: true
  end

  create_table "plant_species", force: :cascade do |t|
    t.text "common_names"
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.datetime "deleted_at"
    t.string "edible_parts", default: [], null: false, array: true
    t.string "exposure", default: [], null: false, array: true
    t.string "family"
    t.string "hardiness"
    t.string "height"
    t.string "latin_name"
    t.string "name", null: false
    t.text "notes"
    t.string "spread"
    t.datetime "updated_at", null: false
    t.string "wikipedia_url"
    t.index "lower((name)::text)", name: "index_plant_species_on_lower_name_alive", unique: true, where: "(deleted_at IS NULL)"
    t.index ["created_by_id"], name: "index_plant_species_on_created_by_id"
    t.index ["deleted_at"], name: "index_plant_species_on_deleted_at"
  end

  create_table "plant_varieties", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "name", null: false
    t.text "notes"
    t.bigint "plant_species_id", null: false
    t.datetime "updated_at", null: false
    t.index "plant_species_id, lower((name)::text)", name: "index_plant_varieties_on_species_and_lower_name_alive", unique: true, where: "(deleted_at IS NULL)"
    t.index ["deleted_at"], name: "index_plant_varieties_on_deleted_at"
  end

  create_table "plants", force: :cascade do |t|
    t.integer "altitude"
    t.datetime "created_at", null: false
    t.bigint "created_by_id"
    t.datetime "deleted_at"
    t.string "habit"
    t.string "health"
    t.bigint "map_feature_id"
    t.decimal "mature_height", precision: 5, scale: 1
    t.decimal "mature_spread", precision: 5, scale: 1
    t.string "name", null: false
    t.text "notes"
    t.string "notion_url"
    t.decimal "number"
    t.string "nursery"
    t.integer "plant_count"
    t.bigint "plant_species_id"
    t.bigint "plant_variety_id"
    t.date "planted_on"
    t.integer "planted_year"
    t.string "population"
    t.string "production"
    t.integer "purchase_price_cents"
    t.string "status", default: "to_place", null: false
    t.string "stock_type"
    t.string "stratum"
    t.datetime "updated_at", null: false
    t.string "zone"
    t.index ["created_by_id"], name: "index_plants_on_created_by_id"
    t.index ["deleted_at"], name: "index_plants_on_deleted_at"
    t.index ["map_feature_id"], name: "index_plants_on_map_feature_id_alive", unique: true, where: "((map_feature_id IS NOT NULL) AND (deleted_at IS NULL))"
    t.index ["number"], name: "index_plants_on_number_alive", unique: true, where: "((number IS NOT NULL) AND (deleted_at IS NULL))"
    t.index ["plant_species_id"], name: "index_plants_on_plant_species_id"
    t.index ["plant_variety_id"], name: "index_plants_on_plant_variety_id"
    t.index ["status"], name: "index_plants_on_status"
    t.index ["zone"], name: "index_plants_on_zone"
  end

  create_table "portal_otps", force: :cascade do |t|
    t.integer "attempts", default: 0, null: false
    t.string "code_digest", null: false
    t.datetime "consumed_at"
    t.datetime "created_at", null: false
    t.citext "email", null: false
    t.datetime "expires_at", null: false
    t.datetime "updated_at", null: false
    t.index ["email", "created_at"], name: "index_portal_otps_on_email_and_created_at"
  end

  create_table "products", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at", precision: nil
    t.text "description"
    t.string "name"
    t.string "photo"
    t.integer "price_cents"
    t.integer "stock"
    t.datetime "updated_at", null: false
  end

  create_table "project_carriers", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "human_id", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["human_id"], name: "index_project_carriers_on_human_id"
    t.index ["project_id", "human_id"], name: "index_project_carriers_on_project_id_and_human_id", unique: true
  end

  create_table "project_notes", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "author_id"
    t.bigint "editor_id"
    t.string "title", null: false
    t.text "body_html"
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["author_id"], name: "index_project_notes_on_author_id"
    t.index ["editor_id"], name: "index_project_notes_on_editor_id"
    t.index ["project_id"], name: "index_project_notes_on_project_id"
  end

  create_table "project_points", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "author_id"
    t.text "body", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["author_id"], name: "index_project_points_on_author_id"
    t.index ["project_id", "created_at"], name: "index_project_points_on_project_id_and_created_at"
  end

  create_table "project_topics", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "author_id"
    t.bigint "task_id"
    t.bigint "agenda_item_id"
    t.string "title", null: false
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["agenda_item_id"], name: "index_project_topics_on_agenda_item_id"
    t.index ["author_id"], name: "index_project_topics_on_author_id"
    t.index ["project_id"], name: "index_project_topics_on_project_id"
    t.index ["task_id"], name: "index_project_topics_on_task_id"
  end

  create_table "project_visits", force: :cascade do |t|
    t.bigint "project_id", null: false
    t.bigint "user_id", null: false
    t.datetime "last_seen_at", null: false
    t.datetime "previous_seen_at"
    t.jsonb "reads", default: {}, null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["project_id", "user_id"], name: "index_project_visits_on_project_id_and_user_id", unique: true
    t.index ["user_id"], name: "index_project_visits_on_user_id"
  end

  create_table "projects", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at", precision: nil
    t.text "description"
    t.date "due_date"
    t.bigint "human_id"
    t.string "name"
    t.string "status", default: "active", null: false
    t.bigint "team_id"
    t.datetime "updated_at", null: false
    t.bigint "document_folder_id"
    t.date "last_nudged_on"
    t.index ["document_folder_id"], name: "index_projects_on_document_folder_id"
    t.index ["human_id"], name: "index_projects_on_human_id"
    t.index ["team_id"], name: "index_projects_on_team_id"
  end

  create_table "purchase_invoice_lines", force: :cascade do |t|
    t.integer "amount_cents", default: 0, null: false
    t.bigint "analytic_account_id"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "general_account_id", null: false
    t.string "label"
    t.integer "position", default: 0, null: false
    t.bigint "purchase_invoice_id", null: false
    t.bigint "team_id"
    t.datetime "updated_at", null: false
    t.integer "vat_cents", default: 0, null: false
    t.integer "vat_rate", default: 0, null: false
    t.index ["analytic_account_id"], name: "index_purchase_lines_on_analytic"
    t.index ["deleted_at"], name: "index_purchase_lines_on_deleted_at"
    t.index ["general_account_id"], name: "index_purchase_lines_on_account"
    t.index ["purchase_invoice_id"], name: "index_purchase_lines_on_invoice"
    t.index ["team_id"], name: "index_purchase_lines_on_team"
  end

  create_table "purchase_invoices", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "credited_invoice_id"
    t.datetime "deleted_at"
    t.text "dispute_reason"
    t.date "due_on"
    t.date "issued_on", null: false
    t.string "kind", default: "invoice", null: false
    t.bigint "legal_entity_id", null: false
    t.text "notes"
    t.string "number"
    t.date "paid_on"
    t.string "payment_reference"
    t.string "pdf_sha256"
    t.datetime "posted_at"
    t.jsonb "quality_flags", default: [], null: false
    t.boolean "requires_validation", default: false, null: false
    t.date "settled_on"
    t.string "settled_via"
    t.string "status", default: "to_process", null: false
    t.bigint "third_party_id", null: false
    t.integer "total_cents", default: 0, null: false
    t.datetime "updated_at", null: false
    t.datetime "validated_at"
    t.bigint "validated_by_id"
    t.bigint "validation_team_id"
    t.index ["credited_invoice_id"], name: "index_purchase_invoices_on_credited_invoice_id"
    t.index ["deleted_at"], name: "index_purchase_invoices_on_deleted_at"
    t.index ["legal_entity_id"], name: "index_purchase_invoices_on_legal_entity_id"
    t.index ["pdf_sha256"], name: "index_purchase_invoices_on_pdf_sha256", unique: true, where: "(deleted_at IS NULL)"
    t.index ["status"], name: "index_purchase_invoices_on_status"
    t.index ["third_party_id", "kind", "number"], name: "index_purchase_invoices_on_third_party_and_number", unique: true, where: "((deleted_at IS NULL) AND (number IS NOT NULL))"
    t.index ["third_party_id"], name: "index_purchase_invoices_on_third_party_id"
    t.index ["validated_by_id"], name: "index_purchase_invoices_on_validated_by_id"
    t.index ["validation_team_id"], name: "index_purchase_invoices_on_validation_team_id"
  end

  create_table "rate_versions", force: :cascade do |t|
    t.date "active_from", null: false
    t.date "active_until"
    t.integer "amount_cents", null: false
    t.datetime "created_at", null: false
    t.string "note"
    t.bigint "rate_id", null: false
    t.datetime "updated_at", null: false
    t.index ["rate_id", "active_from"], name: "index_rate_versions_on_rate_id_and_active_from", unique: true
    t.index ["rate_id"], name: "index_rate_versions_on_rate_id"
  end

  create_table "rates", force: :cascade do |t|
    t.integer "amount_cents", default: 0, null: false
    t.datetime "created_at", null: false
    t.string "key", null: false
    t.string "label"
    t.string "unit", default: "cents", null: false
    t.datetime "updated_at", null: false
    t.index ["key"], name: "index_rates_on_key", unique: true
  end

  create_table "recurring_charges", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.integer "amount_cents"
    t.string "applies_to", default: "account", null: false
    t.string "basis", default: "flat", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.date "ends_on"
    t.string "flow"
    t.bigint "household_member_id"
    t.string "kind"
    t.string "label", null: false
    t.bigint "member_account_id"
    t.string "rate_key"
    t.string "split_label"
    t.string "split_rate_key"
    t.date "starts_on", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_recurring_charges_on_deleted_at"
    t.index ["household_member_id"], name: "index_recurring_charges_on_household_member_id"
    t.index ["member_account_id"], name: "index_recurring_charges_on_member_account_id"
    t.check_constraint "amount_cents IS NOT NULL AND rate_key IS NULL OR amount_cents IS NULL AND rate_key IS NOT NULL", name: "recurring_charges_amount_source_check"
    t.check_constraint "applies_to::text = 'account'::text AND member_account_id IS NOT NULL OR applies_to::text <> 'account'::text AND member_account_id IS NULL", name: "recurring_charges_scope_check"
  end

  create_table "recurring_expenses", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.bigint "amount_cents", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.date "ends_on"
    t.date "first_due_on", null: false
    t.string "frequency", default: "monthly", null: false
    t.bigint "general_account_id"
    t.string "label", null: false
    t.bigint "legal_entity_id", null: false
    t.text "notes"
    t.bigint "third_party_id"
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_recurring_expenses_on_deleted_at"
    t.index ["general_account_id"], name: "index_recurring_expenses_on_general_account_id"
    t.index ["legal_entity_id"], name: "index_recurring_expenses_on_legal_entity_id"
    t.index ["third_party_id"], name: "index_recurring_expenses_on_third_party_id"
  end

  create_table "rental_items", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.text "description"
    t.string "name"
    t.string "photo"
    t.integer "price_cents"
    t.integer "stock"
    t.datetime "updated_at", null: false
  end

  create_table "reservations", force: :cascade do |t|
    t.bigint "booking_id", null: false
    t.datetime "created_at", null: false
    t.date "date"
    t.datetime "deleted_at", precision: nil
    t.bigint "room_id", null: false
    t.datetime "updated_at", null: false
    t.index ["booking_id"], name: "index_reservations_on_booking_id"
    t.index ["room_id"], name: "index_reservations_on_room_id"
  end

  create_table "retreat_quotes", force: :cascade do |t|
    t.jsonb "choices", default: {}, null: false
    t.datetime "created_at", null: false
    t.jsonb "document", default: {}, null: false
    t.string "email", null: false
    t.date "issued_on", null: false
    t.string "number", null: false
    t.string "organization", null: false
    t.bigint "stay_id"
    t.string "token", null: false
    t.datetime "updated_at", null: false
    t.date "valid_until", null: false
    t.string "kind", default: "retreat", null: false
    t.index ["number"], name: "index_retreat_quotes_on_number", unique: true
    t.index ["stay_id"], name: "index_retreat_quotes_on_stay_id"
    t.index ["token"], name: "index_retreat_quotes_on_token", unique: true
  end

  create_table "revenue_mappings", force: :cascade do |t|
    t.string "category", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "general_account_id", null: false
    t.bigint "team_id"
    t.datetime "updated_at", null: false
    t.index ["category"], name: "index_revenue_mappings_on_category", unique: true
    t.index ["deleted_at"], name: "index_revenue_mappings_on_deleted_at"
    t.index ["general_account_id"], name: "index_revenue_mappings_on_general_account_id"
    t.index ["team_id"], name: "index_revenue_mappings_on_team_id"
  end

  create_table "revenue_share_agreements", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.string "beneficiary_email"
    t.text "beneficiary_iban"
    t.string "beneficiary_name", null: false
    t.bigint "beneficiary_third_party_id"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.date "ends_on"
    t.bigint "lodging_id", null: false
    t.string "period", default: "quarterly", null: false
    t.integer "share_percent", default: 50, null: false
    t.date "starts_on", null: false
    t.datetime "updated_at", null: false
    t.index ["active"], name: "index_revenue_share_agreements_on_active"
    t.index ["beneficiary_third_party_id"], name: "index_revenue_share_agreements_on_beneficiary_third_party_id"
    t.index ["deleted_at"], name: "index_revenue_share_agreements_on_deleted_at"
    t.index ["lodging_id"], name: "index_revenue_share_agreements_on_lodging_id"
  end

  create_table "revenue_share_statement_lines", force: :cascade do |t|
    t.bigint "amount_cents", default: 0, null: false
    t.bigint "booking_id", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.date "from_date"
    t.string "kind", default: "booking", null: false
    t.string "label"
    t.bigint "origin_line_id"
    t.bigint "revenue_share_statement_id", null: false
    t.date "to_date"
    t.datetime "updated_at", null: false
    t.index ["booking_id"], name: "index_revenue_share_statement_lines_on_booking_id"
    t.index ["booking_id"], name: "index_rssl_unique_booking_once", unique: true, where: "(((kind)::text = 'booking'::text) AND (deleted_at IS NULL))"
    t.index ["deleted_at"], name: "index_revenue_share_statement_lines_on_deleted_at"
    t.index ["origin_line_id"], name: "index_revenue_share_statement_lines_on_origin_line_id"
    t.index ["revenue_share_statement_id"], name: "index_rssl_on_statement_id"
  end

  create_table "revenue_share_statements", force: :cascade do |t|
    t.bigint "base_cents", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.datetime "issued_at"
    t.date "paid_on"
    t.date "period_from", null: false
    t.date "period_to", null: false
    t.datetime "posted_at"
    t.bigint "revenue_share_agreement_id", null: false
    t.datetime "sent_at"
    t.bigint "share_cents", default: 0, null: false
    t.string "status", default: "draft", null: false
    t.string "token", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_revenue_share_statements_on_deleted_at"
    t.index ["revenue_share_agreement_id", "period_from"], name: "index_rss_on_agreement_and_period", unique: true
    t.index ["revenue_share_agreement_id"], name: "index_rss_on_agreement_id"
    t.index ["token"], name: "index_revenue_share_statements_on_token", unique: true
  end

  create_table "roles", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "name"
    t.jsonb "role_team", default: []
    t.datetime "updated_at", null: false
    t.index ["role_team"], name: "index_roles_on_role_team", using: :gin
  end

  create_table "rooms", force: :cascade do |t|
    t.string "code"
    t.datetime "created_at", null: false
    t.datetime "deleted_at", precision: nil
    t.text "description"
    t.integer "level"
    t.string "name"
    t.datetime "updated_at", null: false
  end

  create_table "sales_invoice_lines", force: :cascade do |t|
    t.integer "amount_cents", default: 0, null: false
    t.bigint "analytic_account_id"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "general_account_id", null: false
    t.string "label"
    t.integer "position", default: 0, null: false
    t.bigint "sales_invoice_id", null: false
    t.bigint "team_id"
    t.datetime "updated_at", null: false
    t.integer "vat_cents", default: 0, null: false
    t.integer "vat_rate", default: 0, null: false
    t.index ["analytic_account_id"], name: "index_sales_invoice_lines_on_analytic_account_id"
    t.index ["deleted_at"], name: "index_sales_invoice_lines_on_deleted_at"
    t.index ["general_account_id"], name: "index_sales_invoice_lines_on_general_account_id"
    t.index ["sales_invoice_id"], name: "index_sales_invoice_lines_on_sales_invoice_id"
    t.index ["team_id"], name: "index_sales_invoice_lines_on_team_id"
  end

  create_table "sales_invoice_sources", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "sales_invoice_id", null: false
    t.bigint "source_id", null: false
    t.string "source_type", null: false
    t.datetime "updated_at", null: false
    t.index ["sales_invoice_id"], name: "index_sales_invoice_sources_on_sales_invoice_id"
    t.index ["source_type", "source_id"], name: "index_sales_invoice_sources_on_source"
    t.index ["source_type", "source_id"], name: "index_sales_invoice_sources_on_source_uniqueness", unique: true
  end

  create_table "sales_invoices", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "credited_invoice_id"
    t.bigint "customer_id"
    t.datetime "deleted_at"
    t.date "issued_on", null: false
    t.bigint "journal_entry_id"
    t.string "kind", default: "invoice", null: false
    t.bigint "legal_entity_id", null: false
    t.text "notes"
    t.string "number", null: false
    t.date "paid_on"
    t.string "payment_reference"
    t.datetime "posted_at"
    t.string "posting_mode", default: "on_payment", null: false
    t.string "status", default: "issued", null: false
    t.bigint "third_party_id"
    t.bigint "total_cents", default: 0, null: false
    t.datetime "updated_at", null: false
    t.index ["credited_invoice_id"], name: "index_sales_invoices_on_credited_invoice_id"
    t.index ["customer_id"], name: "index_sales_invoices_on_customer_id"
    t.index ["deleted_at"], name: "index_sales_invoices_on_deleted_at"
    t.index ["journal_entry_id"], name: "index_sales_invoices_on_journal_entry_id"
    t.index ["legal_entity_id", "number"], name: "index_sales_invoices_on_legal_entity_id_and_number", unique: true
    t.index ["legal_entity_id"], name: "index_sales_invoices_on_legal_entity_id"
    t.index ["status"], name: "index_sales_invoices_on_status"
    t.index ["third_party_id"], name: "index_sales_invoices_on_third_party_id"
  end

  create_table "sent_emails", force: :cascade do |t|
    t.text "body_html"
    t.text "body_text"
    t.datetime "created_at", null: false
    t.bigint "customer_id", null: false
    t.string "delivery_issue"
    t.datetime "delivery_issue_at"
    t.string "delivery_issue_detail"
    t.string "mailer"
    t.string "postmark_message_id"
    t.datetime "sent_at", null: false
    t.string "ses_message_id"
    t.string "source", default: "app", null: false
    t.string "subject"
    t.string "tag"
    t.citext "to_email", null: false
    t.datetime "updated_at", null: false
    t.index ["customer_id", "sent_at"], name: "index_sent_emails_on_customer_id_and_sent_at"
    t.index ["customer_id"], name: "index_sent_emails_on_customer_id"
    t.index ["postmark_message_id"], name: "index_sent_emails_on_postmark_message_id", unique: true, where: "(postmark_message_id IS NOT NULL)"
    t.index ["ses_message_id"], name: "index_sent_emails_on_ses_message_id", where: "(ses_message_id IS NOT NULL)"
  end

  create_table "services", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at", precision: nil
    t.text "description"
    t.bigint "general_account_id"
    t.bigint "human_id"
    t.string "name"
    t.string "photo"
    t.integer "price_cents"
    t.string "summary"
    t.datetime "updated_at", null: false
    t.index ["general_account_id"], name: "index_services_on_general_account_id"
    t.index ["human_id"], name: "index_services_on_human_id"
  end

  create_table "settings", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "key", null: false
    t.datetime "updated_at", null: false
    t.string "value"
    t.index ["key"], name: "index_settings_on_key", unique: true
  end

  create_table "shop_monthly_checks", force: :cascade do |t|
    t.bigint "bank_received_cents"
    t.bigint "cash_total_cents", default: 0, null: false
    t.string "channel", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "gap_cents"
    t.text "notes"
    t.date "period_month", null: false
    t.string "sheet_numbers"
    t.bigint "sheets_total_cents", default: 0, null: false
    t.string "status", default: "draft", null: false
    t.bigint "transfer_total_cents", default: 0, null: false
    t.datetime "updated_at", null: false
    t.datetime "validated_at"
    t.bigint "validated_by_id"
    t.index ["channel", "period_month"], name: "index_shop_monthly_checks_on_channel_and_month", unique: true, where: "(deleted_at IS NULL)"
    t.index ["deleted_at"], name: "index_shop_monthly_checks_on_deleted_at"
    t.index ["validated_by_id"], name: "index_shop_monthly_checks_on_validated_by_id"
  end

  create_table "shop_settings", force: :cascade do |t|
    t.string "beneficiary_name"
    t.string "bic"
    t.bigint "bread_account_id"
    t.integer "bread_sheets_printed_count", default: 0, null: false
    t.bigint "craft_account_id"
    t.datetime "created_at", null: false
    t.bigint "grocery_account_id"
    t.integer "grocery_sheets_printed_count", default: 0, null: false
    t.text "iban"
    t.datetime "updated_at", null: false
    t.index ["bread_account_id"], name: "index_shop_settings_on_bread_account_id"
    t.index ["craft_account_id"], name: "index_shop_settings_on_craft_account_id"
    t.index ["grocery_account_id"], name: "index_shop_settings_on_grocery_account_id"
  end

  create_table "site_hits", force: :cascade do |t|
    t.string "browser"
    t.string "country"
    t.datetime "created_at", null: false
    t.date "day", null: false
    t.string "device"
    t.string "kind", null: false
    t.string "name"
    t.datetime "occurred_at", null: false
    t.string "os"
    t.string "path", null: false
    t.string "referrer_host"
    t.string "source"
    t.string "target"
    t.datetime "updated_at", null: false
    t.string "utm_campaign"
    t.string "utm_medium"
    t.string "utm_source"
    t.string "visitor_hash", null: false
    t.index ["day", "visitor_hash"], name: "index_site_hits_on_day_and_visitor_hash"
    t.index ["kind", "name"], name: "index_site_hits_on_kind_and_name"
    t.index ["occurred_at"], name: "index_site_hits_on_occurred_at"
  end

  create_table "site_visit_salts", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "day", null: false
    t.string "salt", null: false
    t.datetime "updated_at", null: false
    t.index ["day"], name: "index_site_visit_salts_on_day", unique: true
  end

  create_table "space_bookings", force: :cascade do |t|
    t.integer "advance_amount_cents"
    t.string "arrival_time"
    t.string "contract_status"
    t.datetime "created_at", null: false
    t.datetime "deleted_at", precision: nil
    t.string "departure_time"
    t.integer "deposit_amount_cents"
    t.string "email"
    t.bigint "event_id"
    t.string "firstname"
    t.date "from_date"
    t.string "group_name"
    t.string "invoice_status"
    t.string "lastname"
    t.text "notes"
    t.boolean "option_beamer", default: false
    t.boolean "option_kitchenware", default: false
    t.boolean "option_tables", default: false
    t.boolean "option_wifi", default: false
    t.integer "paid_amount_cents"
    t.string "payment_method"
    t.string "payment_status"
    t.string "persons"
    t.string "phone"
    t.integer "price_cents"
    t.text "public_notes"
    t.string "status"
    t.string "tier"
    t.date "to_date"
    t.string "token"
    t.datetime "updated_at", null: false
    t.index ["event_id"], name: "index_space_bookings_on_event_id"
  end

  create_table "space_reservations", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "date"
    t.datetime "deleted_at", precision: nil
    t.string "duration"
    t.bigint "space_booking_id", null: false
    t.bigint "space_id", null: false
    t.datetime "updated_at", null: false
    t.index ["space_booking_id", "space_id", "date"], name: "index_space_reservations_unique_live", unique: true, where: "(deleted_at IS NULL)"
    t.index ["space_booking_id"], name: "index_space_reservations_on_space_booking_id"
    t.index ["space_id"], name: "index_space_reservations_on_space_id"
  end

  create_table "spaces", force: :cascade do |t|
    t.integer "capacity", default: 1, null: false
    t.string "code"
    t.datetime "created_at", null: false
    t.datetime "deleted_at", precision: nil
    t.text "description"
    t.string "name"
    t.integer "position", default: 999
    t.datetime "updated_at", null: false
  end

  create_table "stay_activity_wishes", force: :cascade do |t|
    t.bigint "stay_id", null: false
    t.bigint "experience_id", null: false
    t.bigint "experience_booking_id"
    t.integer "participants"
    t.date "wished_on"
    t.string "starts_at"
    t.text "notes"
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_stay_activity_wishes_on_deleted_at"
    t.index ["experience_booking_id"], name: "index_stay_activity_wishes_on_experience_booking_id"
    t.index ["experience_id"], name: "index_stay_activity_wishes_on_experience_id"
    t.index ["stay_id"], name: "index_stay_activity_wishes_on_stay_id"
  end

  create_table "stay_cautions", force: :cascade do |t|
    t.bigint "stay_id", null: false
    t.string "label", null: false
    t.integer "amount_cents", null: false
    t.datetime "received_at"
    t.string "received_method"
    t.datetime "returned_at"
    t.text "notes"
    t.datetime "deleted_at"
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_stay_cautions_on_deleted_at"
    t.index ["stay_id"], name: "index_stay_cautions_on_stay_id"
  end

  create_table "stay_change_requests", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.integer "delta_cents", default: 0, null: false
    t.jsonb "draft_snapshot", default: {}, null: false
    t.integer "new_total_cents", default: 0, null: false
    t.string "refund_iban"
    t.text "refusal_reason"
    t.string "status", default: "pending", null: false
    t.bigint "stay_id", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_stay_change_requests_on_deleted_at"
    t.index ["stay_id", "status"], name: "index_stay_change_requests_on_stay_id_and_status"
    t.index ["stay_id"], name: "index_stay_change_requests_on_stay_id"
  end

  create_table "stay_items", force: :cascade do |t|
    t.bigint "bookable_id", null: false
    t.string "bookable_type", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "stay_id", null: false
    t.datetime "updated_at", null: false
    t.index ["bookable_type", "bookable_id"], name: "index_stay_items_on_bookable_type_and_bookable_id"
    t.index ["stay_id", "bookable_type", "bookable_id"], name: "index_stay_items_on_stay_and_bookable_unique_live", unique: true, where: "(deleted_at IS NULL)"
    t.index ["stay_id"], name: "index_stay_items_on_stay_id"
  end

  create_table "stay_service_lines", force: :cascade do |t|
    t.integer "amount_cents", default: 0, null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "general_account_id"
    t.string "label", null: false
    t.bigint "service_id"
    t.bigint "stay_id", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_stay_service_lines_on_deleted_at"
    t.index ["general_account_id"], name: "index_stay_service_lines_on_general_account_id"
    t.index ["service_id"], name: "index_stay_service_lines_on_service_id"
    t.index ["stay_id"], name: "index_stay_service_lines_on_stay_id"
  end

  create_table "stays", force: :cascade do |t|
    t.datetime "activity_email_sent_at"
    t.string "activity_selection_token"
    t.date "arrival_date"
    t.string "arrival_time"
    t.datetime "balance_reminder_sent_at"
    t.string "category"
    t.datetime "confirmation_email_sent_at"
    t.datetime "created_at", null: false
    t.bigint "customer_id", null: false
    t.datetime "deleted_at"
    t.date "departure_date"
    t.string "departure_time"
    t.integer "dogs_count", default: 0, null: false
    t.string "invoice_status"
    t.string "legacy_origin"
    t.string "payment_status", default: "pending", null: false
    t.integer "price_override_cents"
    t.string "referral"
    t.string "source", default: "reservation", null: false
    t.string "status"
    t.string "token"
    t.integer "total_amount_cents", default: 0, null: false
    t.datetime "transfer_notified_at"
    t.integer "transfer_notified_cents"
    t.datetime "updated_at", null: false
    t.integer "adults"
    t.integer "children"
    t.boolean "linen_included", default: false, null: false
    t.index ["activity_selection_token"], name: "index_stays_on_activity_selection_token"
    t.index ["customer_id"], name: "index_stays_on_customer_id"
    t.index ["invoice_status"], name: "index_stays_on_invoice_status_present", where: "(invoice_status IS NOT NULL)"
    t.index ["legacy_origin"], name: "index_stays_on_legacy_origin_unique_live", unique: true, where: "((legacy_origin IS NOT NULL) AND (deleted_at IS NULL))"
    t.index ["referral"], name: "index_stays_on_referral", where: "(referral IS NOT NULL)"
    t.index ["source"], name: "index_stays_on_source"
    t.index ["token"], name: "index_stays_on_token", unique: true
  end

  create_table "stripe_balance_transactions", force: :cascade do |t|
    t.string "account_key"
    t.date "available_on"
    t.bigint "cash_account_id"
    t.string "category"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "description"
    t.bigint "fee_cents", default: 0, null: false
    t.bigint "gross_cents", default: 0, null: false
    t.string "kind", null: false
    t.bigint "net_cents", default: 0, null: false
    t.datetime "occurred_at"
    t.uuid "payment_id"
    t.string "stripe_id", null: false
    t.bigint "stripe_payout_id"
    t.datetime "updated_at", null: false
    t.index ["account_key", "occurred_at"], name: "idx_on_account_key_occurred_at_d76b62d952"
    t.index ["cash_account_id"], name: "index_stripe_balance_transactions_on_cash_account_id"
    t.index ["deleted_at"], name: "index_stripe_balance_transactions_on_deleted_at"
    t.index ["payment_id"], name: "index_stripe_balance_transactions_on_payment_id"
    t.index ["stripe_id"], name: "index_stripe_transactions_on_stripe_id", unique: true, where: "(deleted_at IS NULL)"
    t.index ["stripe_payout_id"], name: "index_stripe_balance_transactions_on_stripe_payout_id"
  end

  create_table "stripe_category_mappings", force: :cascade do |t|
    t.string "account_key", null: false
    t.string "category"
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "general_account_id", null: false
    t.bigint "legal_entity_id"
    t.text "notes"
    t.bigint "team_id"
    t.datetime "updated_at", null: false
    t.index ["account_key", "category"], name: "index_stripe_category_mappings_on_account_and_category", unique: true, where: "((category IS NOT NULL) AND (deleted_at IS NULL))"
    t.index ["account_key"], name: "index_stripe_category_mappings_on_account_without_category", unique: true, where: "((category IS NULL) AND (deleted_at IS NULL))"
    t.index ["deleted_at"], name: "index_stripe_category_mappings_on_deleted_at"
    t.index ["general_account_id"], name: "index_stripe_category_mappings_on_general_account_id"
    t.index ["legal_entity_id"], name: "index_stripe_category_mappings_on_legal_entity_id"
    t.index ["team_id"], name: "index_stripe_category_mappings_on_team_id"
  end

  create_table "stripe_events", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "event_type"
    t.string "object_id"
    t.datetime "updated_at", null: false
    t.string "webhook_id"
  end

  create_table "stripe_fee_invoices", force: :cascade do |t|
    t.string "account_key", null: false
    t.datetime "created_at", null: false
    t.integer "declared_fee_cents"
    t.datetime "declared_fee_fetched_at"
    t.datetime "deleted_at"
    t.text "notes"
    t.date "period_month", null: false
    t.string "reference"
    t.datetime "updated_at", null: false
    t.index ["account_key", "period_month"], name: "index_stripe_fee_invoices_on_account_and_month_live", unique: true, where: "(deleted_at IS NULL)"
    t.index ["deleted_at"], name: "index_stripe_fee_invoices_on_deleted_at"
  end

  create_table "stripe_payouts", force: :cascade do |t|
    t.string "account_key", null: false
    t.bigint "amount_cents", null: false
    t.date "arrival_date"
    t.boolean "automatic"
    t.bigint "cash_account_id"
    t.datetime "created_at", null: false
    t.string "currency", default: "EUR", null: false
    t.datetime "deleted_at"
    t.string "status"
    t.string "stripe_id", null: false
    t.datetime "synced_at"
    t.datetime "updated_at", null: false
    t.index ["account_key", "stripe_id"], name: "index_stripe_payouts_on_account_and_id", unique: true, where: "(deleted_at IS NULL)"
    t.index ["arrival_date"], name: "index_stripe_payouts_on_arrival_date"
    t.index ["cash_account_id"], name: "index_stripe_payouts_on_cash_account_id"
    t.index ["deleted_at"], name: "index_stripe_payouts_on_deleted_at"
  end

  create_table "subscriptions", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.string "email"
    t.boolean "newsletter"
    t.datetime "updated_at", null: false
  end

  create_table "tasks", force: :cascade do |t|
    t.bigint "bundle_id", null: false
    t.datetime "created_at", null: false
    t.datetime "deleted_at", precision: nil
    t.text "description"
    t.date "due_date"
    t.string "name"
    t.bigint "project_id", null: false
    t.string "status"
    t.datetime "updated_at", null: false
    t.index ["bundle_id"], name: "index_tasks_on_bundle_id"
    t.index ["project_id"], name: "index_tasks_on_project_id"
  end

  create_table "team_budgets", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.bigint "expense_cents", default: 0, null: false
    t.text "notes"
    t.bigint "revenue_cents", default: 0, null: false
    t.bigint "team_id", null: false
    t.datetime "updated_at", null: false
    t.integer "year", null: false
    t.index ["team_id", "year"], name: "index_team_budgets_on_team_id_and_year", unique: true
    t.index ["team_id"], name: "index_team_budgets_on_team_id"
    t.check_constraint "revenue_cents >= 0 AND expense_cents >= 0", name: "team_budgets_amounts_positive"
  end

  create_table "team_memberships", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.bigint "human_id", null: false
    t.string "role", default: "member", null: false
    t.bigint "team_id", null: false
    t.datetime "updated_at", null: false
    t.index ["deleted_at"], name: "index_team_memberships_on_deleted_at"
    t.index ["human_id"], name: "index_team_memberships_on_human_id"
    t.index ["team_id", "human_id"], name: "index_team_memberships_on_team_id_and_human_id", unique: true
    t.index ["team_id"], name: "index_team_memberships_on_team_id"
  end

  create_table "teams", force: :cascade do |t|
    t.string "analytic_code"
    t.datetime "created_at", null: false
    t.datetime "deleted_at", precision: nil
    t.text "description"
    t.string "kind"
    t.string "name"
    t.bigint "parent_id"
    t.datetime "updated_at", null: false
    t.index ["analytic_code"], name: "index_teams_on_analytic_code", unique: true
    t.index ["parent_id"], name: "index_teams_on_parent_id"
  end

  create_table "third_parties", force: :cascade do |t|
    t.boolean "active", default: true, null: false
    t.string "code", null: false
    t.datetime "created_at", null: false
    t.bigint "customer_id"
    t.datetime "deleted_at"
    t.string "email"
    t.bigint "human_id"
    t.string "iban"
    t.string "kind", null: false
    t.string "name", null: false
    t.text "notes"
    t.datetime "updated_at", null: false
    t.boolean "vat_exempt", default: false, null: false
    t.string "vat_number"
    t.index ["code"], name: "index_third_parties_on_code", unique: true
    t.index ["customer_id"], name: "index_third_parties_on_customer_id"
    t.index ["deleted_at"], name: "index_third_parties_on_deleted_at"
    t.index ["human_id"], name: "index_third_parties_on_human_id"
  end

  create_table "unavailabilities", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "date"
    t.bigint "lodging_id", null: false
    t.datetime "updated_at", null: false
    t.index ["lodging_id"], name: "index_unavailabilities_on_lodging_id"
  end

  create_table "user_login_links", force: :cascade do |t|
    t.datetime "consumed_at"
    t.datetime "created_at", null: false
    t.datetime "expires_at", null: false
    t.string "token_digest", null: false
    t.datetime "updated_at", null: false
    t.bigint "user_id", null: false
    t.index ["token_digest"], name: "index_user_login_links_on_token_digest"
    t.index ["user_id", "created_at"], name: "index_user_login_links_on_user_id_and_created_at"
  end

  create_table "users", force: :cascade do |t|
    t.string "access_roles", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.string "email", default: "", null: false
    t.string "encrypted_password", default: "", null: false
    t.bigint "human_id"
    t.boolean "new_interface", default: false, null: false
    t.boolean "notify_by_email", default: true, null: false
    t.datetime "remember_created_at"
    t.datetime "reset_password_sent_at"
    t.string "reset_password_token"
    t.boolean "restricted_to_experiences", default: false, null: false
    t.datetime "updated_at", null: false
    t.index ["email"], name: "index_users_on_email", unique: true
    t.index ["human_id"], name: "index_users_on_human_id"
    t.index ["reset_password_token"], name: "index_users_on_reset_password_token", unique: true
  end

  create_table "van_bookings", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "deleted_at"
    t.string "email"
    t.string "firstname"
    t.date "from_date"
    t.string "group_name"
    t.string "lastname"
    t.text "notes"
    t.string "phone"
    t.integer "price_cents"
    t.string "status"
    t.date "to_date"
    t.string "token"
    t.datetime "updated_at", null: false
    t.integer "vehicles", default: 1, null: false
    t.index ["deleted_at"], name: "index_van_bookings_on_deleted_at"
    t.index ["from_date", "to_date"], name: "index_van_bookings_on_from_date_and_to_date"
  end

  create_table "vat_returns", force: :cascade do |t|
    t.bigint "legal_entity_id", null: false
    t.bigint "user_id"
    t.date "period_start", null: false
    t.date "period_end", null: false
    t.date "filed_on", null: false
    t.bigint "declared_cents", null: false
    t.jsonb "grids", default: {}, null: false
    t.bigint "journal_entry_ids", default: [], null: false, array: true
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["legal_entity_id", "period_start"], name: "index_vat_returns_on_legal_entity_id_and_period_start", unique: true
    t.index ["legal_entity_id"], name: "index_vat_returns_on_legal_entity_id"
    t.index ["user_id"], name: "index_vat_returns_on_user_id"
  end

  create_table "vat_treatments", force: :cascade do |t|
    t.bigint "journal_entry_id", null: false
    t.bigint "user_id"
    t.string "treatment", null: false
    t.datetime "created_at", null: false
    t.datetime "updated_at", null: false
    t.index ["journal_entry_id"], name: "index_vat_treatments_on_journal_entry_id", unique: true
    t.index ["user_id"], name: "index_vat_treatments_on_user_id"
  end

  create_table "versions", force: :cascade do |t|
    t.datetime "created_at"
    t.string "event", null: false
    t.bigint "item_id", null: false
    t.string "item_type", null: false
    t.text "object"
    t.text "object_changes"
    t.string "whodunnit"
    t.index ["item_type", "item_id"], name: "index_versions_on_item_type_and_item_id"
  end

  create_table "watchman_notes", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.date "date"
    t.text "note"
    t.datetime "updated_at", null: false
    t.index ["date"], name: "index_watchman_notes_on_date"
  end

  create_table "website_rebuilds", force: :cascade do |t|
    t.datetime "created_at", null: false
    t.datetime "dispatched_at"
    t.string "error_message"
    t.datetime "last_requested_at", null: false
    t.datetime "requested_at", null: false
    t.integer "requests_count", default: 1, null: false
    t.string "response_code"
    t.string "status", default: "pending", null: false
    t.string "trigger", default: "publication", null: false
    t.datetime "updated_at", null: false
    t.index ["status", "requested_at"], name: "index_website_rebuilds_on_status_and_requested_at"
  end

  add_foreign_key "account_entries", "account_entries", column: "reversal_of_id"
  add_foreign_key "account_entries", "account_settlements"
  add_foreign_key "account_entries", "account_statements"
  add_foreign_key "account_entries", "catalog_items"
  add_foreign_key "account_entries", "member_accounts"
  add_foreign_key "account_entries", "paper_sheets"
  add_foreign_key "account_reviews", "fiscal_years"
  add_foreign_key "account_reviews", "general_accounts"
  add_foreign_key "account_reviews", "users"
  add_foreign_key "account_settlements", "account_entries"
  add_foreign_key "account_settlements", "member_accounts"
  add_foreign_key "account_statements", "member_accounts"
  add_foreign_key "active_storage_attachments", "active_storage_blobs", column: "blob_id"
  add_foreign_key "active_storage_variant_records", "active_storage_blobs", column: "blob_id"
  add_foreign_key "agenda_item_notes", "agenda_items"
  add_foreign_key "agenda_item_notes", "gatherings"
  add_foreign_key "agenda_items", "gatherings"
  add_foreign_key "agenda_items", "humans", column: "author_id"
  add_foreign_key "agenda_items", "humans", column: "carrier_id"
  add_foreign_key "airbnb_reservations", "lodgings"
  add_foreign_key "allocation_rules", "analytic_accounts"
  add_foreign_key "allocation_rules", "cash_accounts"
  add_foreign_key "allocation_rules", "events"
  add_foreign_key "allocation_rules", "general_accounts"
  add_foreign_key "allocation_rules", "legal_entities"
  add_foreign_key "allocation_rules", "teams"
  add_foreign_key "allocation_suggestions", "allocation_rules"
  add_foreign_key "allocation_suggestions", "analytic_accounts"
  add_foreign_key "allocation_suggestions", "cash_entries"
  add_foreign_key "allocation_suggestions", "events"
  add_foreign_key "allocation_suggestions", "general_accounts"
  add_foreign_key "allocation_suggestions", "legal_entities"
  add_foreign_key "allocation_suggestions", "teams"
  add_foreign_key "analytic_accounts", "teams"
  add_foreign_key "approved_balances", "approved_statements"
  add_foreign_key "approved_balances", "general_accounts"
  add_foreign_key "approved_statements", "fiscal_years"
  add_foreign_key "bar_consumptions", "catalog_items"
  add_foreign_key "bar_consumptions", "stays"
  add_foreign_key "batch_cooking_cooks", "batch_cooking_sessions"
  add_foreign_key "batch_cooking_cooks", "humans"
  add_foreign_key "batch_cooking_servings", "batch_cooking_sessions"
  add_foreign_key "batch_cooking_servings", "member_accounts"
  add_foreign_key "batch_cooking_sessions", "users", column: "created_by_id"
  add_foreign_key "booking_page_views", "bookings"
  add_foreign_key "bookings", "lodgings"
  add_foreign_key "budget_lines", "general_accounts"
  add_foreign_key "budget_lines", "legal_entities"
  add_foreign_key "budget_lines", "teams"
  add_foreign_key "bundles", "projects"
  add_foreign_key "bundles", "teams"
  add_foreign_key "carrier_statement_lines", "carrier_statements"
  add_foreign_key "carrier_statement_lines", "experience_bookings"
  add_foreign_key "carrier_statement_lines", "meal_orders"
  add_foreign_key "carrier_statements", "humans"
  add_foreign_key "carrier_statements", "purchase_invoices"
  add_foreign_key "carrier_statements", "third_parties"
  add_foreign_key "cash_accounts", "general_accounts"
  add_foreign_key "cash_accounts", "legal_entities"
  add_foreign_key "cash_allocations", "analytic_accounts"
  add_foreign_key "cash_allocations", "cash_entries"
  add_foreign_key "cash_allocations", "general_accounts"
  add_foreign_key "cash_allocations", "legal_entities"
  add_foreign_key "cash_allocations", "teams"
  add_foreign_key "cash_allocations", "third_parties"
  add_foreign_key "cash_counts", "cash_accounts"
  add_foreign_key "cash_counts", "cash_entries", column: "adjustment_cash_entry_id"
  add_foreign_key "cash_counts", "users", column: "counted_by_id"
  add_foreign_key "cash_entries", "cash_accounts"
  add_foreign_key "cash_entries", "cash_motifs"
  add_foreign_key "cash_entries", "consignors"
  add_foreign_key "cash_motifs", "general_accounts"
  add_foreign_key "cash_motifs", "legal_entities"
  add_foreign_key "cash_motifs", "teams"
  add_foreign_key "cash_sheet_photos", "cash_accounts"
  add_foreign_key "cash_sheet_photos", "users", column: "uploaded_by_id"
  add_foreign_key "catalog_items", "consignors"
  add_foreign_key "catalog_prices", "catalog_items"
  add_foreign_key "catalog_prices", "third_parties"
  add_foreign_key "chat_conversations", "users", column: "creator_id", on_delete: :nullify
  add_foreign_key "chat_files", "chat_messages", column: "message_id", on_delete: :cascade
  add_foreign_key "chat_memberships", "chat_conversations", column: "conversation_id", on_delete: :cascade
  add_foreign_key "chat_memberships", "users", on_delete: :cascade
  add_foreign_key "chat_messages", "chat_conversations", column: "conversation_id", on_delete: :cascade
  add_foreign_key "chat_messages", "chat_messages", column: "parent_id", on_delete: :cascade
  add_foreign_key "chat_messages", "users", column: "author_id", on_delete: :nullify
  add_foreign_key "chat_reactions", "chat_messages", column: "message_id", on_delete: :cascade
  add_foreign_key "chat_reactions", "users", on_delete: :cascade
  add_foreign_key "chat_saved_messages", "chat_messages", column: "message_id", on_delete: :cascade
  add_foreign_key "chat_saved_messages", "users", on_delete: :cascade
  add_foreign_key "chat_thread_follows", "chat_messages", column: "message_id", on_delete: :cascade
  add_foreign_key "chat_thread_follows", "users", on_delete: :cascade
  add_foreign_key "coda_statements", "cash_accounts"
  add_foreign_key "coda_statements", "coda_imports"
  add_foreign_key "comments", "users", column: "author_id"
  add_foreign_key "compliance_deadlines", "compliance_obligations"
  add_foreign_key "compliance_deadlines", "purchase_invoices"
  add_foreign_key "compliance_deadlines", "users", column: "done_by_user_id"
  add_foreign_key "compliance_obligations", "legal_entities"
  add_foreign_key "compliance_obligations", "users", column: "responsible_user_id"
  add_foreign_key "consignment_report_lines", "catalog_items"
  add_foreign_key "consignment_report_lines", "consignment_reports"
  add_foreign_key "consignment_reports", "consignors"
  add_foreign_key "consignment_reports", "legal_entities"
  add_foreign_key "consignment_reports", "purchase_invoices"
  add_foreign_key "consignment_reports", "users", column: "verified_by_id"
  add_foreign_key "consignors", "humans"
  add_foreign_key "consignors", "third_parties"
  add_foreign_key "coworking_packs", "customers"
  add_foreign_key "coworking_reservations", "coworking_packs"
  add_foreign_key "coworking_reservations", "customers"
  add_foreign_key "customer_bank_accounts", "customers"
  add_foreign_key "customers", "humans"
  add_foreign_key "cycle_actions", "cycle_actions", column: "copied_from_id"
  add_foreign_key "cycle_actions", "cycle_actions", column: "deferred_from_id"
  add_foreign_key "cycle_actions", "cycles"
  add_foreign_key "cycle_actions", "humans"
  add_foreign_key "cycle_actions", "humans", column: "delegate_to_human_id"
  add_foreign_key "cycle_actions", "teams"
  add_foreign_key "cycle_targets", "cycles"
  add_foreign_key "cycle_targets", "humans"
  add_foreign_key "decisions", "agenda_items", on_delete: :nullify
  add_foreign_key "decisions", "gatherings", on_delete: :nullify
  add_foreign_key "decisions", "humans", column: "recorded_by_id"
  add_foreign_key "decisions", "project_topics", on_delete: :nullify
  add_foreign_key "decisions", "projects", on_delete: :nullify
  add_foreign_key "document_files", "document_folders"
  add_foreign_key "document_files", "ledger_documents", on_delete: :nullify
  add_foreign_key "document_files", "users", column: "uploaded_by_id"
  add_foreign_key "document_folders", "document_folders", column: "parent_id"
  add_foreign_key "document_folders", "users", column: "created_by_id"
  add_foreign_key "event_costs", "events"
  add_foreign_key "event_organizers", "events"
  add_foreign_key "event_organizers", "humans"
  add_foreign_key "event_settlement_lines", "event_settlements"
  add_foreign_key "event_settlement_lines", "humans"
  add_foreign_key "event_settlement_lines", "purchase_invoices"
  add_foreign_key "event_settlement_lines", "third_parties"
  add_foreign_key "event_settlements", "events"
  add_foreign_key "events", "event_categories"
  add_foreign_key "events", "teams"
  add_foreign_key "expense_lines", "analytic_accounts"
  add_foreign_key "expense_lines", "expense_reports"
  add_foreign_key "expense_lines", "general_accounts"
  add_foreign_key "expense_lines", "purchase_invoices"
  add_foreign_key "expense_lines", "teams"
  add_foreign_key "expense_reports", "fiscal_years"
  add_foreign_key "expense_reports", "humans"
  add_foreign_key "expense_reports", "legal_entities"
  add_foreign_key "expense_reports", "users", column: "created_by_id"
  add_foreign_key "experience_availabilities", "experiences"
  add_foreign_key "experience_bookings", "experience_availabilities"
  add_foreign_key "experience_bookings", "humans", column: "outcome_recorded_by_id"
  add_foreign_key "experience_bookings", "humans", column: "performed_by_id"
  add_foreign_key "experience_bookings", "stays"
  add_foreign_key "experience_carriers", "experiences"
  add_foreign_key "experience_carriers", "humans"
  add_foreign_key "experiences", "humans"
  add_foreign_key "experiences", "teams"
  add_foreign_key "fiscal_years", "legal_entities"
  add_foreign_key "fixed_asset_depreciations", "fiscal_years"
  add_foreign_key "fixed_asset_depreciations", "fixed_assets"
  add_foreign_key "fixed_assets", "general_accounts"
  add_foreign_key "fixed_assets", "general_accounts", column: "depreciation_account_id"
  add_foreign_key "fixed_assets", "general_accounts", column: "expense_account_id"
  add_foreign_key "fixed_assets", "legal_entities"
  add_foreign_key "fixed_assets", "teams"
  add_foreign_key "gathering_action_humans", "gathering_actions"
  add_foreign_key "gathering_action_humans", "humans"
  add_foreign_key "gathering_actions", "gatherings"
  add_foreign_key "gathering_teams", "gatherings"
  add_foreign_key "gathering_teams", "teams"
  add_foreign_key "gatherings", "gathering_categories"
  add_foreign_key "gift_voucher_redemptions", "coworking_packs"
  add_foreign_key "gift_voucher_redemptions", "gift_vouchers"
  add_foreign_key "gift_voucher_redemptions", "journal_entries"
  add_foreign_key "gift_voucher_redemptions", "stays"
  add_foreign_key "gift_voucher_redemptions", "users"
  add_foreign_key "guide_page_revisions", "guide_pages"
  add_foreign_key "guide_page_revisions", "users"
  add_foreign_key "guide_pages", "guide_chapters"
  add_foreign_key "guide_pages", "users", column: "last_editor_id"
  add_foreign_key "guide_screen_links", "guide_pages"
  add_foreign_key "guide_screen_links", "users"
  add_foreign_key "guide_table_comments", "guide_table_rows"
  add_foreign_key "guide_table_comments", "users"
  add_foreign_key "guide_table_rows", "guide_tables"
  add_foreign_key "guide_tables", "guide_chapters"
  add_foreign_key "guide_tables", "users", column: "created_by_id"
  add_foreign_key "guide_tables", "users", column: "last_editor_id"
  add_foreign_key "household_members", "households"
  add_foreign_key "household_members", "humans"
  add_foreign_key "human_roles", "humans"
  add_foreign_key "human_roles", "roles"
  add_foreign_key "humans", "third_parties", column: "carrier_payee_id"
  add_foreign_key "journal_entries", "fiscal_years"
  add_foreign_key "journal_entries", "journal_entries", column: "reversal_of_id"
  add_foreign_key "journal_entries", "legal_entities"
  add_foreign_key "journal_lines", "analytic_accounts"
  add_foreign_key "journal_lines", "general_accounts"
  add_foreign_key "journal_lines", "journal_entries"
  add_foreign_key "journal_lines", "letterings"
  add_foreign_key "journal_lines", "teams"
  add_foreign_key "journal_lines", "third_parties"
  add_foreign_key "letterings", "general_accounts"
  add_foreign_key "letterings", "legal_entities"
  add_foreign_key "letterings", "third_parties"
  add_foreign_key "letterings", "users"
  add_foreign_key "liabilities", "general_accounts"
  add_foreign_key "liabilities", "legal_entities"
  add_foreign_key "liabilities", "teams"
  add_foreign_key "liabilities", "third_parties"
  add_foreign_key "linen_orders", "stays"
  add_foreign_key "lodging_compositions", "lodgings", column: "component_lodging_id"
  add_foreign_key "lodging_compositions", "lodgings", column: "composite_lodging_id"
  add_foreign_key "lodging_rooms", "lodgings"
  add_foreign_key "lodging_rooms", "rooms"
  add_foreign_key "mail_attachments", "mail_attachments", column: "embedded_in_id"
  add_foreign_key "mail_attachments", "mail_messages"
  add_foreign_key "mail_attachments", "purchase_invoices"
  add_foreign_key "mail_messages", "mail_accounts"
  add_foreign_key "mail_messages", "users", column: "handled_by_id"
  add_foreign_key "manual_entries", "journal_entries", column: "extourne_of_id"
  add_foreign_key "manual_entries", "legal_entities"
  add_foreign_key "manual_entries", "users"
  add_foreign_key "map_comments", "map_comments", column: "parent_id"
  add_foreign_key "map_comments", "map_features"
  add_foreign_key "map_comments", "users", column: "author_id"
  add_foreign_key "map_feature_venues", "map_features"
  add_foreign_key "map_features", "map_layers"
  add_foreign_key "map_features", "users", column: "created_by_id"
  add_foreign_key "map_layers", "users", column: "created_by_id"
  add_foreign_key "map_notes", "users", column: "author_id"
  add_foreign_key "map_sketches", "users", column: "created_by_id"
  add_foreign_key "map_tasks", "users", column: "created_by_id"
  add_foreign_key "mcp_grants", "mcp_clients"
  add_foreign_key "mcp_grants", "users"
  add_foreign_key "mcp_tokens", "mcp_clients"
  add_foreign_key "mcp_tokens", "users"
  add_foreign_key "meal_orders", "humans", column: "responsible_human_id"
  add_foreign_key "meal_orders", "stays"
  add_foreign_key "member_accounts", "households"
  add_foreign_key "member_accounts", "humans"
  add_foreign_key "notifications", "users", column: "actor_id"
  add_foreign_key "notifications", "users", column: "recipient_id"
  add_foreign_key "paper_sheets", "member_accounts"
  add_foreign_key "paper_sheets", "users", column: "encoded_by_id"
  add_foreign_key "party_reservations", "payments"
  add_foreign_key "party_reservations", "stays"
  add_foreign_key "payments", "bookings"
  add_foreign_key "payments", "cash_entries", on_delete: :nullify
  add_foreign_key "payments", "coworking_packs"
  add_foreign_key "payments", "space_bookings"
  add_foreign_key "payments", "stays"
  add_foreign_key "phone_calls", "humans", column: "on_call_human_id"
  add_foreign_key "plant_species", "users", column: "created_by_id"
  add_foreign_key "plant_varieties", "plant_species", column: "plant_species_id"
  add_foreign_key "plants", "map_features"
  add_foreign_key "plants", "plant_species", column: "plant_species_id"
  add_foreign_key "plants", "plant_varieties"
  add_foreign_key "plants", "users", column: "created_by_id"
  add_foreign_key "project_carriers", "humans"
  add_foreign_key "project_carriers", "projects"
  add_foreign_key "project_notes", "projects"
  add_foreign_key "project_notes", "users", column: "author_id", on_delete: :nullify
  add_foreign_key "project_notes", "users", column: "editor_id", on_delete: :nullify
  add_foreign_key "project_points", "projects"
  add_foreign_key "project_points", "users", column: "author_id", on_delete: :nullify
  add_foreign_key "project_topics", "agenda_items", on_delete: :nullify
  add_foreign_key "project_topics", "projects"
  add_foreign_key "project_topics", "tasks", on_delete: :nullify
  add_foreign_key "project_topics", "users", column: "author_id", on_delete: :nullify
  add_foreign_key "project_visits", "projects"
  add_foreign_key "project_visits", "users", on_delete: :cascade
  add_foreign_key "projects", "document_folders", on_delete: :nullify
  add_foreign_key "projects", "humans"
  add_foreign_key "projects", "teams"
  add_foreign_key "purchase_invoice_lines", "analytic_accounts"
  add_foreign_key "purchase_invoice_lines", "general_accounts"
  add_foreign_key "purchase_invoice_lines", "purchase_invoices"
  add_foreign_key "purchase_invoice_lines", "teams"
  add_foreign_key "purchase_invoices", "legal_entities"
  add_foreign_key "purchase_invoices", "purchase_invoices", column: "credited_invoice_id"
  add_foreign_key "purchase_invoices", "teams", column: "validation_team_id"
  add_foreign_key "purchase_invoices", "third_parties"
  add_foreign_key "purchase_invoices", "users", column: "validated_by_id"
  add_foreign_key "rate_versions", "rates"
  add_foreign_key "recurring_charges", "household_members"
  add_foreign_key "recurring_charges", "member_accounts"
  add_foreign_key "recurring_expenses", "general_accounts"
  add_foreign_key "recurring_expenses", "legal_entities"
  add_foreign_key "recurring_expenses", "third_parties"
  add_foreign_key "reservations", "bookings"
  add_foreign_key "reservations", "rooms"
  add_foreign_key "retreat_quotes", "stays", on_delete: :nullify
  add_foreign_key "revenue_mappings", "general_accounts"
  add_foreign_key "revenue_mappings", "teams"
  add_foreign_key "revenue_share_agreements", "lodgings"
  add_foreign_key "revenue_share_agreements", "third_parties", column: "beneficiary_third_party_id"
  add_foreign_key "revenue_share_statement_lines", "bookings"
  add_foreign_key "revenue_share_statement_lines", "revenue_share_statement_lines", column: "origin_line_id"
  add_foreign_key "revenue_share_statement_lines", "revenue_share_statements"
  add_foreign_key "revenue_share_statements", "revenue_share_agreements"
  add_foreign_key "sales_invoice_lines", "analytic_accounts"
  add_foreign_key "sales_invoice_lines", "general_accounts"
  add_foreign_key "sales_invoice_lines", "sales_invoices"
  add_foreign_key "sales_invoice_lines", "teams"
  add_foreign_key "sales_invoice_sources", "sales_invoices"
  add_foreign_key "sales_invoices", "customers"
  add_foreign_key "sales_invoices", "journal_entries"
  add_foreign_key "sales_invoices", "legal_entities"
  add_foreign_key "sales_invoices", "sales_invoices", column: "credited_invoice_id"
  add_foreign_key "sales_invoices", "third_parties"
  add_foreign_key "sent_emails", "customers"
  add_foreign_key "services", "general_accounts"
  add_foreign_key "services", "humans"
  add_foreign_key "shop_monthly_checks", "users", column: "validated_by_id"
  add_foreign_key "shop_settings", "general_accounts", column: "bread_account_id"
  add_foreign_key "shop_settings", "general_accounts", column: "craft_account_id"
  add_foreign_key "shop_settings", "general_accounts", column: "grocery_account_id"
  add_foreign_key "space_bookings", "events"
  add_foreign_key "space_reservations", "space_bookings"
  add_foreign_key "space_reservations", "spaces"
  add_foreign_key "stay_activity_wishes", "experience_bookings", on_delete: :nullify
  add_foreign_key "stay_activity_wishes", "experiences"
  add_foreign_key "stay_activity_wishes", "stays"
  add_foreign_key "stay_cautions", "stays"
  add_foreign_key "stay_change_requests", "stays"
  add_foreign_key "stay_items", "stays"
  add_foreign_key "stay_service_lines", "general_accounts"
  add_foreign_key "stay_service_lines", "services"
  add_foreign_key "stay_service_lines", "stays"
  add_foreign_key "stays", "customers"
  add_foreign_key "stripe_balance_transactions", "cash_accounts"
  add_foreign_key "stripe_balance_transactions", "payments"
  add_foreign_key "stripe_balance_transactions", "stripe_payouts"
  add_foreign_key "stripe_category_mappings", "general_accounts"
  add_foreign_key "stripe_category_mappings", "legal_entities"
  add_foreign_key "stripe_category_mappings", "teams"
  add_foreign_key "stripe_payouts", "cash_accounts"
  add_foreign_key "tasks", "bundles"
  add_foreign_key "tasks", "projects"
  add_foreign_key "team_budgets", "teams"
  add_foreign_key "team_memberships", "humans"
  add_foreign_key "team_memberships", "teams"
  add_foreign_key "teams", "teams", column: "parent_id"
  add_foreign_key "third_parties", "customers"
  add_foreign_key "third_parties", "humans"
  add_foreign_key "unavailabilities", "lodgings"
  add_foreign_key "user_login_links", "users"
  add_foreign_key "users", "humans"
  add_foreign_key "vat_returns", "legal_entities"
  add_foreign_key "vat_returns", "users"
  add_foreign_key "vat_treatments", "journal_entries"
  add_foreign_key "vat_treatments", "users"
end
