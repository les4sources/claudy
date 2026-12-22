module GatheringCategories
  class UpdateService < ServiceBase
    attr_reader :gathering_category

    def initialize(gathering_category:)
      @gathering_category = gathering_category
      @report_errors = true
    end

    def run(params = {})
      context = { params: params }

      catch_error(context: context) do
        run!(params)
      end
    end

    def run!(params = {})
      gathering_category.attributes = gathering_category_params(params)
      gathering_category.save!
      true
    end

    private

    def gathering_category_params(params)
      params
        .require(:gathering_category)
        .permit(
          :name, :kind,
          :color,
          :default_start_time,
          :default_duration_minutes,
          :agenda_enabled,
          :actions_enabled,
          :notes_enabled,
          :report_enabled
        )
    end
  end
end
