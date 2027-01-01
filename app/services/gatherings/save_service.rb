module Gatherings
  class SaveService < SaveRecordService
    saves :gathering, :name, :gathering_category_id, :location, :notes, :starts_at_date, :starts_at_time,
      :ends_at_date, :ends_at_time

    private

    def before_save(_submitted)
      gathering.starts_at = Time.zone.parse("#{gathering.starts_at_date} #{gathering.starts_at_time}")
      gathering.ends_at = Time.zone.parse("#{gathering.ends_at_date} #{gathering.ends_at_time}")
    end

    # Après la sauvegarde : un rassemblement neuf n'a pas d'id avant. `nil` quand
    # la clé est absente : seule une soumission du formulaire des pôles a le
    # droit d'en détacher un (cf. `Gatherings::SyncTeams`).
    def after_save(submitted)
      Gatherings::SyncTeams.new(gathering: gathering).run!(submitted.permit(team_ids: [])[:team_ids])
    end
  end
end
