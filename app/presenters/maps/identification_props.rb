module Maps
  # Ce que Pl@ntNet reconnaît sur des photos (`PlantNet::Identify`) : des espèces
  # à valider ou refuser, et les photos, à joindre à la plante si on veut.
  class IdentificationProps < BaseProps
    # En dessous, Pl@ntNet n'est pas sûr de lui : la fiche le dit.
    HESITANT = 0.2

    def to_h(identification)
      proposals = identification.proposals
      {
        hesitant: proposals.any? && proposals.first.score < HESITANT,
        proposals: proposals.map { |proposal| proposal_props(proposal) },
        photos: identification.photos.map { |blob| { signed_id: blob.signed_id, name: blob.filename.to_s } }
      }
    end

    private

    def proposal_props(proposal)
      {
        name: proposal.name,
        latin_name: proposal.latin_name,
        family: proposal.family,
        detail: [proposal.family, (proposal.common_names - [proposal.name]).first(2).join(", ")].compact_blank.join(" · "),
        species_id: proposal.species&.id,
        known: proposal.known?,
        percent: proposal.percent
      }
    end
  end
end
