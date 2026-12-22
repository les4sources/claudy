module Mcp
  # Le protocole MCP réduit à ce dont Claudy a besoin : la poignée de main
  # (`initialize`), `ping`, et des outils (`tools/list`, `tools/call`). Pas de
  # ressources ni de prompts — tout passe par des outils métier, jamais par du
  # code arbitraire.
  class Server
    PROTOCOL_VERSIONS = %w[2025-11-25 2025-06-18 2025-03-26 2024-11-05].freeze

    TOOLS = [
      Tools::ChercherComptes,
      Tools::DiagnosticCompte,
      Tools::LignesCompte,
      Tools::PosteParMois,
      Tools::VirementsRecus,
      Tools::HistoriqueLigne,
      Tools::SupprimerLignes,
      Tools::ContrePasserLignes,
      Tools::PasserEcriture,
      Tools::AbandonnerDette,
      Tools::EncoderReglement,
      Tools::Sejours::ChercherSejours,
      Tools::Sejours::FicheSejour,
      Tools::Sejours::Disponibilites,
      Tools::Sejours::DevisSejour,
      Tools::Sejours::ChercherClients,
      Tools::Sejours::FicheClient,
      Tools::Sejours::CreerSejour,
      Tools::Sejours::ModifierSejour,
      Tools::Sejours::ChangerStatutSejour,
      Tools::Sejours::PreconfirmerSejour,
      Tools::Sejours::RefuserSejour,
      Tools::Sejours::RenvoyerConfirmation,
      Tools::Sejours::TraiterDemandeModification,
      Tools::Sejours::NoterSejour,
      Tools::Sejours::ServicesAnnexesSejour,
      Tools::Sejours::EnregistrerPaiementSejour,
      Tools::Sejours::ModifierPaiementSejour,
      Tools::Sejours::BonsCadeaux,
      Tools::Sejours::UtiliserBonCadeau,
      Tools::Sejours::SupprimerSejour,
      Tools::Sejours::ModifierClient,
      Tools::Activites::ChercherActivites,
      Tools::Activites::FicheActivite,
      Tools::Activites::ReservationsActivites,
      Tools::Activites::AjouterActiviteSejour,
      Tools::Activites::ModifierReservationActivite,
      Tools::Activites::AnnulerReservationActivite,
      Tools::Activites::RetablirReservationActivite,
      Tools::Activites::ValiderReservationActivite,
      Tools::Activites::RefuserReservationActivite,
      Tools::Activites::DeclarerTenue,
      Tools::Activites::CreerCreneau,
      Tools::Activites::SupprimerCreneau,
      Tools::Activites::EnregistrerActivite,
      Tools::Activites::PublierActivite,
      Tools::Cuisine::PrestationsCuisine,
      Tools::Cuisine::FichePrestation,
      Tools::Cuisine::BilanCuisine,
      Tools::Cuisine::ReglagesCuisine,
      Tools::Cuisine::CommanderPrestations,
      Tools::Cuisine::ModifierPrestation,
      Tools::Cuisine::ChangerStatutPrestation,
      Tools::Cuisine::RepondrePrestation,
      Tools::Cuisine::ConfierPrestation,
      Tools::Cuisine::RattacherPrestation,
      Tools::Cuisine::EnregistrerProduitCuisine,
      Tools::Cuisine::ModifierReglagesCuisine,
      Tools::Collectif::Rassemblements,
      Tools::Collectif::FicheRassemblement,
      Tools::Collectif::RegistreDecisions,
      Tools::Collectif::CycleCollectif,
      Tools::Collectif::ActionsMembre,
      Tools::Collectif::RolesDuJour,
      Tools::Collectif::EnregistrerRassemblement,
      Tools::Collectif::PointOdj,
      Tools::Collectif::ActionRassemblement,
      Tools::Collectif::EnregistrerDecision,
      Tools::Collectif::Commenter,
      Tools::Collectif::EnregistrerActionCycle,
      Tools::Collectif::GesteActionCycle,
      Tools::Collectif::ObjectifCycle,
      Tools::Collectif::CloturerCycle,
      Tools::Collectif::AttribuerRole,
      Tools::Finances::Tresorerie,
      Tools::Finances::LignesTresorerie,
      Tools::Finances::FicheLigneTresorerie,
      Tools::Finances::ReferentielComptable,
      Tools::Finances::FacturesAchat,
      Tools::Finances::NotesDeFrais,
      Tools::Finances::APayer,
      Tools::Finances::FeuilleDeCaisse,
      Tools::Finances::Decomptes,
      Tools::Finances::BatchCooking,
      Tools::Finances::ArreteDuMois,
      Tools::Finances::AffecterLigne,
      Tools::Finances::RapprocherLigne,
      Tools::Finances::GesteLigneTresorerie,
      Tools::Finances::EnregistrerFactureAchat,
      Tools::Finances::GesteFactureAchat,
      Tools::Finances::EnregistrerNoteDeFrais,
      Tools::Finances::EnregistrerDetteLitige,
      Tools::Finances::ReglesAffectation,
      Tools::Finances::EnregistrerRegleAffectation,
      Tools::Finances::AccepterSuggestions,
      Tools::Finances::GesteNoteDeFrais,
      Tools::Finances::LigneCaisse,
      Tools::Finances::GenererChargesRecurrentes,
      Tools::Finances::Decompte,
      Tools::Finances::EnregistrerBatchCooking,
      Tools::Finances::ArreterMois,
      Tools::Finances::ImportsCoda,
      Tools::Finances::ImporterCoda,
      Tools::Finances::ReprendrePieces,
      Tools::Finances::ImporterFacturesVente,
      Tools::Finances::ComptagesCaisse,
      Tools::Finances::CompterCaisse,
      Tools::Finances::MotifCaisse,
      Tools::Finances::ComptesStripe,
      Tools::Finances::ModeStripe,
      Tools::Finances::CorrespondanceStripe,
      Tools::Finances::CoutEncaissement,
      Tools::Finances::JustificatifStripe,
      Tools::Finances::BoiteCompta,
      Tools::Finances::GesteMailCompta,
      Tools::Finances::Tiers,
      Tools::Finances::EnregistrerTiers,
      Tools::Finances::ChargesFixes,
      Tools::Finances::ChargeFixe,
      Tools::Finances::Budget,
      Tools::Finances::ModifierBudget,
      Tools::Finances::FacturesVente,
      Tools::Finances::FactureVente,
      Tools::Finances::RelevesPorteurs,
      Tools::Finances::RelevePorteur,
      Tools::Finances::DepotVente,
      Tools::Finances::ReleveDepotVente,
      Tools::Finances::PartagesRevenus,
      Tools::Finances::AccordPartage,
      Tools::Finances::RelevePartage,
      Tools::Finances::VueComptabilite,
      Tools::Finances::GrandLivre,
      Tools::Finances::BalanceComptable,
      Tools::Finances::ControleCroise,
      Tools::Finances::OperationsDiverses,
      Tools::Finances::OperationDiverse,
      Tools::Finances::Tva,
      Tools::Finances::Echeancier,
      Tools::Finances::Echeance,
      Tools::Finances::Obligation,
      Tools::Finances::ParametrageCompta,
      Tools::Finances::CompteGeneral,
      Tools::Finances::EntiteJuridique,
      Tools::Finances::CompteTresorerie,
      Tools::Finances::Exercice,
      Tools::Finances::ComptesAnnuels,
      Tools::Finances::Immobilisations,
      Tools::Finances::Immobilisation,
      Tools::Finances::Amortissements,
      Tools::Carte::Plantes,
      Tools::Carte::FichePlante,
      Tools::Carte::Especes,
      Tools::Carte::CalendrierRecoltes,
      Tools::Carte::CarnetTaches,
      Tools::Carte::ElementsCarte,
      Tools::Carte::FilsCarte,
      Tools::Carte::Biodiversite,
      Tools::Carte::EnregistrerPlante,
      Tools::Carte::EnregistrerEspece,
      Tools::Carte::CalendrierRecolte,
      Tools::Carte::TacheCarte,
      Tools::Carte::NoteCarte,
      Tools::Carte::FilCarte,
      Tools::Carte::ReleveBiodiversite,
      Tools::Carte::ElementCarte,
      Tools::Guide::Sommaire,
      Tools::Guide::PageGuide,
      Tools::Guide::EnregistrerPageGuide,
      Tools::Guide::RemplacerTexteGuide,
      Tools::Guide::AjouterImageGuide,
      Tools::Guide::GestePageGuide,
      Tools::Guide::EnregistrerChapitreGuide
    ].freeze

    INSTRUCTIONS = <<~TEXT.freeze
      Claudy est l'app de gestion des 4 Sources (tiers-lieu à Yvoir, Domaine
      d'Ahinvaux). Ces outils font ce que fait l'interface, domaine par domaine.

      SÉJOURS. Un séjour (#1234) rattache un client à une composition : gîte ou
      chambres, espaces, camping, repas, activités, draps. Statuts : en attente
      (pending), pré-confirmé (acompte demandé, bloque le calendrier), confirmé,
      annulé. Pour trouver un séjour : chercher_sejours, puis fiche_sejour. Avant
      d'en créer un : chercher_clients (pas de doublon de client), disponibilites
      et devis_sejour. Plusieurs outils ÉCRIVENT AU CLIENT (confirmation,
      pré-confirmation, refus, demande de modification) : leur aperçu le dit,
      dis-le aussi à l'utilisateur avant qu'il accepte.

      ACTIVITÉS. Une activité (#12, balade avec les ânes…) a un porteur et des
      créneaux (#345) ; un séjour s'y inscrit par une réservation (#678), « à
      valider » par le porteur puis confirmée. Après le créneau, on déclare sa
      tenue (a eu lieu / n'a pas eu lieu), ce qui ouvre la rémunération du
      porteur. File de travail : reservations_activites.

      CUISINE. Une prestation (#123) est UN service : un repas (midi ou soir,
      cuisiné par Stéphanie), un goûter, un buffet ou un apéro, pour un séjour
      ou pour quelqu'un sans séjour. Deux états : le statut côté client (demande
      d'info, demande ferme, confirmé, annulé) et la réponse de la cuisine (en
      attente, acceptée, refusée). Pour un buffet ou un apéro, se charger vaut
      acceptation. Files de travail : prestations_cuisine vue « cuisine » (la
      cuisine doit répondre) et vue « accueil » (client à relancer, refus à
      couvrir). Les emails de la cuisine vont à l'équipe, jamais au client.

      VIE DU COLLECTIF. Les rassemblements (#45, réunions) ont un ordre du jour
      en quatre listes (informations, triage, décisions, atelier), des notes
      prises par point, des actions et un compte rendu ; les décisions vont au
      registre (decisions). Le travail de chacun se planifie par CYCLE : des
      actions (#321) par membre, rituelles, ponctuelles, reportées, déléguées,
      demandées ou invitées, avec heures et nombre de fois, et des objectifs.
      Vue d'ensemble : cycle_collectif ; détail : actions_membre. Les rôles du
      jour (veille et ligne de garde) : roles_du_jour.

      FINANCES. Chaque mouvement réel (banque, caisse, Stripe) est une ligne de
      trésorerie (#5012) : elle entre « à affecter », puis on l'affecte à des
      comptes du plan (affecter_ligne) ou on la rapproche de ce qu'elle paie
      (rapprocher_ligne : facture d'achat, note de frais, compte d'un habitant,
      séjour, facture de vente, versement Stripe) ; entièrement affectée, elle
      se comptabilise. Commence par tresorerie, puis lignes_tresorerie et
      fiche_ligne_tresorerie (suggestion et pistes). Les dettes : a_payer,
      factures_achat, notes_de_frais. Le mois : charges récurrentes, décomptes,
      arrete_du_mois. Une écriture passée ne se réécrit pas : on annule la
      passation (contre-passation) ou on contre-passe. Envoyer un décompte ou
      une relance ÉCRIT AUX FAMILLES : dis-le avant qu'il accepte. Les lignes
      bancaires entrent par un fichier CODA : si l'utilisateur t'en confie un,
      passe son texte intégral à importer_coda ; l'export Excel de Beobank
      (.xlsx) passe en base64 (contenu_base64). Les factures d'un ancien
      logiciel (Winbooks) se reprennent par lots : reprendre_pieces. La
      caisse se compte billet par billet (compter_caisse) ; Stripe :
      comptes_stripe, cout_encaissement.
      Les factures fournisseurs arrivent par mail (boite_compta) : on encode
      une pièce avec enregistrer_facture_achat `piece_mail`. Les ventes
      (factures émises dans OkiOki) : factures_vente, facture_vente ; un lot
      d'OkiOki (JSON /api/me/invoices) : importer_factures_vente. Les
      reversements : relevés des porteurs d'activité (releves_porteurs,
      releve_porteur), dépôt-vente des artisans (depot_vente,
      releve_depot_vente), partages de revenus d'un hébergement
      (partages_revenus, accord_partage, releve_partage). Émettre un relevé ou
      renvoyer une demande ÉCRIT au porteur, à l'artisan ou au bénéficiaire.
      Vue d'ensemble : vue_comptabilite. États : grand_livre,
      balance_comptable (générale ou analytique), controle_croise, tva
      (grilles et listing clients). Une régularisation, une provision, un
      reclassement sans document : operations_diverses, puis operation_diverse
      (elle s'extourne ou se contre-passe, elle ne se corrige pas). Échéancier
      légal : echeancier, echeance, obligation. Paramétrage : parametrage_compta,
      compte_general, entite_juridique, exercice (clôturer un exercice le fige).

      CARTE DU DOMAINE ET PLANTES. Les plantes nourricières (#id, n° de
      terrain) ont une espèce et une variété du catalogue local (especes) ;
      placées, elles ont un point GPS sur la carte, sinon elles sont « à
      placer ». Une plante sans calendrier de récolte propre suit celui de son
      espèce. Lire : plantes, fiche_plante, especes, calendrier_recoltes,
      carnet_taches, elements_carte (couches, objets, fiche d'un objet),
      fils_carte, biodiversite. Les coordonnées sont en WGS84 (latitude,
      longitude). Répondre dans un fil de la carte NOTIFIE ses participants.
      Ce qui se dessine (zones, tracés, aménagements, croquis) et ce qui
      demande une photo (identification Pl@ntNet, bio-indicatrices) se fait
      dans Claudy.

      LE GUIDE DES 4 SOURCES. Le manuel interne du collectif : procédures (ex.
      « Soumettre une note de frais »), arrivée et départ des membres,
      coordonnées administratives… En chapitres et pages Markdown. Quand on te
      demande comment faire quelque chose aux 4 Sources, cherche d'abord dans
      le Guide (guide avec recherche, puis page_guide). Pour écrire : lis la
      page, puis enregistrer_page_guide (texte complet) ou remplacer_texte_guide
      (un passage) ; chaque modification devient une version signée de ton
      compte, qu'on peut restaurer (geste_page_guide). Une page en cite une
      autre par « [[Titre]] » (renommer une page met ces liens à jour). Les
      écrans de Claudy renvoient à leur procédure (« Voir la procédure ») : ce
      lien se pose depuis l'écran, pas depuis ici.

      COMPTES COURANTS des familles et des personnes (SRC-0001…). Le grand
      livre : chaque ligne a un montant SIGNÉ (positif = dû par le compte,
      négatif = règlement ou avoir) et un POSTE (bar, épicerie, repas, cagnotte,
      dôme, animaux, charges, divers). Le solde n'est jamais stocké. Ce qui
      reste dû se lit poste par poste : un règlement n'éteint que les dettes de
      son poste, les plus anciennes d'abord, sauf s'il nomme son mois (référence
      « reprise-bar:2026-05 »). Pour diagnostiquer : diagnostic_compte, puis
      lignes_compte ou poste_par_mois. Une ligne rattachée à un décompte émis
      est verrouillée : on la contre-passe, on ne la supprime pas.

      ÉCRITURES. Les outils qui écrivent rendent d'abord un APERÇU et un code de
      confirmation, sans rien écrire. Montre l'aperçu à l'utilisateur et ne
      rappelle l'outil avec `confirmation` qu'après son accord explicite. Tout
      est tracé dans l'historique (PaperTrail), au nom de l'utilisateur.
    TEXT

    def self.error_response(id, code, message)
      { jsonrpc: "2.0", id: id, error: { code: code, message: message } }
    end

    def initialize(user:)
      @user = user
    end

    # Un message ou un lot de messages. Rend nil quand il n'y a rien à
    # répondre (notifications seules).
    def handle(payload)
      if payload.is_a?(Array)
        replies = payload.filter_map { |message| handle_one(message) }
        replies.presence
      else
        handle_one(payload)
      end
    end

    private

    def handle_one(message)
      return self.class.error_response(nil, -32_600, "Requête invalide") unless message.is_a?(Hash)
      # Notification, ou réponse du client à une requête : rien à rendre.
      return nil unless message.key?("id") && message["method"].present?

      id = message["id"]
      params = message["params"].is_a?(Hash) ? message["params"] : {}

      case message["method"]
      when "initialize" then result(id, initialize_result(params))
      when "ping" then result(id, {})
      when "tools/list" then result(id, { tools: TOOLS.map(&:definition) })
      when "tools/call" then call_tool(id, params)
      else self.class.error_response(id, -32_601, "Méthode inconnue : #{message['method']}")
      end
    end

    def initialize_result(params)
      asked = params["protocolVersion"].to_s
      {
        protocolVersion: PROTOCOL_VERSIONS.include?(asked) ? asked : PROTOCOL_VERSIONS.first,
        capabilities: { tools: { listChanged: false } },
        serverInfo: { name: "claudy", title: "Claudy", version: "1.0.0" },
        instructions: INSTRUCTIONS
      }
    end

    def call_tool(id, params)
      tool = TOOLS.find { |candidate| candidate.tool_name == params["name"] }
      return self.class.error_response(id, -32_602, "Outil inconnu : #{params['name']}") if tool.nil?

      arguments = params["arguments"].is_a?(Hash) ? params["arguments"] : {}
      text = tool.new(user: @user).call(arguments)
      result(id, { content: [{ type: "text", text: text }], isError: false })
    rescue Tools::Base::Error, ActiveRecord::RecordInvalid, AccountEntry::Locked,
           Finance::RecordSettlement::VentilationMismatch, ExperienceBooking::OutcomeNotRecordable => e
      result(id, { content: [{ type: "text", text: e.message }], isError: true })
    rescue StandardError => e
      Sentry.capture_exception(e)
      Rails.logger.error("[MCP] #{params['name']} : #{e.class} #{e.message}")
      result(id, { content: [{ type: "text", text: "Erreur interne de Claudy (#{e.class}) : #{e.message}" }], isError: true })
    end

    def result(id, value)
      { jsonrpc: "2.0", id: id, result: value }
    end
  end
end
