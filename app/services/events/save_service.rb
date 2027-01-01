module Events
  class SaveService < SaveRecordService
    saves :event, :attendees, :ends_at_date, :ends_at_time, :event_category_id, :location, :name, :notes,
      :sales_amount, :starts_at_date, :starts_at_time, :status, :url, :web_page_url, :team_id,
      :organizer_share_percent

    private

    # D'où vient une copie se dit à sa création, jamais ensuite.
    def permitted = event.new_record? ? [:duplicate_of_id, *super] : super

    def before_save(_submitted)
      event.starts_at = Time.zone.parse("#{event.starts_at_date} #{event.starts_at_time}")
      event.ends_at = Time.zone.parse("#{event.ends_at_date} #{event.ends_at_time}")
    end

    # Les organisateurs vivent dans leur propre table : le formulaire les
    # envoie à part, hors des attributs de l'événement.
    def after_save(submitted) = Events::SyncOrganizers.new(event: event).run(submitted[:organizers])
  end
end
