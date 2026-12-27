# Les fils de commentaires de la carte (epic #348, phase 11) : la date d'un
# message, lisible d'un coup d'œil (« il y a 2 h »).
module MapCommentsHelper
  def map_comment_relative_time(time, now: Time.current)
    seconds = (now - time).to_i
    if seconds < 60 then "à l'instant"
    elsif seconds < 3600 then "il y a #{seconds / 60} min"
    elsif seconds < 86_400 then "il y a #{seconds / 3600} h"
    elsif seconds < 7 * 86_400 then "il y a #{seconds / 86_400} j"
    else I18n.l(time.to_date, format: "%-d %B %Y").sub(/\A1 /, "1er ")
    end
  end
end
