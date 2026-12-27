# La palette ⌘K (redesign, Michael 2026-10-29) : un seul champ pour tout
# retrouver et agir. Répond en JSON à chaque frappe (`components/shell/Palette`).
# Ouverte à tout compte : chaque groupe de résultats ne montre que ce que la
# personne peut lire.
class SearchesController < BaseController
  access_section :everyone

  def show
    search = CommandPalette::Search.new(user: current_user, query: params[:q])
    props = Shell::SearchProps.new(search: search, view: helpers).to_h
    render json: props.deep_transform_keys { |key| key.to_s.camelize(:lower) }
  end
end
