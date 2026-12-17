# Une ligne d'un tableau du Guide : ses valeurs, rangées par identifiant de
# colonne (`{ "k3x9" => "Poules", "p2m1" => [12, "Seb"] }`). Une personne est
# l'id d'un `Human`, ou son nom quand elle n'est pas dans Claudy ; un lien est
# `guide:<id de page>` ou une adresse web. Tout le reste est du texte.
class GuideTableRow < ApplicationRecord
  MAX_TEXT = 10_000

  has_paper_trail

  belongs_to :table, class_name: "GuideTable", foreign_key: :guide_table_id, inverse_of: :rows
  has_many :comments, -> { order(:created_at, :id) }, class_name: "GuideTableComment", inverse_of: :row,
                                                       dependent: :destroy

  # Reconnaît les personnes écrites en toutes lettres (`Guide::Tables::People`) ;
  # un import en pose un seul pour toutes ses lignes.
  attr_writer :people

  before_validation :clean_values
  before_create { self.position = (GuideTableRow.where(guide_table_id: guide_table_id).maximum(:position) || 0) + 1 if position.to_i.zero? }

  # Les valeurs reçues d'un écran ou d'un import, ramenées aux colonnes du
  # tableau : une colonne inconnue est ignorée, une valeur vide retirée.
  def self.clean(table, values, people: nil)
    known = table.columns.to_h { |column| [column["id"], column["type"]] }
    values.to_h.each_with_object({}) do |(id, value), clean|
      type = known[id.to_s] or next
      value = type == "person" ? clean_people(value, people) : value.to_s.strip.first(MAX_TEXT)
      clean[id.to_s] = value if value.present?
    end
  end

  # Des ids de `Human` et des noms libres ; un nom écrit en toutes lettres est
  # rapproché d'une personne de Claudy quand on la reconnaît.
  def self.clean_people(value, people = nil)
    items = Array(value).filter_map do |person|
      case person
      when Integer then person
      when /\A\d+\z/ then person.to_i
      else person.to_s.strip.first(80).presence
      end
    end
    items = (people || Guide::Tables::People.new).resolve(items) if items.any?(String)
    items.uniq
  end

  private

  def clean_values
    self.values = self.class.clean(table, values, people: @people) if table
  end
end
