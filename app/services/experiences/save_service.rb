module Experiences
  class SaveService < SaveRecordService
    saves :experience, :name, :human_id, :summary, :description, :price, :photo, :photo_cache, :fixed_price,
      :minimum_price, :min_participants, :max_participants, :duration, :duration_hours, :slug, :team_id,
      :carrier_hourly_rate, carrier_human_ids: []
  end
end
