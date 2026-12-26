# Ligne de garde (Twilio) : qui décroche maintenant, qui tient le téléphone les
# prochains jours, l'heure de bascule et le journal des derniers appels. Le
# planning lui-même se modifie toujours depuis le calendrier. Écran React ;
# données : `OnCall::PageProps`.
class OnCallController < InertiaController
  before_action { @organisation_view = true }

  def show
    render inertia: OnCall::PageProps.new(view: helpers).to_h
  end

  def update
    hour = Integer(params[:handover_hour].to_s, exception: false)
    if hour && (0..23).cover?(hour)
      Setting.set(OnCall::Config::HANDOVER_HOUR_KEY, hour)
      redirect_to on_call_path, notice: "La garde bascule désormais à #{hour}h."
    else
      redirect_to on_call_path, alert: "Heure de bascule invalide (0 à 23)."
    end
  end

  def phone_holder
    human_role = HumanRole.where(role_id: OnCall::Resolver::WATCHMAN_ROLE_ID).selected.find(params[:human_role_id])
    human_role.make_phone_holder!
    redirect_to on_call_path, notice: "#{human_role.human&.name} tient le téléphone le #{I18n.l(human_role.date, format: '%A %-d %B')}."
  end
end
