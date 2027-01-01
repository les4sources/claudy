module EventCategories
  class SaveService < SaveRecordService
    saves :event_category, :name, :color, :pole
  end
end
