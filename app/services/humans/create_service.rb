module Humans
  class CreateService < ServiceBase
    attr_reader :human

    def initialize
      @human = Human.new
      @report_errors = true
    end

    def run(params = {})
      context = {
        params: params,
      }

      catch_error(context: context) do
        run!(params)
      end
    end

    def run!(params = {})
      human.attributes = human_params(params)
      human.save!
      true
    end

    private

    def human_params(params)
      params
        .require(:human)
        .permit(
          :name,
          :email,
          :phone,
          :iban,
          :summary,
          :description,
          :photo,
          :photo_cache,
          :roles_enabled,
          :actions_enabled,
          :status,
          :iban,
          :iban_holder_name,
          :carrier_payee_id
        )
    end
  end
end
