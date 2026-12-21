# Écran d'exemple React (2026-12-15) : la preuve que le branchement Inertia
# marche de bout en bout, et le modèle à recopier pour un nouvel écran.
# Page : app/frontend/pages/react_example/show.tsx. Pas de `access_section` :
# réservé aux Sourciers, comme tout écran qui n'en déclare pas.
#
# `components` / `try_form` (lot 0 de la nouvelle interface en React,
# 2026-12-21) : la vitrine du socle commun (formulaire, liste cherchable,
# fenêtres, tableau, messages), et l'aller-retour complet d'un formulaire
# (erreurs de Rails sous les champs, message flash au succès). Rien n'est
# enregistré.
class ReactExampleController < InertiaController
  DAY_CHOICES = [7, 14, 30].freeze

  def show
    days = DAY_CHOICES.include?(params[:jours].to_i) ? params[:jours].to_i : 14
    stays = Stay.includes(:customer, stay_items: :bookable)
                .where(arrival_date: Date.current..(Date.current + days))
                .where.not(status: Stay::CANCELED_STATUSES + ["refused"])
                .order(:arrival_date, :id)
                .limit(50)

    render inertia: {
      days: days,
      day_choices: DAY_CHOICES,
      arrivals: stays.map { |stay| arrival_props(stay) }
    }
  end

  def components
    render inertia: {
      accounts: select_options(GeneralAccount.actives.in_class(6).ordered),
      submit_url: react_example_components_path,
      rows: Stay.includes(:customer).where(arrival_date: Date.current..).order(:arrival_date).limit(5).map do |stay|
        { id: stay.id, name: stay.customer&.display_name.presence || "Séjour ##{stay.id}",
          dates: helpers.command_stay_line(stay), paid: helpers.number_to_currency(stay.amount_paid_cents / 100.0) }
      end
    }
  end

  def try_form
    attrs = params.fetch(:essai, {}).permit(:label, :amount_cents, :account_id, :date, :note, :paid)
    errors = {}
    errors["essai.label"] = "Donne un libellé." if attrs[:label].blank?
    errors["essai.amount_cents"] = "Le montant doit être plus grand que zéro." unless attrs[:amount_cents].to_i.positive?
    errors["essai.account_id"] = "Choisis un compte." unless GeneralAccount.exists?(attrs[:account_id].presence)

    if errors.any?
      redirect_to react_example_components_path, inertia: { errors: errors }
    else
      redirect_to react_example_components_path,
                  notice: "Essai réussi : « #{attrs[:label]} », #{helpers.number_to_currency(attrs[:amount_cents].to_i / 100.0)}. Rien n’a été enregistré."
    end
  end

  private

  def arrival_props(stay)
    kind, label = CommandPaletteHelper::STAY_STATUS_UI.fetch(stay.status.to_s, [:wait, stay.status.to_s.humanize])
    {
      id: stay.id,
      name: stay.customer&.display_name.presence || "Séjour ##{stay.id}",
      dates: helpers.command_stay_line(stay),
      status: { kind: kind.to_s, label: label },
      url: stay_path(stay)
    }
  end
end
