# La Situation financière (Michael, 2026-11-12) est lue par les Sourciers, la
# Comptabilité ouverte aux seuls Administratifs. Un lien de la Situation vers un
# écran de compta n'est donc un lien que pour qui peut l'ouvrir ; pour les
# autres, le même texte, sans porte qui mène à « Tu n'as pas accès ».
module SituationHelper
  # Le lien « Voir » d'un signal : la Situation s'ouvre à tous ses lecteurs,
  # le reste (trésorerie comprise) seulement à qui lit la Comptabilité.
  def situation_signal_path(signal)
    path = signal.path
    return nil if path.blank?
    return path if section_readable?(:accounting)

    path.start_with?("/finance/situation") ? path : nil
  end
end
