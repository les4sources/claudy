module GatheringCategories
  class SaveService < SaveRecordService
    saves :gathering_category, :name, :kind, :color, :default_start_time, :default_duration_minutes,
      :agenda_enabled, :actions_enabled, :notes_enabled, :report_enabled
  end
end
