# L'heure telle qu'on l'écrit dans la nouvelle interface (Michael, 2026-12-21) :
# « 16:00 » → « 16h », « 10:40 » → « 10h40 ».
module ShortHour
  def self.call(time)
    return if time.blank?

    hours, minutes = time.split(":")
    "#{hours.to_i}h#{minutes unless minutes == '00'}"
  end
end
