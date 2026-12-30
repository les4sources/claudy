# Paramètres › Événements : la liste, la fiche (informations et comptabilité),
# le formulaire. Sa page web s'écrit sur les4sources.be ; on en garde l'adresse.
class EventsController < InertiaController
  include SettingsReactScreen

  access_section :events

  before_action :set_event, except: %i[index new create]

  # `state` : `page` ou `sans-page`, selon que la page web est renseignée.
  def index
    render inertia: page_props.index(state: params[:state].presence_in(%w[page sans-page]))
  end

  def show
    render inertia: page_props.show(@event, current_user: current_user, accounts: params[:tab] == "comptabilite")
  end

  def new
    render inertia: page_props.form(Event.new)
  end

  # Formulaire de création prérempli depuis un événement existant — rien n'est
  # écrit en base tant que les nouvelles dates ne sont pas choisies et
  # enregistrées (voir `Events::DuplicateService`).
  def duplicate
    render inertia: "events/new", props: page_props.form(Events::DuplicateService.new(event: @event).call, source: @event)
  end

  def create
    service = Events::CreateService.new
    if service.run(params)
      redirect_to event_path(service.event), notice: "L'événement « #{service.event.name} » est ajouté."
    else
      source = Event.find_by(id: params.dig(:event, :duplicate_of_id))
      refuse(service.event, source ? duplicate_event_path(source) : new_event_path, service.error_message)
    end
  end

  def edit
    render inertia: page_props.form(@event)
  end

  def update
    service = Events::UpdateService.new(event: @event)
    if service.run(params)
      redirect_to event_path(@event), notice: "L'événement est à jour."
    else
      refuse(@event, edit_event_path(@event), service.error_message)
    end
  end

  def destroy
    @event.soft_delete!(validate: false)
    redirect_to events_path, status: :see_other, notice: "L'événement « #{@event.name} » est supprimé."
  end

  private

  def set_event
    @event = Event.find(params[:id])
  end

  def page_props = Settings::EventProps.new(view: helpers)
end
