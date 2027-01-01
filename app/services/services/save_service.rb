module Services
  class SaveService < SaveRecordService
    saves :service, :name, :human_id, :summary, :description, :price, :general_account_id, :photo, :photo_cache
  end
end
