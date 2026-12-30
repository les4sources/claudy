module Projects
  # « Le porter aussi » : qui regarde rejoint ou quitte les porteurs.
  class CarriersController < BaseController
    def create
      human = current_user.linked_human
      return redirect_to(back, alert: "Ton compte n’est relié à aucun membre : choisis qui porte le projet dans « Modifier ».") if human.nil?

      @project.project_carriers.find_or_create_by!(human: human)
      redirect_to back, notice: "Tu portes aussi ce projet."
    end

    def destroy
      return redirect_to(back, alert: "Tu es la seule personne à porter ce projet : trouve d’abord quelqu’un.") if @project.project_carriers.one?

      @project.project_carriers.where(human_id: current_user.human_id).destroy_all
      redirect_to back, notice: "Tu ne portes plus ce projet."
    end
  end
end
