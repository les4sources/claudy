module Products
  class SaveService < SaveRecordService
    saves :product, :name, :price, :stock, :photo, :description
  end
end
