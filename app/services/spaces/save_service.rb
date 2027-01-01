module Spaces
  class SaveService < SaveRecordService
    saves :space, :name, :description, :code, :position, :capacity
  end
end
