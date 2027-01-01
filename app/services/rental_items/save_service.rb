module RentalItems
  class SaveService < SaveRecordService
    saves :rental_item, :name, :description, :price, :photo, :photo_cache, :stock
  end
end
