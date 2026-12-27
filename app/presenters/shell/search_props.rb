module Shell
  # Les résultats de la palette ⌘K, rangés par groupe : séjours, personnes,
  # écrans, Guide, documents, actions. Un groupe vide ne part pas. Un libellé
  # arrive en morceaux ([texte, trouvé ?]) pour surligner ce qui a été cherché.
  class SearchProps
    def initialize(search:, view:)
      @search = search
      @view = view
    end

    def to_h
      groups = [
        group("Séjours", search.stays.map { |stay| stay_item(stay) }),
        group("Personnes", search.customers.map { |customer| customer_item(customer) } + search.humans.map { |human| human_item(human) }),
        group(query.present? ? "Écrans" : "Aller à", view.command_screens(query).map { |screen| link_item(screen) }),
        group("Guide des 4 Sources", search.guide_pages.map { |page| guide_item(page) }),
        group("Documents", search.documents.map { |document| document_item(document) }),
        group("Actions", view.command_actions(query, customer: search.customers.first).map { |action| link_item(action) })
      ].compact
      { groups: groups, empty: (empty if groups.empty?) }
    end

    private

    attr_reader :search, :view

    def query = search.query

    def group(label, items) = ({ label: label, items: items } if items.any?)

    def item(label, path, hint: nil, **rest)
      { label: view.command_highlight(label, query), hint: hint.presence, url: path, **rest }
    end

    def link_item(entry) = item(entry[:label], entry[:path], hint: entry[:hint], icon: entry[:icon])

    def stay_item(stay)
      kind, label = view.command_stay_status(stay)
      item(stay.decorate.display_name || "Séjour", view.stay_path(stay),
           hint: view.command_stay_line(stay), icon: :bed, number: "##{stay.id}", status: { kind: kind, label: label })
    end

    def customer_item(customer)
      count = customer.stays_count.to_i
      stays = count.positive? ? "#{count} séjour#{'s' if count > 1}" : "aucun séjour"
      item(customer.name, view.customer_path(customer),
           hint: ["client·e", stays, customer.email.presence].compact.join(" · "), person: AvatarProps.for(nil, name: customer.name))
    end

    def human_item(human)
      item(human.name, view.human_path(human),
           hint: ["membre des 4 Sources", human.summary.presence].compact.join(" · "), person: AvatarProps.for(human))
    end

    def guide_item(page) = item(page.title, view.guide_page_path(page), hint: page.chapter&.title, icon: :guide)

    def document_item(document)
      if document.is_a?(DocumentFolder)
        item(document.name, view.documents_folder_path(document),
             hint: ["dossier", document.parent&.name].compact.join(" · dans "), icon: :folder)
      else
        place = document.folder ? "dans #{document.folder.name}" : "Documents"
        item(document.name, view.documents_file_path(document), hint: [document.kind_label, place].join(" · "), icon: :files)
      end
    end

    def empty
      return "Tape au moins deux lettres." unless search.searching?

      "Rien trouvé pour « #{query} ». Essaie un nom de client, un numéro de séjour (#718) ou un écran."
    end
  end
end
