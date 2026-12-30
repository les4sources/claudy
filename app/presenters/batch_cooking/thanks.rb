module BatchCooking
  # Le merci qui suit l'enregistrement d'une nouvelle session (Michael,
  # 2026-12-30) : les cuisiniers, et les personnes des familles servies ce
  # jour-là qui le leur chantent (`components/accounts/banquet`).
  class Thanks
    def initialize(session)
      @session = session
    end

    # nil quand il n'y a personne à remercier, ou personne pour le faire.
    def to_h
      return if cooks.empty? || guests.empty?

      { session_id: session.id, cooks: cooks.map { |human| AvatarProps.for(human) }, guests: guests }
    end

    private

    attr_reader :session

    # Les adultes d'abord : « Steph et Timéo ».
    def cooks
      @cooks ||= begin
        ids = session.cooks.map(&:human_id)
        children = HouseholdMember.active_on(session.cooked_on).where(human_id: ids, kind: "child").pluck(:human_id)
        Human.including_inactive.where(id: ids).sort_by { |human| [children.include?(human.id) ? 1 : 0, human.name] }
      end
    end

    # Un ménage mange avec tous ses membres présents ; un compte personnel, seul.
    def guests
      @guests ||= (household_guests + single_guests).uniq { |human, name| human&.id || name }
                                                    .reject { |human, _name| human && cooks.include?(human) }
                                                    .map { |human, name| AvatarProps.for(human, name: name) }
    end

    def household_guests
      members = HouseholdMember.active_on(session.cooked_on).where(household_id: accounts.filter_map(&:household_id)).ordered.to_a
      humans = Human.including_inactive.where(id: members.filter_map(&:human_id)).index_by(&:id)
      members.map { |member| [humans[member.human_id], member.name] }
    end

    def single_guests
      accounts.select { |account| account.household_id.nil? }.map { |account| [account.human, account.name] }
    end

    def accounts = @accounts ||= session.member_accounts.includes(:human).to_a
  end
end
