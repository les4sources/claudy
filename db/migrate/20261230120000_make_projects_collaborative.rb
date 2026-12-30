# Un projet devient un espace de travail à plusieurs (Michael, 2026-12-30) :
# porteurs, points d'étape, discussions, notes, dossier de documents, décisions.
#
# Rien de ce qui existe ne se perd :
# - qui portait le projet en devient le premier porteur (`human_id` reste en
#   base, facultatif, plus lu) ;
# - sa description devient une note, « Pourquoi ce projet » ;
# - son fil de commentaires devient « Discussion générale », celui d'une tâche
#   une discussion à son nom.
class MakeProjectsCollaborative < ActiveRecord::Migration[8.1]
  def up
    create_table :project_carriers do |t|
      t.references :project, null: false, foreign_key: true, index: false
      t.references :human, null: false, foreign_key: true
      t.timestamps
      t.index %i[project_id human_id], unique: true
    end

    create_table :project_points do |t|
      t.references :project, null: false, foreign_key: true, index: false
      t.references :author, foreign_key: { to_table: :users, on_delete: :nullify }
      t.text :body, null: false
      t.timestamps
      t.index %i[project_id created_at]
    end

    create_table :project_topics do |t|
      t.references :project, null: false, foreign_key: true
      t.references :author, foreign_key: { to_table: :users, on_delete: :nullify }
      t.references :task, foreign_key: { on_delete: :nullify }
      t.references :agenda_item, foreign_key: { on_delete: :nullify }
      t.string :title, null: false
      t.datetime :deleted_at
      t.timestamps
    end

    create_table :project_notes do |t|
      t.references :project, null: false, foreign_key: true
      t.references :author, foreign_key: { to_table: :users, on_delete: :nullify }
      t.references :editor, foreign_key: { to_table: :users, on_delete: :nullify }
      t.string :title, null: false
      t.text :body_html
      t.datetime :deleted_at
      t.timestamps
    end

    create_table :project_visits do |t|
      t.references :project, null: false, foreign_key: true, index: false
      t.references :user, null: false, foreign_key: { on_delete: :cascade }
      t.datetime :last_seen_at, null: false
      t.datetime :previous_seen_at
      t.jsonb :reads, null: false, default: {}
      t.timestamps
      t.index %i[project_id user_id], unique: true
    end

    add_reference :projects, :document_folder, foreign_key: { on_delete: :nullify }
    add_column :projects, :last_nudged_on, :date
    add_reference :decisions, :project, foreign_key: { on_delete: :nullify }
    add_reference :decisions, :project_topic, foreign_key: { on_delete: :nullify }
    change_column_null :projects, :human_id, true

    move_data_in
  end

  def down
    execute <<~SQL
      UPDATE comments SET commentable_type = CASE WHEN t.task_id IS NULL THEN 'Project' ELSE 'Task' END,
                          commentable_id = COALESCE(t.task_id, t.project_id)
      FROM project_topics t WHERE comments.commentable_type = 'ProjectTopic' AND comments.commentable_id = t.id
    SQL
    execute <<~SQL
      UPDATE action_text_rich_texts r SET record_type = 'Project', record_id = n.project_id, name = 'description'
      FROM (SELECT DISTINCT ON (project_id) id, project_id FROM project_notes WHERE title = 'Pourquoi ce projet' ORDER BY project_id, id) n
      WHERE r.record_type = 'ProjectNote' AND r.record_id = n.id AND r.name = 'body'
        AND NOT EXISTS (SELECT 1 FROM action_text_rich_texts o WHERE o.record_type = 'Project' AND o.record_id = n.project_id AND o.name = 'description')
    SQL
    execute "DELETE FROM action_text_rich_texts WHERE record_type = 'ProjectNote'"
    execute <<~SQL
      UPDATE projects SET human_id = COALESCE((SELECT human_id FROM project_carriers c WHERE c.project_id = projects.id ORDER BY c.id LIMIT 1),
                                              (SELECT MIN(id) FROM humans))
      WHERE human_id IS NULL
    SQL
    change_column_null :projects, :human_id, false
    remove_reference :decisions, :project_topic
    remove_reference :decisions, :project
    remove_column :projects, :last_nudged_on
    remove_reference :projects, :document_folder
    drop_table :project_visits
    drop_table :project_notes
    drop_table :project_topics
    drop_table :project_points
    drop_table :project_carriers
  end

  private

  def move_data_in
    execute <<~SQL
      INSERT INTO project_carriers (project_id, human_id, created_at, updated_at)
      SELECT id, human_id, created_at, NOW() FROM projects WHERE human_id IS NOT NULL
    SQL
    execute "UPDATE bundles SET name = 'À faire' WHERE name = 'Actions du projet'"
    move_comments
    move_descriptions
  end

  def move_comments
    execute <<~SQL
      INSERT INTO project_topics (project_id, author_id, title, created_at, updated_at)
      SELECT DISTINCT ON (c.commentable_id) c.commentable_id, c.author_id, 'Discussion générale', c.created_at, c.created_at
      FROM comments c JOIN projects p ON p.id = c.commentable_id
      WHERE c.commentable_type = 'Project' ORDER BY c.commentable_id, c.created_at, c.id
    SQL
    execute <<~SQL
      INSERT INTO project_topics (project_id, author_id, task_id, title, created_at, updated_at)
      SELECT DISTINCT ON (t.id) t.project_id, c.author_id, t.id, t.name, c.created_at, c.created_at
      FROM comments c JOIN tasks t ON t.id = c.commentable_id
      WHERE c.commentable_type = 'Task' ORDER BY t.id, c.created_at, c.id
    SQL
    execute <<~SQL
      UPDATE comments SET commentable_type = 'ProjectTopic', commentable_id = t.id FROM project_topics t
      WHERE (comments.commentable_type = 'Project' AND t.task_id IS NULL AND comments.commentable_id = t.project_id)
         OR (comments.commentable_type = 'Task' AND comments.commentable_id = t.task_id)
    SQL
  end

  # Une description vide (`<div></div>`) ne devient pas une note ; une image
  # seule, si.
  def move_descriptions
    execute <<~SQL
      INSERT INTO project_notes (project_id, author_id, editor_id, title, body_html, created_at, updated_at)
      SELECT p.id, u.id, u.id, 'Pourquoi ce projet', r.body, r.created_at, r.updated_at
      FROM action_text_rich_texts r
      JOIN projects p ON p.id = r.record_id
      LEFT JOIN LATERAL (SELECT id FROM users WHERE users.human_id = p.human_id ORDER BY id LIMIT 1) u ON TRUE
      WHERE r.record_type = 'Project' AND r.name = 'description'
        AND (r.body LIKE '%<action-text-attachment%'
             OR TRIM(REPLACE(REGEXP_REPLACE(r.body, '<[^>]*>', '', 'g'), '&nbsp;', '')) <> '')
    SQL
    execute <<~SQL
      UPDATE action_text_rich_texts r SET record_type = 'ProjectNote', record_id = n.id, name = 'body'
      FROM project_notes n WHERE r.record_type = 'Project' AND r.name = 'description' AND r.record_id = n.project_id
    SQL
  end
end
