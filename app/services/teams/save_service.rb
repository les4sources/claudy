module Teams
  class SaveService < SaveRecordService
    saves :team, :name, :description, :kind, :parent_id, :analytic_code

    private

    def before_save(_submitted)
      team.bundles.build(name: "Actions du pôle", position: 0) if team.new_record?
    end
  end
end
