module Tasks
  class SaveService < SaveRecordService
    saves :task, :name, :description, :due_date, :status, :bundle_id, :project_id, human_ids: []
  end
end
