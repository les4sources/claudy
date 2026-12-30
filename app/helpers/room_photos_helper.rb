# La photo d'une chambre : `images/rooms/<code>.jpg`. Toutes n'en ont pas (Tiny,
# Parking), et demander à Vite une image absente fait tomber la page en
# production : on rend alors nil.
module RoomPhotosHelper
  def room_photo_path(room)
    return if room.code.blank?

    file = "images/rooms/#{room.code}.jpg"
    vite_asset_path(file) if Rails.root.join("app/frontend", file).exist?
  end
end
