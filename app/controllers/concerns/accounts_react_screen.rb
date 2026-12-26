# Ce que partagent les écrans React de la section « Comptes » (les comptes des
# habitants) : leur section d'accès et leur entrée dans la barre latérale. À
# inclure dans un contrôleur qui hérite d'`InertiaController`.
module AccountsReactScreen
  extend ActiveSupport::Concern

  included do
    access_section :accounts
    before_action :set_accounts_shell
  end

  private

  def set_accounts_shell
    @finance_view = true
  end

  # Les erreurs d'un modèle, un message par champ.
  def form_errors(record) = record.errors.to_hash.transform_values(&:first)
end
