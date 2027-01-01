module Cycles
  class SaveService < SaveRecordService
    saves :cycle, :name, :start_date, :end_date
  end
end
