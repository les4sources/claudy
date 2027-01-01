module CycleActions
  class SaveService < SaveRecordService
    saves :cycle_action, :label, :hours, :unit_hours, :occurrences, :completed_occurrences, :category,
      :completed, :economic, :human_id, :delegate_to_human_id, :cycle_id, :team_id

    private

    def before_save(_submitted)
      return unless cycle_action.new_record?

      cycle_action.cycle ||= Cycle.reference_for
      raise ServiceError, "Aucun cycle n'est configuré : créez-en un d'abord." unless cycle_action.cycle
      raise ServiceError, "Ce cycle est clos." if cycle_action.cycle.closed?
    end
  end
end
