module Settings
  class SpaceProps < BaseProps
    def index
      {
        spaces: Space.order(:position).map do |space|
          { id: space.id, name: space.name, url: view.edit_space_path(space), position: space.position,
            description: space.description.presence, capacity: space.capacity, shared: space.shared? }
        end,
        new_url: view.new_space_path
      }
    end

    def form(space)
      {
        space: { name: field(space.name), code: field(space.code), description: field(space.description),
                 capacity: field(space.capacity), position: field(space.position) },
        **form_shell(space, index: view.spaces_path)
      }
    end
  end
end
