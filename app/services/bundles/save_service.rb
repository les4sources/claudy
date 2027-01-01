module Bundles
  class SaveService < SaveRecordService
    saves :bundle, :name, :project_id, :team_id, :position
  end
end
