# La messagerie interne (Michael, 2026-12-30) : elle remplace Slack. Canaux
# ouverts par rôle, canaux privés et pings, messages et leurs fils, réactions,
# fichiers, et ce que chacun·e garde pour soi (lu, favori, mis de côté).
class CreateChat < ActiveRecord::Migration[8.1]
  def change
    create_table :chat_conversations do |t|
      t.string :kind, null: false
      t.string :name
      t.string :about
      t.string :access_roles, array: true, null: false, default: []
      t.references :creator, foreign_key: { to_table: :users, on_delete: :nullify }
      # Les personnes d'un ping (« 3-12 ») : écrire deux fois aux mêmes rouvre le même.
      t.string :ping_key, index: { unique: true }
      t.timestamps
    end

    create_table :chat_memberships do |t|
      t.references :conversation, null: false, foreign_key: { to_table: :chat_conversations, on_delete: :cascade }, index: false
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.boolean :favorite, null: false, default: false
      t.string :notify, null: false, default: "all"
      t.bigint :last_read_id, null: false, default: 0
      t.timestamps
      t.index %i[conversation_id user_id], unique: true
    end

    create_table :chat_messages do |t|
      t.references :conversation, null: false, foreign_key: { to_table: :chat_conversations, on_delete: :cascade }, index: false
      t.references :author, foreign_key: { to_table: :users, on_delete: :nullify }
      t.references :parent, foreign_key: { to_table: :chat_messages, on_delete: :cascade }, index: false
      t.boolean :also_in_channel, null: false, default: false
      t.text :body_html, null: false, default: ""
      t.text :body_text, null: false, default: ""
      t.bigint :mentions, array: true, null: false, default: []
      t.boolean :mentions_all, null: false, default: false
      t.string :client_key
      t.datetime :edited_at
      t.datetime :deleted_at
      # Dernier changement visible (texte, réaction, réponse, suppression) : ce
      # que les écrans ouverts redemandent.
      t.datetime :touched_at, null: false, index: true
      t.timestamps
      t.index %i[conversation_id id]
      t.index %i[parent_id id]
      t.index %i[author_id client_key], unique: true, where: "client_key IS NOT NULL"
    end

    create_table :chat_files do |t|
      t.references :message, null: false, foreign_key: { to_table: :chat_messages, on_delete: :cascade }
      t.string :name, null: false
      t.string :kind, null: false
      t.integer :position, null: false, default: 0
      t.integer :width
      t.integer :height
      t.timestamps
    end

    create_table :chat_reactions do |t|
      t.references :message, null: false, foreign_key: { to_table: :chat_messages, on_delete: :cascade }, index: false
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.string :emoji, null: false
      t.timestamps
      t.index %i[message_id user_id emoji], unique: true
    end

    create_table :chat_saved_messages do |t|
      t.references :message, null: false, foreign_key: { to_table: :chat_messages, on_delete: :cascade }
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.timestamps
      t.index %i[user_id message_id], unique: true
    end

    create_table :chat_thread_follows do |t|
      t.references :message, null: false, foreign_key: { to_table: :chat_messages, on_delete: :cascade }
      t.references :user, null: false, foreign_key: { on_delete: :cascade }, index: false
      t.bigint :last_read_id, null: false, default: 0
      t.timestamps
      t.index %i[user_id message_id], unique: true
    end
  end
end
