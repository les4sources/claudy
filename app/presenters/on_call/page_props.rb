module OnCall
  # Ligne de garde (`on_call/show`) : qui décroche maintenant, qui tient le
  # téléphone les prochains jours, les réglages et les derniers appels.
  class PageProps
    UPCOMING_DAYS = 14
    RECENT_CALLS = 50

    def initialize(view:)
      @view = view
      @resolver = Resolver.new
    end

    def to_h
      {
        handover_hour: Config.handover_hour,
        now: now,
        settings: {
          number: PhoneNumber.display(Config.twilio_phone_number), token: Config.auth_token.present?, account: Config.account_sid.present?
        },
        days: (0...UPCOMING_DAYS).map { |offset| day_props(Resolver.new(duty_date: resolver.duty_date + offset)) },
        calls: calls,
        urls: { update: view.on_call_path, agenda: view.root_path }
      }
    end

    private

    attr_reader :view, :resolver

    def now
      {
        from: day_label(resolver.duty_date), to: day_label(resolver.duty_date + 1),
        on_call: person(resolver.on_call), backup: person(resolver.backup),
        fallback: PhoneNumber.display(Config.fallback_number)
      }
    end

    def person(human)
      human && { person: AvatarProps.for(human), phone: PhoneNumber.display(human.phone) }
    end

    def day_props(day)
      ringing = day.on_call
      {
        date: day.duty_date.iso8601, label: day_label(day.duty_date).capitalize, backup: day.backup&.name,
        watchers: day.titulars.map do |human_role|
          human = human_role.human
          { id: human_role.id, person: AvatarProps.for(human), ringing: human == ringing, reachable: human.phone.present?,
            url: view.phone_holder_on_call_path(human_role_id: human_role.id) }
        end
      }
    end

    def calls
      calls = PhoneCall.recent.includes(:on_call_human).limit(RECENT_CALLS).to_a
      ids = calls.flat_map { |call| call.attempts.map { |entry| entry["human_id"] } }.compact.uniq
      humans = Human.unscoped.where(id: ids).index_by(&:id)

      calls.map do |call|
        {
          id: call.id, at: I18n.l(call.created_at, format: "%-d %B %Y, %-Hh%M"),
          from: PhoneNumber.display(call.from_number) || call.from_number || "Masqué",
          on_call: call.on_call_human&.name, outcome: call.outcome, outcome_label: call.outcome_label,
          attempts: call.attempts.map { |attempt| attempt_label(attempt, humans) }
        }
      end
    end

    def attempt_label(attempt, humans)
      who = humans[attempt["human_id"]]&.name || PhoneNumber.display(attempt["number"])
      seconds = attempt["duration"].to_i
      "#{PhoneCall::STEP_LABELS[attempt['step']]} (#{who}) : #{attempt['status'] || '…'}#{" · #{seconds} s" if seconds.positive?}"
    end

    def day_label(date) = I18n.l(date, format: "%A %-d %B")
  end
end
