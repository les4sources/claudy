module Finance
  # Le guide de la comptabilité (Michael, 2026-10-17) : le circuit de l'argent,
  # la routine et le lexique, pour la personne qui démarre. Le texte vit dans
  # `Finance::Guide`, que l'aide de chaque écran lit aussi. Écran React.
  class GuideController < ::InertiaController
    include AccountingReactScreen

    def show
      render inertia: {
        circuit: Finance::Guide::CIRCUIT.map { |title, text| { title: title, text: text } },
        routine: Finance::Guide::ROUTINE.map do |rhythm, tasks|
          { rhythm: rhythm, tasks: tasks.map { |task| { label: task.label, url: public_send(task.route) } } }
        end,
        terms: Finance::Guide.terms.map(&:to_h)
      }
    end
  end
end
