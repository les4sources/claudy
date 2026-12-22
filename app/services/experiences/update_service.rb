module Experiences
  class UpdateService < ServiceBase
    PreconditionFailedError = Class.new(StandardError)

    attr_reader :experience

    def initialize(experience:)
      @experience = experience
      @report_errors = true
    end

    def run(params = {})
      context = {
        params: params
      }

      catch_error(context: context) do
        run!(params)
      end
    end

    def run!(params = {})
      experience.attributes = experience_params(params)
      experience.save!
      true
    end

    private

    def experience_params(params)
      params
        .require(:experience)
        .permit(
          :name,
          :human_id,
          :summary,
          :description,
          :price,
          :photo,
          :photo_cache,
          :fixed_price,
          :minimum_price,
          :min_participants,
          :max_participants,
          :duration,
          :duration_hours,
          :slug,
          :team_id,
          :carrier_hourly_rate,
          carrier_human_ids: []
        )
    end
  end
end
