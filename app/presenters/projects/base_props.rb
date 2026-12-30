# frozen_string_literal: true

module Projects
  # Ce que les écrans des projets ont en commun.
  class BaseProps
    private

    attr_reader :view, :now

    def today = now.to_date
    def me_id = @user.human_id
    def ago(time) = Ago.call(time, now)

    def person(human) = AvatarProps.for(human).merge(id: human.id)
    def link(record, url) = { name: record.name, url: url }

    # Un compte et la personne derrière ; son nom écrit « toi » côté écran.
    def author(user)
      AvatarProps.for(user&.linked_human, name: user ? user_name(user) : "Quelqu’un").merge(me: user.present? && user.id == @user.id)
    end

    def user_name(user) = user.linked_human&.name.presence || user.email.split("@").first

    # « 10 janvier », avec l'année quand ce n'est pas celle-ci.
    def due(date, late:) = ({ label: Ago.day(date, today), late: late } if date)

    def late?(task) = task.due_date.present? && task.due_date < today && TaskStats.open?(task)

    def people = Human.order(:name).map { |human| person(human) }

    def editor
      { direct_upload_url: view.rails_direct_uploads_url, blob_url_template: view.rails_service_blob_url(":signed_id", ":filename") }
    end

    def rich(text) = (text.to_s if text&.body.present?)
  end
end
