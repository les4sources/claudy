# Paramètres › Équipe : les membres du collectif, leur fiche et leur accès.
class HumansController < InertiaController
  include SettingsReactScreen

  before_action :set_human, except: %i[index new create]

  def index
    render inertia: page_props.index
  end

  def show
    render inertia: page_props.show(@human)
  end

  # `name` pré-rempli : l'écran Batch cooking (epic #246) envoie ici quand un
  # membre de ménage — souvent un enfant qui a cuisiné — n'existe pas encore
  # comme personne. Retaper un nom qu'on vient de lire à l'écran est exactement
  # le genre de friction qui fait rouvrir un tableur.
  def new
    render inertia: page_props.form(Human.new(name: params[:name]))
  end

  def create
    service = Humans::CreateService.new
    if service.run(params)
      redirect_to human_path(service.human), notice: "#{service.human.name} fait partie de l'équipe."
    else
      refuse(service.human, new_human_path, service.error_message)
    end
  end

  def edit
    render inertia: page_props.form(@human)
  end

  def update
    service = Humans::UpdateService.new(human: @human)
    if service.run(params)
      redirect_to human_path(@human), notice: "La fiche de #{@human.name} a été mise à jour."
    else
      refuse(@human, edit_human_path(@human), service.error_message)
    end
  end

  def toggle_cycle_active
    @human.update_column(:cycle_active, !@human.cycle_active)
    redirect_to humans_path
  end

  def create_account
    service = Humans::CreateAccountService.new(human: @human)
    if service.run
      redirect_to human_path(@human),
                  notice: "Un compte d'accès a été créé pour #{@human.name}. Un email d'invitation à définir le mot de passe a été envoyé à #{@human.email}. Donne-lui ses rôles dans Paramètres › Accès."
    else
      redirect_to human_path(@human), alert: service.error_message
    end
  end

  # Renvoie l'email de définition / réinitialisation du mot de passe à un porteur
  # qui a déjà un compte (utile si l'invitation initiale a échoué, ex. Postmark).
  def resend_invitation
    if @human.user
      @human.user.send_reset_password_instructions
      redirect_to human_path(@human),
                  notice: "Invitation renvoyée à #{@human.email} : le lien pour définir le mot de passe est parti."
    else
      redirect_to human_path(@human),
                  alert: "#{@human.name} n'a pas encore de compte d'accès : crées-en un d'abord."
    end
  end

  def destroy
    @human.soft_delete!(validate: false)
    redirect_to humans_path, status: :see_other, notice: "#{@human.name} ne fait plus partie de l'équipe."
  end

  private

  # Les membres inactifs gardent leur fiche : sans `unscoped`, le scope par
  # défaut de `Human` les cacherait.
  def set_human
    @human = Human.unscoped.find(params[:id])
  end

  def page_props = Settings::HumanProps.new(view: helpers)
end
