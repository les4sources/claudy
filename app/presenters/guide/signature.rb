# frozen_string_literal: true

module Guide
  # Qui a écrit, et quand : la signature d'un chapitre ou d'une version.
  module Signature
    module_function

    def person(user)
      AvatarProps.for(user&.linked_human, name: user&.display_name.presence || "Quelqu’un")
    end

    # « 19 octobre 2026 à 14h32 »
    def moment(time)
      "#{I18n.l(time, format: '%-d %B %Y')} à #{ShortHour.call(time.strftime('%H:%M'))}"
    end
  end
end
