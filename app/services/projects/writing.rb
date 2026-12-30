module Projects
  # Ce que créer et modifier un projet ont en commun : les champs permis et
  # l'exigence d'au moins une personne pour le porter.
  module Writing
    private

    def project_params(params)
      params.require(:project).permit(:name, :due_date, :team_id, :status, carrier_ids: [])
    end

    # Avant d'écrire : `carrier_ids=` enregistre aussitôt sur un projet existant.
    def assign(attributes)
      if attributes.key?(:carrier_ids) && attributes[:carrier_ids].compact_blank.empty?
        project.errors.add(:carriers, "Choisis au moins une personne qui le porte.")
        raise ServiceError, "Choisis au moins une personne qui le porte."
      end
      project.attributes = attributes
    end
  end
end
