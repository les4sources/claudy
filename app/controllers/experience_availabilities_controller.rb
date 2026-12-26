class ExperienceAvailabilitiesController < ApplicationController
  before_action :authenticate_user!
  include AccessControl
  access_section :events
  before_action :set_experience

  # Poser un bloc depuis la grille mensuelle : un clic sur une case suffit. La
  # durée vient de l'activité ; le non-chevauchement et les bornes 8h-22h sont
  # validés par le modèle. On revient au mois affiché, où la case a changé :
  # seul un refus se dit en toutes lettres.
  def create
    availability = @experience.experience_availabilities.build(availability_params)
    # Poser un créneau dans le passé est un rattrapage d'équipe ; un porteur
    # restreint ne gère que ce qui vient (sa grille ne lui propose pas ces cases).
    if current_user&.restricted_to_experiences? && availability.available_on&.past?
      redirect_to experience_month_path, alert: "Impossible de poser un créneau à une date passée."
    elsif availability.save
      redirect_to experience_month_path
    else
      redirect_to experience_month_path, alert: availability.errors.full_messages.to_sentence
    end
  end

  def destroy
    @experience.experience_availabilities.find(params[:id]).destroy
    redirect_to experience_month_path
  end

  private

  def set_experience
    @experience = Experience.find(params[:experience_id])
    # Ce contrôleur n'hérite pas de BaseController : on applique ici le même
    # cloisonnement qu'ailleurs pour un porteur restreint (il ne pose/retire de
    # créneaux que sur SES propres activités).
    if current_user&.restricted_to_experiences? &&
       !@experience.carried_by?(current_user.human_id)
      redirect_to experiences_path and return
    end
  end

  # Le mois que le porteur regardait, pas le mois courant.
  def experience_month_path
    month = params[:month].presence
    month ? experience_path(@experience, month: month) : experience_path(@experience)
  end

  def availability_params
    params.require(:experience_availability).permit(:available_on, :starts_at, :duration_minutes, :max_participants, :notes)
  end
end
