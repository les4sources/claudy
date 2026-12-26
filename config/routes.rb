Rails.application.routes.draw do
  devise_for :users

  # Issue #306 — connexion par lien e-mail, en plus du mot de passe. Dans un
  # `devise_scope` pour que `after_sign_in_path_for` et `resource_name` se
  # comportent comme dans les contrôleurs Devise. Chemins en ANGLAIS : c'est de
  # l'admin, pas du public (les URL clients restent en français).
  devise_scope :user do
    get  "users/magic_link/new",    to: "users/magic_links#new",    as: :new_user_magic_link
    get  "users/magic_link/sent",   to: "users/magic_links#sent",   as: :sent_user_magic_link
    post "users/magic_link",        to: "users/magic_links#create", as: :user_magic_links
    # En DERNIER : sinon `new` et `sent` seraient avalés comme des jetons.
    get  "users/magic_link/:token", to: "users/magic_links#show",   as: :user_magic_link
  end
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Claudy installable sur le téléphone (redesign, Michael 2026-10-29) : le
  # manifeste, servi sans connexion comme le navigateur le demande. Le service
  # worker et la page hors ligne sont des fichiers de `public/`.
  get "manifest.json", to: "pwa#manifest", as: :pwa_manifest, defaults: { format: :json }

  # La palette ⌘K (redesign, Michael 2026-10-29) : les résultats d'une frappe.
  get "recherche", to: "searches#show", as: :command_search

  if Rails.env.development?
    mount Lookbook::Engine, at: "/lookbook"
  end

  resources :booking_prices, only: [:create]
  resources :bundles
  resources :event_categories
  # Événements (epic #245). Les frais fixes vivent sous l'événement : ils
  # n'existent pas sans lui, et l'onglet Comptabilité est leur seul écran.
  resources :events do
    resources :costs, only: %i[create update destroy], controller: "event_costs" do
      collection { post :from_space_booking }
    end
    # Règlement de l'événement (epic #245, phase 3) : fige le partage et passe
    # l'écriture. Pas de `destroy` — on ne dé-règle pas, on contre-passe.
    resource :settlement, only: %i[create], controller: "event_settlements"
    member do
      # Formulaire de création prérempli depuis cet événement (rien en base).
      get :duplicate
      # Publication sur le site les4sources.be.
      post :publish
      delete :publish, action: :unpublish, as: :unpublish
    end
  end
  resources :gathering_categories
  resources :gatherings do
    collection do
      post :quick_create
    end
    member do
      patch :update_report
      patch :update_notes
      get :notes
    end
    resources :agenda_items, except: [:index, :show] do
      resource :note, only: [:show, :edit, :update], controller: "agenda_item_notes"
      member do
        patch :toggle_completed
        patch :move
      end
      collection do
        patch :reorder
      end
    end
    resources :gathering_actions, only: [:create, :show, :edit, :update, :destroy] do
      member do
        patch :toggle_completed
      end
    end
  end
  # Coworking (epic #126, Phase 1) — domaine indépendant des séjours : packs de
  # journées achetés par un client, journées posées dans la limite des crédits.
  resources :coworking_packs, only: [:index, :show, :new, :create, :destroy] do
    resources :coworking_reservations, only: [:create, :destroy]
    resources :gift_voucher_redemptions, only: [:create, :destroy]
  end
  # Bons cadeaux (Michael, 2026-11-29) : la liste de l'équipe, la vente à
  # l'accueil et le virement reçu. La vente en ligne vit sous /bons-cadeaux.
  resources :gift_vouchers, only: [:index, :show, :new, :create, :destroy] do
    patch :mark_paid, on: :member
  end
  resources :decisions
  # Le Guide des 4 Sources (Michael, 2026-10-19) : le manuel interne, lu par
  # tous les rôles. Écrire (chapitres, pages, retour à une version) demande
  # `section_writable?(:guide)`, cf. `Guide::BaseController`.
  namespace :guide do
    root to: "pages#index"
    # Un chapitre = une « section » à l'écran (Michael, 2026-11-12) ; ses
    # pages sont les « chapitres ». `show` ouvre la section dans la nouvelle
    # interface.
    resources :chapters, only: %i[show new create edit update destroy] do
      collection { patch :reorder }
      member { patch :reorder_pages }
      resources :tables, only: :create
    end
    # Les tableaux d'une section (Michael 2026-12-17) : gestes en JSON de la
    # grille React, export Excel, aperçu d'un fichier à importer.
    resources :tables, only: %i[update destroy] do
      collection { post :preview }
      member do
        get :export
        post :create_page
      end
      resources :rows, only: %i[create update destroy], controller: "table_rows" do
        collection do
          post :import
          post :destroy_many
        end
        member { post :comment }
      end
    end
    resources :pages, except: :index do
      resources :revisions, only: %i[index show] do
        member { post :restore }
      end
    end
    # « Voir la procédure » : l'écran qui renvoie à une page.
    resources :screen_links, only: %i[new create destroy]
  end
  # Les Documents du collectif (Michael, 2026-11-12) : dossiers emboîtés,
  # fichiers de tout type, corbeille. Section d'accès `:documents`.
  get "documents", to: "documents/folders#index", as: :documents
  namespace :documents do
    resources :folders, path: "dossiers", only: %i[show create update]
    resources :files, path: "fichiers", only: %i[show create update] do
      member do
        get :download
        # Le nom du fichier en bout d'adresse : la visionneuse PDF du
        # navigateur le montre comme titre, et l'enregistre sous ce nom.
        get "voir(/:filename)", action: :raw, as: :raw, format: false, constraints: { filename: %r{[^/]+} }
        get :thumb
      end
    end
    # Les gestes sur une sélection (un élément ou plusieurs, glissés ou cochés).
    patch "deplacer", to: "items#move", as: :move
    post "jeter", to: "items#trash", as: :throw
    get "corbeille", to: "trash#index", as: :trash
    patch "corbeille/restaurer", to: "trash#restore", as: :restore
    delete "corbeille", to: "trash#destroy", as: :purge
  end
  get "organisation/decisions", to: "decisions#index", as: :organisation_decisions
  resources :experiences do
    member do
      # Publication sur le site les4sources.be (catalogue).
      post :publish
      delete :publish, action: :unpublish, as: :unpublish
    end
    resources :experience_availabilities, only: [:create, :destroy], path: :disponibilites
  end
  resources :lodgings
  resources :humans do
    member do
      patch :toggle_cycle_active
      post :create_account
      post :resend_invitation
    end
  end
  resources :human_roles
  # Ligne de garde (Twilio) : qui décroche maintenant, heure de bascule, journal.
  resource :on_call, only: [:show, :update], controller: "on_call" do
    patch :phone_holder
  end
  resources :notes, only: %i[create update destroy]
  resources :payments, only: [:index, :show, :destroy]
  resources :products
  # Commentaires polymorphes (epic #242) : le fil vit sur la page de l'objet,
  # ces routes ne servent qu'aux Turbo Streams du composant.
  resources :comments, only: %i[create update destroy]

  # Centre de notifications (epic #242, phase 2). `show` est le point d'entrée
  # de TOUS les liens (colonne du tableau de bord, email) : il marque la
  # notification lue puis redirige vers l'objet — une seule mécanique, jamais
  # dupliquée. Plus de route `bell` depuis le 2026-09-20 : la cloche a quitté la
  # barre du haut, les notifications se rendent avec le tableau de bord.
  resources :notifications, only: %i[index show] do
    collection do
      post :read_all
      patch :preferences
    end
  end

  # Paramètres > Notifications : qui reçoit les notifications comptables.
  resource :notification_settings, only: %i[show update], path: "parametres/notifications"

  # Paramètres > Entités juridiques (Michael, 2026-10-30) : sorties de la
  # Comptabilité, elles gardent leur contrôleur `Finance::` et leurs noms de
  # route. L'ancienne adresse renvoie ici.
  scope module: :finance, as: :finance do
    resources :legal_entities, path: "parametres/entites-juridiques", except: [:show]
  end
  get "finance/entities", to: redirect("/parametres/entites-juridiques")

  # Paramètres > Dépôt-vente (epic #248) : le carnet des artisans déposants.
  # Pas de `show` — la fiche vit sur les relevés mensuels (phase 2).
  resources :consignors, except: [:show] do
    member do
      patch :deactivate
      patch :reactivate
      # Sa feuille du carnet Artisanat, à imprimer (epic #359, phase 3).
      get :sheet
    end
  end

  # Les carnets de l'épicerie (epic #359, phase 3) : feuilles A4 à imprimer
  # depuis le navigateur, et coordonnées bancaires de leurs QR EPC.
  namespace :shop do
    get "sheets/grocery",        to: "sheets#grocery",        as: :grocery_sheet
    get "sheets/bread",          to: "sheets#bread",          as: :bread_sheet
    get "sheets/grocery_prices", to: "sheets#grocery_prices", as: :grocery_prices_sheet
    resource :settings, only: %i[show update]
    # Le contrôle mensuel des carnets Épicerie et Boulangerie (phase 5) : trois
    # totaux par carnet, l'écart figé, et la ventilation de la « Caisse
    # épicerie » du mois.
    get   "monthly_checks",                    to: "monthly_checks#index",     as: :monthly_checks
    get   "monthly_checks/:month",             to: "monthly_checks#show",      as: :monthly_check,
                                               constraints: { month: /\d{4}-\d{2}/ }
    post  "monthly_checks/:month/ventilation", to: "monthly_checks#ventilate", as: :monthly_check_ventilation,
                                               constraints: { month: /\d{4}-\d{2}/ }
    patch "monthly_checks/:month/:channel",    to: "monthly_checks#update",    as: :monthly_check_notebook,
                                               constraints: { month: /\d{4}-\d{2}/, channel: /grocery|bread/ }
  end
  resources :projects
  # Cuisine (epic #219) — URLs admin en anglais, interface en français.
  namespace :kitchen do
    root to: "orders#index"
    resource :settings, only: [:show, :update]
    # Reporting de la cuisine (epic #269, phase 2) : sous Cuisine et non sous
    # Reporting — c'est Malau qui le lit, au même endroit que ses services.
    get "reporting", to: "reporting#show", as: :reporting
    # L'export des dépenses a sa propre adresse : la page en livre deux, et un
    # seul `format.csv` ne saurait pas lequel des deux produire.
    get "reporting/expenses", to: "reporting#expenses", as: :reporting_expenses
    resources :products, except: [:show]
    resources :orders, only: [:index, :new, :create, :edit, :update, :destroy] do
      collection do
        get :stay_search # autocomplete JSON du champ « Séjour » du formulaire
      end
      member do
        patch :status
        patch :assign
        patch :accept
        # Rattacher une demande orpheline à un séjour, a posteriori (issue #315).
        patch :attach
        get   :new_refusal
        patch :refuse
        get   :shopping_list
      end
    end
  end

  # Canal jeton des factures d'achat (epic #240, phase 3) : le lien de l'email
  # aux membres du pôle. Hors du namespace `finance` — il ne demande pas de
  # connexion, sauf pour contester (motif nominatif).
  get  "achats/valider/:token",  to: "finance/purchase_invoice_validations#show",
                                 as: :finance_purchase_invoice_validation
  post "achats/valider/:token",  to: "finance/purchase_invoice_validations#confirm",
                                 as: :finance_purchase_invoice_validation_confirm
  get  "achats/contester/:token", to: "finance/purchase_invoice_validations#dispute",
                                  as: :finance_purchase_invoice_validation_dispute

  # Canal jeton de la cuisine (epic #219, phase 4) : le lien de l'email au
  # responsable. Hors du namespace `kitchen` — il ne demande pas de connexion.
  get  "kitchen/validate/:token", to: "kitchen/validations#show",    as: :kitchen_validation
  post "kitchen/validate/:token", to: "kitchen/validations#confirm", as: :kitchen_validation_confirm
  get  "kitchen/refuse/:token",   to: "kitchen/validations#refuse",  as: :kitchen_validation_refuse
  resources :rates, only: [:index, :update]
  resources :rental_items
  # Déclarée AVANT `resources :reports`, sinon « kitchen » serait pris pour un id.
  # Le reporting cuisine a déménagé sous Cuisine (epic #269, phase 2) : cette
  # adresse redirige, en conservant la période et le format demandés — des liens
  # et des favoris pointent encore dessus.
  get "reports/kitchen", to: redirect { |params, request|
    target = params[:format].present? ? "/kitchen/reporting.#{params[:format]}" : "/kitchen/reporting"
    [target, request.query_string.presence].compact.join("?")
  }, as: :legacy_kitchen_reports
  # Statistiques du site (2026-10-03), avant `resources :reports` pour la même raison.
  post "site-stats/hits", to: "site_hits#create", as: :site_hits
  get "reports/site-web", to: "site_stats#show", as: :site_stats
  # Reporting des activités (ânes, grimpe…), avant `resources :reports` pour la
  # même raison.
  get "reports/activites", to: "reports#activities", as: :activity_reports
  # L'année des porteurs d'activité (dû, relevé, payé), même raison.
  get "reports/porteurs", to: "carrier_reports#show", as: :carrier_reports
  resources :reports
  # Paramètres › Accès : les rôles d'accès des comptes (2026-10-09).
  get "access", to: "access_roles#index", as: :access_roles
  patch "access", to: "access_roles#update"
  # Les chapitres du Guide que lit chaque rôle (Michael, 2026-10-19).
  patch "access/guide", to: "access_roles#update_guide_chapters", as: :access_guide_chapters
  resources :roles
  resources :rooms
  resources :services
  resources :spaces
  resources :tasks
  # Pôles (epic #239). Les adhésions vivent SOUS le pôle : elles n'existent pas
  # sans lui, et l'écran d'édition est leur seul point d'entrée.
  resources :teams do
    resources :memberships, only: %i[create update destroy], controller: "team_memberships"
    # Le budget de l'année d'un pôle, désigné par l'année : /teams/3/budgets/2026/edit.
    resources :budgets, only: %i[edit update], controller: "team_budgets"
  end
  resources :watchman_notes

  # Finances (issue #155, lot A phase 1) — comptes courants internes et grand
  # livre. Réservé à la comptabilité, derrière Devise comme le reste de l'admin.
  namespace :finance do
    resources :households
    resources :accounts do
      member do
        # La lecture agrégée d'un compte, sur une période choisie. Derrière
        # Devise comme le reste : tous les habitants ont un accès Claudy, une
        # porte publique par jeton n'achèterait rien de plus.
        get :retrospective
        # Le détail d'un poste encore dû, ouvert en fenêtre au clic sur son
        # montant (Michael, 2026-09-20) : « Bar 273,09 € » ne dit pas ce qu'on
        # a bu. Le poste est dans l'URL parce que la fenêtre doit être un lien
        # partageable et rechargeable, pas un état de page.
        get "poste/:flow", action: :poste, as: :poste
        # Une case de la frise de l'année : un poste, un mois (« 2026-07 »).
        get "mois/:flow/:mois", action: :mois, as: :mois, constraints: { mois: /\d{4}-\d{2}/ }
      end
      resources :entries, only: [:create, :destroy], controller: "account_entries"
      resources :settlements, only: [:create]
    end
    # Routes nommées AVANT la ressource : sinon `/finance/catalog/print` serait
    # capté par `catalog#show` avec `id = "print"`.
    get "catalog/print", to: "catalog#print", as: :catalog_print
    get "catalog/bar_sheet", to: "catalog#bar_sheet", as: :catalog_bar_sheet
    get "catalog/suggest_price", to: "catalog#suggest_price", as: :catalog_suggest_price
    resources :catalog do
      resources :prices, only: [:create, :destroy], controller: "catalog_prices"
    end
    resources :recurring_charges, except: [:show] do
      collection do
        get :preview
        post :generate
      end
    end
    resources :paper_sheets do
      member do
        get :encode
        post :save_encoding
      end
    end
    # Batch cooking (epic #246). Saisissable par tout utilisateur connecté : les
    # cuisiniers ont un accès Claudy, et c'est en cuisine, sur un téléphone, que
    # la session se note.
    resources :batch_cooking_sessions, except: [:show]
    # Comptabilité en partie double (issue #177). Le référentiel et les deux
    # lectures — grand livre et balance. Aucune route ne permet de SAISIR une
    # écriture : elles se génèrent, elles ne se saisissent jamais.
    get "accounting", to: "accounting#index"
    # Le détail d'un montant de « Peut-on dépenser ? » (2026-10-19), ouvert en
    # fenêtre au clic : les séjours à encaisser, ce qui est à payer, les dettes
    # au-delà de l'horizon, les prêts à rendre.
    get "accounting/verdict/:legal_entity_id/:part", to: "accounting#verdict_detail", as: :accounting_verdict_detail,
                                                     constraints: { part: /incoming|outgoing|liabilities_later|loans/ }
    # La Situation financière (Michael, 2026-11-12) : la lecture des
    # administrateurs, sortie de la Comptabilité. Mêmes chiffres que l'ancienne
    # vue d'ensemble, réservés aux Sourciers ; le détail d'un montant s'ouvre
    # en fenêtre comme avant.
    get "situation", to: "situation#show", as: :situation
    get "situation/verdict/:legal_entity_id/:part", to: "situation#verdict_detail", as: :situation_verdict_detail,
                                                    constraints: { part: /incoming|outgoing|liabilities_later|loans/ }
    # Le guide de la personne qui démarre (2026-10-17) : circuit, routine,
    # lexique. L'aide posée sous le titre de chaque écran y renvoie.
    get "guide", to: "guide#show", as: :guide
    # La trésorerie (lecture seule) : le solde, ce qui doit rentrer et sortir.
    get "treasury", to: "treasury#show"
    # Le budget détaillé (étape 4 du redressement, 2026-10-18) : une année,
    # une entité, une ligne par pôle et par compte.
    get "budget", to: "budgets#show", as: :budget
    patch "budget", to: "budgets#update"
    get "ledger", to: "ledger#index"
    get "ledger/export", to: "ledger#export", as: :export_ledger
    # Les journaux et la fiche d'une écriture (Michael, 2026-12-22). Lecture
    # seule : l'`id` d'un journal est sa clé (« purchases », « bank-3 »).
    resources :journals, path: "journaux", only: %i[index show]
    resources :journal_entries, path: "ecritures", only: %i[show]
    # Rapprochement bancaire (Michael, 2026-12-22) : la banque contre le grand
    # livre, par structure et à une date. Lecture seule.
    get "rapprochement-bancaire", to: "bank_reconciliations#show", as: :bank_reconciliation
    # Lettrage des comptes de tiers 40 / 44 (Michael, 2026-12-22).
    resources :letterings, path: "lettrage", only: %i[index create destroy] do
      collection do
        post :auto, path: "automatique"
        post :assign, path: "attribuer-tiers"
      end
    end
    # Les opérations diverses tapées à la main (Michael, 2026-12-22) :
    # régularisations, extournes, reclassements. Une OD passée ne se modifie
    # pas : elle s'extourne au 1er jour de l'exercice suivant ou se contre-passe.
    resources :manual_entries, path: "operations-diverses", only: %i[index new create show] do
      member do
        post :extourne
        post :reverse, path: "contre-passer"
      end
    end
    # La TVA des structures assujetties (Michael, 2026-12-22) : une déclaration
    # par trimestre (`key` = « 2026-T4 ») et le listing annuel des clients,
    # nommé avant pour ne pas passer pour un trimestre.
    get "tva/listing-clients", to: "vat_listings#show", as: :vat_listing
    patch "tva/listing-clients", to: "vat_listings#update"
    resources :vat_returns, path: "tva", param: :key, only: %i[index show destroy] do
      member do
        post "", action: :create
        patch :treat, path: "regime"
      end
    end
    # Les comptes annuels au schéma BNB (2026-10-20) : bilan, compte de
    # résultats et affectation d'un exercice, en regard du précédent.
    get "annual_accounts", to: "annual_accounts#show", as: :annual_accounts
    # Ce que le comptable emporte : un ZIP de CSV par entité et par exercice.
    get "accountant_export", to: "accountant_exports#show", as: :accountant_export
    get "accountant_export/download", to: "accountant_exports#download", as: :download_accountant_export
    # Le registre des immobilisations et les dotations aux amortissements. Pas
    # de `show` : un bien se lit dans le registre. Une dotation se passe pour
    # tout l'exercice et s'annule bien par bien.
    resources :fixed_assets, path: "immobilisations", except: [:show] do
      collection { post :depreciate }
    end
    post "immobilisations/dotations/:id/annuler", to: "fixed_assets#cancel_depreciation", as: :cancel_fixed_asset_depreciation
    get "trial_balance", to: "trial_balance#index"
    get "trial_balance/export", to: "trial_balance#export", as: :export_trial_balance
    # La balance des tiers (2026-10-30) : le solde de chaque fournisseur ou
    # client à une date.
    get "third_party_balance", to: "third_party_balance#index"
    # Journal de trésorerie (issue #179). `unallocated` est nommée AVANT la
    # ressource : sinon `/finance/cash_entries/unallocated` serait capté par
    # `show` avec `id = "unallocated"`.
    get "cash_entries/unallocated", to: "cash_entries#unallocated", as: :unallocated_cash_entries
    # « Proposer pour toutes les lignes affichées » (Michael, 2026-11-26) : Jev
    # et les règles sur la page de la file, puis la revue des propositions.
    get "cash_entries/unallocated/propositions", to: "cash_entries#propositions", as: :unallocated_propositions
    post "cash_entries/unallocated/propositions", to: "cash_entries#propose"
    get "analytic_balance", to: "analytic_balance#index"
    resources :coda_imports, only: [:index, :show, :create]
    # L'arrêté du mois — la porte d'entrée de la comptabilité mensuelle.
    get "monthly_close", to: "monthly_close#show"
    post "monthly_close/close", to: "monthly_close#close", as: :close_monthly_close
    post "monthly_close/reopen", to: "monthly_close#reopen", as: :reopen_monthly_close
    get "cross_check", to: "cross_check#index"
    # La file « À payer » (epic #240, phase 4) : tout ce que la maison doit et
    # qui attend son virement, toutes dettes confondues.
    get "payables", to: "payables#index", as: :payables
    # Le fichier de virements SEPA (pain.001.001.03) des dettes cochées, pour
    # l'import de Triodos Internet Banking (2026-11-05). Ne paie rien.
    post "payables/sepa", to: "payables#sepa", as: :payables_sepa
    # Dettes et litiges sans facture (2026-10-13) : la taxe d'Yvoir, un
    # arriéré, une contestation — ce qui pèse sur la trésorerie avant d'avoir
    # une facture. Pas de `show` : tout tient dans la liste.
    resources :liabilities, path: "dettes", except: [:show]
    # L'échéancier comptable (ex-base Notion « Échéancier comptable »). Les
    # obligations sont nommées AVANT les échéances : sinon
    # `/finance/deadlines/obligations` serait capté par `deadlines#show`. Pas de
    # `destroy` sur une obligation : elle se désactive, sinon ses échéances
    # passées deviendraient orphelines. Pas de `create` sur une échéance : elle
    # naît de sa règle, jamais d'un formulaire.
    resources :compliance_obligations, path: "deadlines/obligations", except: %i[show destroy]
    resources :compliance_deadlines, path: "deadlines", only: %i[index show update] do
      member do
        post :start
        post :close
        post :reopen
      end
    end
    # Relevés de rémunération des porteurs d'activité (epic #244, phase 3) :
    # générer un brouillon, l'émettre, le voir. Pas d'update — un relevé émis
    # est figé, une erreur se corrige en le rouvrant (contre-passation).
    resources :carrier_statements, only: %i[index show create destroy] do
      member do
        post :issue
        # Le solder par une ligne bancaire déjà passée (un porteur payé sur
        # facture, en un ou plusieurs virements).
        post :pay
        # Le repasser au nom de qui paie le porteur aujourd'hui.
        post :repost
        # Le rouvrir en brouillon pour le corriger (contre-passation).
        post :reopen
      end
      # Dans un brouillon : corriger le montant d'une ligne, ou la retirer.
      resources :lines, controller: "carrier_statement_lines", only: %i[update destroy]
    end
    get "collection_cost", to: "collection_cost#index"
    # Justificatif mensuel des frais Stripe (epic #240, phase 5) : un PDF par
    # compte et par mois, déposé depuis la page « Coût d'encaissement ». Aucune
    # écriture — les frais sont déjà comptabilisés par la ventilation.
    resources :stripe_fee_invoices, only: [:create, :destroy]
    # Stripe (epic #250, phase 2) : l'état de chaque compte et les
    # correspondances par catégorie. La route nommée passe AVANT la ressource,
    # sinon `/finance/stripe/mappings/new` serait capté par `stripe#index`.
    get "stripe", to: "stripe#index", as: :stripe
    patch "stripe/accounts/:id/mode", to: "stripe#update_mode", as: :stripe_account_mode
    resources :stripe_category_mappings, path: "stripe/mappings", except: %i[index show]
    resources :allocation_rules, except: [:show] do
      member { post :move }
    end
    # Feuille de caisse mensuelle (epic #243, phase 2). Nommée AVANT les motifs
    # pour que `/finance/cash/motifs` reste lisible à côté de `/finance/cash`.
    get "cash", to: "cash_sheet#show", as: :cash_sheet
    post "cash/lines", to: "cash_sheet#create", as: :cash_sheet_lines
    get "cash/lines/:id/edit", to: "cash_sheet#edit", as: :edit_cash_sheet_line
    patch "cash/lines/:id", to: "cash_sheet#update", as: :cash_sheet_line
    post "cash/lines/:id/exclude", to: "cash_sheet#exclude", as: :exclude_cash_sheet_line
    # La photo de la feuille papier du mois (Michael, 2026-11-12) : une par mois.
    post "cash/photo", to: "cash_sheet#attach_photo", as: :cash_sheet_photo
    delete "cash/photo", to: "cash_sheet#remove_photo"
    # Comptages de caisse (epic #243, phase 3). Pas de `show` : un comptage se
    # lit dans la liste, il n'a pas assez à dire pour mériter sa page. Pas de
    # `destroy` non plus — un comptage est un fait daté.
    resources :cash_counts, path: "cash/counts", only: %i[index new create edit update]
    # Dépôt-vente : le tableau de bord mensuel des relevés (epic #248, phase 2),
    # la fiche d'un relevé, sa vérification et son règlement (phase 3).
    resources :consignment_reports, path: "consignments", only: %i[index show update] do
      member do
        post :resend
        post :verify
        post :settle
        post :repost
        post :link_invoice
        post :unlink_invoice
      end
      collection { get :yearly }
    end
    # Motifs de caisse (epic #243). Pas de `destroy` : un motif se désactive,
    # sinon une feuille de caisse passée perdrait son vocabulaire.
    # Boite de réception (messagerie, phase 1) : la file des mails de `compta@`.
    # Pas de `destroy` : un mail s'ignore, il ne se supprime pas.
    resources :mail_messages, path: "inbox", only: %i[index show] do
      member do
        post :ignore
        post :restore
      end
      collection { post :sync }
    end
    # Factures d'achat (epic #240, phase 2). Pas de `destroy` : une pièce
    # comptable ne se supprime pas, elle se conteste ou se contre-passe.
    resources :purchase_invoices, path: "purchases", except: %i[destroy] do
      member do
        post :submit
        post :dispute
        post :reopen
        # Validation par le pôle depuis la fiche admin (phase 3), en miroir du
        # canal jeton : mêmes règles, même trace.
        post :validate_by_team
        # Règlement en espèces depuis la fiche (epic #240, phase 4).
        post :pay_in_cash
        # Payée en magasin par un membre : sa note de frais la rembourse.
        post :paid_by_member
        # Défaire la passation d'une facture sans paiement (doublon…) et
        # relier un paiement passé au 440000 sans elle (Michael, 2026-11-05).
        post :unpost
        post :link_payment
        # Déjà réglée par la banque à l'encodage (Michael, 2026-11-12) : relier
        # la ligne du relevé arrivée depuis, ou retirer la déclaration.
        post :record_bank_payment
        post :unsettle
        # « Pas de virement à faire » sur une facture déjà comptabilisée :
        # domiciliée, ou déjà débitée (Michael, 2026-11-12, SWDE #33).
        post :declare_settlement
        # La pièce se remplace quel que soit le statut : ce n'est pas une
        # donnée comptable, et une facture comptabilisée ne se modifie plus.
        post :replace_document
      end
    end
    resources :cash_motifs, path: "cash/motifs", except: %i[show destroy] do
      member do
        post :move
        patch :deactivate
        patch :reactivate
      end
    end
    resources :allocation_suggestions, only: [:update] do
      collection { post :bulk }
    end
    # Notes de frais et notes de mission (epic #241, phase 1). L'action de
    # passage en traitement ne peut pas s'appeler `process` : c'est le point
    # d'entrée de toute action Rails.
    resources :expense_reports, path: "expense_reports" do
      member do
        post :start_processing
        post :reject
        post :pay_in_cash
        post :unprocess
      end
    end

    # Les charges fixes (2026-09-30) : des prévisions pour la trésorerie, pas
    # des dettes — elles se suppriment sans laisser d'écriture orpheline.
    resources :recurring_expenses, except: [:show]

    # Les tiers (epic #240, phase 1) : on les désactive, on ne les détruit pas —
    # des écritures les portent.
    resources :third_parties, except: %i[show destroy] do
      # Création express depuis le formulaire d’une facture (JSON).
      collection { post :quick }
      member do
        patch :deactivate
        patch :reactivate
      end
    end

    resources :cash_entries do
      member do
        post :post_entry
        post :unpost
        post :exclude
        post :ventilate
        # Solder le compte créditeur d'un membre depuis une ligne sortante
        # (epic #246, phase 2).
        post :payout
        # Payer une facture d'achat depuis une ligne sortante (epic #240,
        # phase 4) : même geste, autre dette.
        post :pay_invoice
        # Rapprocher une ligne sortante d'une note de frais (epic #241, phase 3).
        post :pay_expense_report
        # Rapprocher une ligne sortante d'un relevé de porteur (epic #244,
        # phase 3).
        post :pay_carrier_statement
        # Rapprocher une ligne sortante d'un relevé de dépôt-vente (epic #248,
        # phase 3).
        post :pay_consignment_report
        # Rapprocher une ligne bancaire entrante de son versement Stripe
        # (epic #250, phase 2).
        post :reconcile_payout
        # Encaisser une facture de vente depuis une ligne ENTRANTE (epic #240,
        # phase 6).
        post :collect_sales_invoice
        # Éteindre la dette d'un habitant depuis une ligne ENTRANTE (issue
        # #349) : le miroir de `payout`.
        post :settle
        # La proposition de Jev d'une ligne sans règle, chargée à la volée dans
        # la file « À affecter » pour ne jamais retenir l'écran.
        get :suggestion
        # Le choix d'un séjour à la main, chargé à l'ouverture d'une ligne de
        # la file (Michael, 2026-10-19).
        get :stays
        # Le détail d'une ligne en modale, depuis la file « À affecter » (epic
        # #288, phase 5) : on le consulte sans quitter sa page ni son rythme.
        get :detail
      end
      resources :allocations, only: [:create, :destroy], controller: "cash_allocations"
      # Modifier la ventilation d'une ligne déjà affectée, comptabilisée ou non
      # (Michael, 2026-10-19) : toutes ses parts sur un écran, en un geste.
      resource :reallocation, only: [:edit, :update], controller: "cash_reallocations"
    end

    # Comptabilité > Ventes (epic #240, phase 6). `new` et `create` prennent
    # `kind` + `source_id` : on facture TOUJOURS une chose précise, désignée
    # depuis la file Facturation — jamais dans le vide.
    # `edit`/`update` corrigent ce qui a été mal saisi (numéro, date, montant,
    # PDF) sans toucher au lien vers ce qu'elle facture.
    resources :sales_invoices, path: "sales", only: %i[index show new create edit update destroy] do
      # Reprise : rattacher les écritures de vente déjà au grand livre.
      collection do
        get :attachable, path: "rattacher"
        post :attach, path: "rattacher"
        post :attach_all, path: "rattacher/tout"
      end
    end

    resources :general_accounts, path: "chart_of_accounts", except: [:show]
    # Les comptes de trésorerie à l'écran (Michael, 2026-10-19) : l'IBAN seul s'y
    # corrige. La création, l'entité et le compte général restent à l'API et au
    # connecteur (`compte_tresorerie`), qui gardent leurs garde-fous.
    resources :cash_accounts, only: [:index, :edit, :update]
    # La clôture annuelle (2026-10-20) : un aperçu (`closing`), puis la
    # clôture qui affecte le résultat, verrouille et pose l'à-nouveau. La
    # réouverture, motivée, ne vaut que pour le dernier exercice clôturé.
    resources :fiscal_years, except: [:show] do
      member do
        get :closing
        post :close
        post :reopen
      end
    end

    resources :statements, only: [:index] do
      collection do
        post :issue
      end
      member do
        post :send_email
        post :remind
        post :mark_settled
        post :regenerate
        post :cancel
      end
    end

    # Partages de revenus (issue #247). Pas de `destroy` sur l'accord : il se
    # désactive, sinon les relevés déjà reversés perdraient leur contrepartie.
    resources :revenue_share_agreements, path: "revenue_shares", except: %i[destroy] do
      member do
        patch :deactivate
        patch :reactivate
      end
      resources :statements, only: %i[create], controller: "revenue_share_statements"
    end
    resources :revenue_share_statements, path: "revenue_share_statements", only: %i[show destroy] do
      member do
        post :issue
        patch :mark_paid
      end
    end
  end

  # La carte du domaine (epic #348, phase 1). Les tuiles passent par Claudy
  # plutôt que par un service tiers : celui qui hébergeait l'orthophoto de 2023
  # n'est plus accessible, et une carte qui dépend d'un compte perdu n'est pas
  # une carte. La route des tuiles est déclarée AVANT `/map` pour que
  # `map/tiles/...` ne soit jamais lu comme un paramètre de la page.
  get "map/tiles/:key/:kind/:z/:x/:y", to: "map_tiles#show", as: :map_tile,
      constraints: { z: /\d+/, x: /\d+/, y: /\d+/, format: /png/ }
  get "map", to: "maps#show", as: :map
  # Les objets de la carte (epic #348, phase 2) : la carte lit et écrit leurs
  # géométries en JSON, la fiche latérale édite le reste en Turbo Stream.
  scope "map" do
    # Le statut UniFi en direct des nœuds Ethernet (phase 10), en JSON.
    get "unifi/devices", to: "map_unifi#devices", as: :map_unifi_devices, defaults: { format: :json }
    # Phase 14 : la recherche du mode actif, en JSON d'identifiants.
    get "search", to: "maps#search", as: :map_search, defaults: { format: :json }
    # Le relief en 3D et la simulation du ruissellement : la page, puis les
    # deux fichiers qu'elle lit (MNT en binaire, ortho qui le drape).
    get "relief", to: "map_reliefs#show", as: :map_relief
    get "relief/grid", to: "map_reliefs#grid", as: :map_relief_grid
    get "relief/texture", to: "map_reliefs#texture", as: :map_relief_texture
    get "relief/surface", to: "map_reliefs#surface", as: :map_relief_surface
    get "relief/landcover", to: "map_reliefs#landcover", as: :map_relief_landcover
    # Les aménagements à l'essai (baissières, keylines, mares) de la vue 3D.
    resources :map_designs, path: "relief/designs", only: %i[index create update destroy], defaults: { format: :json }
    # Le carnet de gestion (phase 6) : les tâches de l'année, mois par mois.
    # `carnet` en français, imposé par l'epic. Les routes de tâches précèdent
    # `resources :map_tasks`, qui lirait sinon `current` comme un `:id`.
    get "carnet", to: "map_tasks#index", as: :map_carnet
    get "tasks/current", to: "map_tasks#current", as: :map_tasks_current
    resources :map_tasks, path: "tasks", only: %i[update destroy]
    resources :map_features, path: "features", only: %i[index show new create update destroy] do
      delete "photos/:photo_id", action: :destroy_photo, on: :member, as: :photo
      # Une tâche naît sur son porteur : le type polymorphe vient de la route,
      # jamais d'un paramètre.
      resources :map_tasks, path: "tasks", only: %i[create]
      # Les notes vocales d'un nœud de réseau (Michael, 2026-12-17).
      resources :voice_notes, controller: "map_voice_notes", only: %i[create destroy]
    end
    # Les commentaires en fil (phase 11). Le point et son premier message
    # naissent ENSEMBLE (`POST /map/comments` avec lat, lng et le texte) : rien
    # n'est créé tant que le premier message n'est pas publié. `new` sert la
    # fiche du point pas encore créé.
    get "comments/new", to: "map_comments#new", as: :new_map_comment
    resources :map_comments, path: "comments", only: %i[create destroy] do
      member do
        post :reply
        post :resolve
        post :reopen
      end
    end
    # Les notes manuscrites (phase 12), en JSON. `PATCH strokes` remplace les
    # tracés d'un bloc (enregistrement automatique, verrou optimiste → 409).
    resources :map_sketches, path: "sketches", only: %i[index show create update destroy] do
      patch :strokes, on: :member
    end
    # Les relevés de biodiversité (phase 13). Même création atomique que les
    # commentaires : `new` sert la fiche d'un point pas encore créé, `create`
    # pose le point et le relevé ensemble. `index` est la liste du panneau
    # (Turbo Frame), `species` l'autocomplétion des espèces déjà saisies,
    # `biodiversite` la page annexe. Avant `resources`, qui lirait sinon
    # `species` comme un `:id`.
    get "observations/new", to: "map_observations#new", as: :new_map_observation
    get "observations/species", to: "map_observations#species", as: :map_observation_species
    get "biodiversite", to: "map_observations#page", as: :map_biodiversite
    resources :map_observations, path: "observations", only: %i[index create update]
    # Les relevés de plantes bio-indicatrices : même création atomique, et
    # `request_analysis` qui en redemande une (l'analyse elle-même passe par
    # l'API agent).
    get "bioindicators/new", to: "map_bioindicators#new", as: :new_map_bioindicator
    resources :map_bioindicators, path: "bioindicators", only: %i[index create update] do
      post :request_analysis, on: :member
    end
    # La carte du jour (phase 3) : occupation au jour choisi, panneau du groupe
    # présent, gîtes et salles restant à tracer. Lecture seule.
    get "occupancy", to: "map_venues#occupancy", as: :map_occupancy
    get "venues/todo", to: "map_venues#todo", as: :map_venues_todo
    get "venues/:id", to: "map_venues#show", as: :map_venue
    # Les plantes nourricières (phase 7) : la fiche d'une plante placée s'ouvre
    # au clic sur son point. Espèces et variétés alimentent l'autocomplétion de
    # la fiche (JSON) ; elles se créent par leur NOM à l'enregistrement de la
    # plante, jamais par un id arbitraire.
    # Le mode Placement : la liste des plantes à placer, chargée dans le tiroir
    # de la carte. Avant `resources :plants`, qui lirait sinon `unplaced`
    # comme un `:id`.
    get "plants/unplaced", to: "plants#unplaced", as: :unplaced_plants
    # « Quelle est cette plante ? » : les photos partent chez Pl@ntNet, les
    # espèces probables reviennent dans la fiche, à valider ou refuser.
    post "plants/identify", to: "plants#identify", as: :identify_plants
    # « Nouvelle plante » : la fiche vide s'ouvre dans le panneau de la carte,
    # et une espèce encore inconnue se crée par son nom, comme à l'édition.
    resources :plants, only: %i[new create show update destroy] do
      member do
        delete "photos/:photo_id", action: :destroy_photo, as: :photo
        # Pose ou déplace le point de la plante (clic, GPS, glisser).
        post :place
        post :unplace
      end
      # Le calendrier de récolte propre à la plante : PATCH remplace toutes ses
      # fenêtres, DELETE la rend à celui de l'espèce, `customize` copie celui de
      # l'espèce pour le modifier.
      resource :harvest, controller: "plant_harvests", only: %i[update destroy] do
        post :customize
      end
      # Les notes datées de la plante : ajout inline et suppression (soft).
      resources :map_notes, path: "notes", only: %i[create destroy]
      # Les tâches de la plante (filière `nourricier` par défaut), même
      # contrôleur que celles des objets : modification et suppression passent
      # par `/map/tasks/:id`.
      resources :map_tasks, path: "tasks", only: %i[create]
    end
    get "species", to: "plant_species#autocomplete", as: :map_species
    get "species/:id/varieties", to: "plant_species#varieties", as: :map_species_varieties
    # Les pages annexes des plantes (phase 7), en français comme le carnet :
    # le calendrier des récoltes, la liste de toutes les plantes, le catalogue
    # des espèces (fiche éditable, variétés, fenêtres de récolte par défaut).
    get "recoltes", to: "harvest_calendar#index", as: :map_recoltes
    get "plantes", to: "plants#index", as: :map_plantes
    resources :plant_species, path: "especes", as: :map_especes, only: %i[index show update destroy] do
      resources :plant_varieties, path: "varietes", as: :varieties, only: %i[create update destroy]
      resource :harvest, controller: "species_harvests", as: :harvest, only: %i[update destroy]
    end
  end

  # Organisation
  # L'agenda des Sourciers (Michael 2026-11-29) : séparé de celui du Pôle
  # Accueil (`/`), les deux évoluent chacun de leur côté.
  get "sourciers/agenda", to: "sourciers_agenda#show", as: :sourciers_agenda
  get "organisation", to: "organisation#index", as: :organisation
  # L'annuaire des pôles, côté lecture (epic #239, phase 3). Le CRUD reste dans
  # les Paramètres : ici on cherche un pôle pour le lire, pas pour le régler.
  get "organisation/poles", to: "organisation#teams", as: :organisation_teams
  resources :cycles do
    member do
      get :closing
      post :close
    end
  end
  resources :cycle_actions, except: [:show] do
    member do
      patch :toggle_completed
      # Occurrences cochées une par une (issue #338).
      patch :complete_occurrence
      # Heures réelles (epic #330, phase 2) : le réel se compte au clic, jamais
      # par le formulaire — `actual_hours` n'y figure pas (décision 2).
      patch :add_actual_hour
      patch :remove_actual_hour
      # Activité économique (epic #330, phase 1).
      patch :toggle_economic
      patch :defer
      patch :defer_next
      patch :undo_defer_next
      # Copie au cycle suivant (epic #330, phase 4) — un second appel la retire.
      patch :copy_next
      patch :settle
      patch :archive
      patch :unarchive
    end
    collection do
      patch :reorder
      patch :archive_completed
    end
  end
  # Les targets d'un membre sur un cycle (epic #330, phase 3). Pas d'`index` ni
  # de `show` : une target ne vit que dans le bloc de la page membre.
  resources :cycle_targets, only: [:create, :destroy] do
    member do
      patch :toggle_achieved
    end
  end
  get "organisation/member/:human_id", to: "organisation#member", as: :organisation_member
  get "organisation/member/:human_id/archives", to: "organisation#archives", as: :organisation_member_archives

  # Épic #81 / issue #99 — le séjour (`resources :stays`) est le SEUL point
  # d'entrée de création ET d'édition. `bookings`/`space_bookings` ne gardent que
  # les routes d'occupation : index/show/past/search/destroy + `edit` (pure
  # redirection vers le séjour). `new`/`create` retirés (Phase 9), `update` retiré
  # (issue #99 — l'écran d'édition legacy n'existe plus, rien ne peut soumettre).
  resources :bookings, except: [:new, :create, :update] do
    collection do
      get "past"
    end
    resources :payments
  end

  resources :space_bookings, except: [:new, :create, :update] do
    get "past", on: :collection
  end

  # Pôle Accueil : clients (Customer) + fusion de doublons / re-ventilation.
  resources :customers, only: [:index, :show, :edit, :update, :destroy] do
    collection do
      get "search" # autocomplete JSON pour la re-ventilation
    end
    member do
      get "merge"
      get "merge_preview"
      post "merge_commit"
      post "reassign"
    end
    # Historique des emails envoyés au client : la liste vit sur la fiche, le
    # corps du message s'ouvre dans la modale Turbo. URL admin en anglais.
    resources :sent_emails, only: [:show]
  end

  # Vue admin Pôle Accueil — index des Stays récents filtrable par source (Devise).
  # URLs admin en anglais. Déclarée AVANT `resources :stays` pour que
  # /stays/recents ne soit pas capté par la route /stays/:id.
  get "stays/recents", to: "stays#recent", as: :recent_stays

  # Détails d'un séjour (chargé dans une modale Turbo Frame depuis la page client).
  # Le CRUD admin d'une activité SUR un séjour (epic #55, Phase 6) est imbriqué
  # sous cette ressource : la création porte TOUJOURS le séjour dans l'URL, si
  # bien qu'une activité ne peut jamais naître sans son séjour d'attache.
  # CRUD Séjour admin (epic #66, Phase 1) — le séjour devient le point d'entrée
  # de création composable côté admin (hébergement + activités). URLs anglaises.
  # `show` reste rendu sans layout (fragment de modale) ; new/edit sont des pages
  # pleines. La route `stays/recents` ci-dessus est déclarée AVANT pour ne pas
  # être captée par `/stays/:id`.
  resources :stays, only: [:index, :show, :new, :create, :edit, :update, :destroy] do
    collection do
      # Vérification de disponibilité en temps réel dans le form de composition
      # (issue #77) : lodging_id + dates → JSON { available: bool }. Informe sans
      # bloquer (le forçage reste la seule décision de blocage).
      get :availability
      # Grilles de composition datées (espaces + camping/van) rechargées quand
      # les dates du séjour changent : rend le frame `stay_compose_grids`.
      # POST = chemin nominal — le form envoie sa composition complète pour que
      # le frame se re-rende sans la perdre. GET = repli dates-seules (sans JS).
      get  :compose_grids
      post :compose_grids
      # Devis live du form de composition (issue #73) : recalcule le panneau
      # « Devis (B2C) » en Turbo Stream à chaque changement, via PricingModel.
      post :quote
      # Fusion de séjours depuis le calendrier (epic #81, Phase 2). Trois étapes
      # rendues PAR LE SERVEUR (fragments HTML, aucune vérité recalculée en JS) :
      #   - merge_setup   : étape A — désignation du séjour survivant (cartes radio) ;
      #   - merge_preview : étape B — aperçu dry-run (Stays::MergePreview) ;
      #   - merge         : commit — Stays::MergeService, puis redirection + flash.
      post :merge_setup
      post :merge_preview
      post :merge
    end
    member do
      # Action rapide depuis la modale du calendrier (issue #76) : bascule
      # pending ↔ confirmed sans ouvrir le form d'édition, réponse Turbo Stream.
      patch :update_status
      # Changement rapide de catégorie depuis la modale (Michael 2026-07-21),
      # sans ouvrir le form d'édition. URL admin en ANGLAIS.
      patch :update_category
      # Statut de facturation changé depuis la section « Comptabilité » de la
      # modale (Michael, 2026-10-19), sans ouvrir le form d'édition.
      patch :update_invoice_status
      # Édition de la note INTERNE depuis la modale séjour (Michael 2026-07-26),
      # sans ouvrir le form d'édition. C'est l'écriture la plus fréquente du
      # quotidien : elle mérite d'être à un clic.
      patch :update_notes
      # Note pour le client, affichée sur sa page web (Michael, 2026-12-22).
      patch :update_public_notes
      # Note COMPTABLE, même mécanique que la note interne (Michael, 2026-10-19).
      patch :update_accounting_notes
      # Demande de modification client (issue #133) : approbation / refus par
      # l'équipe. C'est le seul chemin qui applique la demande au séjour.
      post :approve_change_request
      post :refuse_change_request
      # Renvoi MANUEL de l'email « votre séjour est confirmé » (Malau,
      # 2026-08-20). L'envoi nominal est automatique à la confirmation ; ce
      # bouton sert quand le client a perdu le message ou a changé d'adresse.
      # Seul chemin qui passe outre l'idempotence `confirmation_email_sent_at`.
      post :send_confirmation_email
      # Pré-confirmation par le Pôle Accueil (issue #215) : l'écran de demande
      # d'acompte (GET) puis son envoi (POST). Un seul chemin, deux verbes —
      # `as: nil` sur le POST, sinon Rails refuserait le nom de route en double.
      get  :pre_confirm
      post :pre_confirm, action: :create_pre_confirmation, as: nil
      # Refus d'une demande par le Pôle Accueil (Michael 2026-09-08) : l'écran
      # de saisie du motif (GET) puis son application (POST). Même forme que la
      # pré-confirmation ci-dessus — un seul chemin, deux verbes, `as: nil` sur
      # le POST pour ne pas déclarer le nom de route en double.
      get  :refuse
      post :refuse, action: :create_refusal, as: nil
    end
    resources :experience_bookings, only: [:create]
    # Gestion des paiements DEPUIS la modale séjour (issue paiements-secrétaire) :
    # ajout d'un paiement et bascule de statut (pending ↔ paid), sans quitter la
    # modale. Le paiement porte TOUJOURS le séjour dans l'URL — jamais un paiement
    # sans séjour d'attache. URLs admin en anglais.
    resources :payments, only: [:create, :update, :destroy], controller: "stay_payments"
    # Payer avec un bon cadeau (Michael, 2026-11-29, lot 2).
    resources :gift_voucher_redemptions, only: [:create, :destroy]
    # Pizza Party privées payées sur Tranches de Vie (issue #339) : rattachement
    # manuel depuis la fiche séjour, lecture seule de l'API de l'autre app.
    resources :party_reservations, only: [:index, :create, :update, :destroy], controller: "stay_party_reservations" do
      collection do
        post :sync
      end
    end
    # Services annexes (Michael, 2026-10-23) : prêt d'un set de disc-golf…,
    # une ligne libellé + montant, préremplie depuis le catalogue /services.
    resources :service_lines, only: [:create, :destroy], controller: "stay_service_lines"
    # Souhaits d'activités à placer, et cautions (Michael, 2026-12-22).
    resources :activity_wishes, only: [:create, :destroy], controller: "stay_activity_wishes" do
      post :place, on: :member
    end
    resources :cautions, only: [:create, :update, :destroy], controller: "stay_cautions"
    # Feuille de bar du groupe (Michael, 2026-10-13) : l'écran d'encodage, à
    # côté de la photo de la feuille, et les photos elles-mêmes.
    resource :bar_sheet, only: [:show, :update], controller: "stay_bar_sheets" do
      post :photos, action: :add_photos
      delete "photos/:photo_id", action: :remove_photo, as: :photo
    end
  end
  resources :experience_bookings, only: [:index, :show, :update, :destroy] do
    collection do
      # Tenue de l'activité (epic #244, phase 2) : la file de ce qui attend un
      # verdict, et le geste en masse de l'admin global.
      get  :outcomes
      post :bulk_outcome
    end
    member do
      patch :confirm         # validation par le porteur (canal admin)
      patch :restore         # rétablir une activité retirée par erreur
      get   :new_refusal     # formulaire de refus (raison obligatoire)
      patch :refuse          # application du refus avec raison
      patch :record_outcome  # « a eu lieu » / « n'a pas eu lieu »
      patch :payout          # qui a tenu la prestation, et combien on lui doit
    end
  end

  # Canal jeton — validation d'activité par le porteur depuis l'email (epic #55,
  # Phase 2). La VALIDATION passe par une page de confirmation légère (GET) puis
  # un POST : jamais de mutation sur simple GET préchargeable. Le REFUS exige une
  # raison, donc une connexion : le lien renvoie vers le formulaire admin.
  get  "activites/valider/:token",  to: "experience_booking_validations#show",    as: :activity_validation
  post "activites/valider/:token",  to: "experience_booking_validations#confirm", as: :activity_validation_confirm
  get  "activites/refuser/:token",  to: "experience_booking_validations#refuse",  as: :activity_validation_refuse

  # Canal jeton — déclaration de tenue depuis le rappel (epic #244, phase 2).
  # Même partage que la validation : « a eu lieu » se confirme sur une page puis
  # POSTe (jamais de mutation sur un GET préchargeable), « n'a pas eu lieu »
  # exige une connexion et renvoie vers l'écran admin.
  get  "activites/tenue/:token",     to: "experience_booking_outcomes#show",    as: :activity_outcome
  post "activites/tenue/:token",     to: "experience_booking_outcomes#held",    as: :activity_outcome_held
  get  "activites/non-tenue/:token", to: "experience_booking_outcomes#no_show", as: :activity_outcome_no_show

  # Espace client activités (token-based, sans Devise).
  get  "mon-sejour/:token/activites", to: "public/activity_selections#show",   as: :public_activity_selection
  post "mon-sejour/:token/activites", to: "public/activity_selections#create",  as: :public_activity_selection_create

  # Canal jeton — flux iCal des gardes, abonnable depuis Google Agenda
  # (issue #142). Le jeton passe en paramètre (`?token=…`) et non dans le chemin :
  # Google Agenda ne veut qu'une URL, et un jeton en query se recopie tel quel.
  # Lecture seule, sans Devise (Google récupère l'URL sans cookie).
  get "watchman.ics", to: "watchman_ics#show", as: :watchman_ics

  # Facturation — poste de travail du Pôle Admin (Michael 2026-07-26). Remplace
  # « Comptabilité / Tableau de bord » (`/comptabilite`, retiré). URL admin en
  # ANGLAIS, comme le reste de l'admin.
  get "invoicing", to: "invoicing#index", as: :invoicing
  patch "invoicing/:kind/:id/status", to: "invoicing#update_status", as: :invoicing_status

  get "pages/day", to: "pages#day", as: :day_details
  get "recent-activity", to: "pages#recent_activity", as: :recent_activity
  get "pages/dashboard", to: "pages#dashboard", as: :dashboard
  # Mes notes de frais et de mission (Michael 2026-12-09) : chaque membre
  # retrouve les siennes, leur statut, et corrige celles que la compta n'a pas
  # encore traitées. La liste de la Comptabilité reste aux Administratifs.
  resources :my_expense_reports, path: "mes-notes-de-frais", only: %i[index show edit update destroy]
  # Nouvelle interface (redesign, Michael 2026-10-24) : l'écran « Aujourd'hui ».
  # L'interrupteur entre les deux interfaces a disparu le 2026-12-22 : la
  # nouvelle est la seule.
  get "aujourdhui", to: "pages#today", as: :today
  # Écran d'exemple React (Inertia, 2026-12-15), voir docs/ecrans-react.md.
  get "exemple-react", to: "react_example#show", as: :react_example
  # La vitrine du socle (lot 0) est devenue le catalogue du design system.
  get "exemple-react/socle", to: redirect("/design-system")
  get "design-system", to: "design_system#show", as: :design_system
  post "design-system/essai", to: "design_system#try_form", as: :design_system_try
  post "design-system/geste", to: "design_system#gesture", as: :design_system_gesture
  get "design-system/:slug", to: "design_system#show", as: :design_system_page
  get "pages/other_bookings", to: "pages#other_bookings"
  get "pages/other_space_bookings", to: "pages#other_space_bookings"
  get "pages/month_details", to: "pages#month_details", as: :month_details

  get "reports/lodging/:id", to: "reports#lodging", as: :lodging_reports

  # Funnel B2C natif /reservation — 3 étapes (tranche 2 ; l'étape « activités »
  # a été retirée le 2026-09-08, décision Michael).
  # Étape 1 : dates + groupe + animal  →  Étape 2 : composition  →  Étape 3 :
  # coordonnées
  #
  # Pourquoi plus d'étape « activités » : l'équipe planifie le calendrier des
  # activités un mois avant le séjour, pas au moment de la demande. Choisir un
  # créneau daté six mois à l'avance obligeait le visiteur à trancher sur une
  # offre qui n'existait pas encore, et allongeait le funnel d'un écran pour
  # rien. Le rail email (ActivitySelections) fait ce travail au bon moment.
  get  "reservation",              to: "public/reservations#start",              as: :public_reservation_start
  get  "reservation/sejour",       to: "public/reservations#dates",              as: :public_reservation_dates
  post "reservation/sejour",       to: "public/reservations#advance_dates",      as: :public_reservation_advance_dates
  get  "reservation/composer",     to: "public/reservations#compose",            as: :public_reservation_compose
  post "reservation/devis",        to: "public/reservations#quote",              as: :public_reservation_quote
  post "reservation/composer",     to: "public/reservations#advance_compose",    as: :public_reservation_advance_compose
  get  "reservation/coordonnees",  to: "public/reservations#contact",            as: :public_reservation_contact
  post "reservation/coordonnees",  to: "public/reservations#create",             as: :public_reservation_create
  get  "reservation/calendrier",   to: "public/reservations#availability_calendar", as: :public_reservation_availability_calendar
  # Galerie photo d'un gîte — chargée à la demande dans un Turbo Frame. Rendre
  # les 39 images dans CHAQUE /reservation/composer alourdissait la page pour
  # tout le monde et faisait passer la suite de tests de 38 s à 2 min 23.
  get  "reservation/gite/:slug/photos", to: "public/reservations#lodging_photos", as: :public_reservation_lodging_photos

  # Mises au vert (Michael, 2026-12-22) — formulaire public à part, en React.
  get  "reservation/mise-au-vert",       to: "public/retreats#show",   as: :public_retreat
  post "reservation/mise-au-vert",       to: "public/retreats#create"
  post "reservation/mise-au-vert/prix",  to: "public/retreats#quote",  as: :public_retreat_quote
  get  "reservation/mise-au-vert/tva",   to: "public/retreats#vat",    as: :public_retreat_vat
  get  "reservation/mise-au-vert/merci", to: "public/retreats#thanks", as: :public_retreat_thanks
  post "reservation/mise-au-vert/devis",        to: "public/retreat_quotes#create", as: :public_retreat_quotes
  get  "reservation/mise-au-vert/devis/:token", to: "public/retreat_quotes#show",   as: :public_retreat_quote_document

  # Stages et formations (Michael, 2026-12-26) — le même formulaire, à leurs règles.
  get  "reservation/stage",       to: "public/workshops#show",   as: :public_workshop
  post "reservation/stage",       to: "public/workshops#create"
  post "reservation/stage/prix",  to: "public/workshops#quote",  as: :public_workshop_quote
  get  "reservation/stage/tva",   to: "public/workshops#vat",    as: :public_workshop_vat
  get  "reservation/stage/merci", to: "public/workshops#thanks", as: :public_workshop_thanks
  post "reservation/stage/devis",        to: "public/workshop_quotes#create", as: :public_workshop_quotes
  get  "reservation/stage/devis/:token", to: "public/workshop_quotes#show",   as: :public_workshop_quote_document

  # Bons cadeaux (Michael, 2026-11-29) — page publique d'achat, retour de
  # Stripe, et le bon lui-même à imprimer (par jeton, sans compte).
  get  "bons-cadeaux",               to: "public/gift_vouchers#new",    as: :public_gift_vouchers
  post "bons-cadeaux",               to: "public/gift_vouchers#create"
  get  "bons-cadeaux/:token/merci",  to: "public/gift_vouchers#thanks", as: :public_gift_voucher_thanks
  get  "bon-cadeau/:token",          to: "public/gift_vouchers#show",   as: :public_gift_voucher

  # Page client du séjour-composite (epic #26, Phase 1) — jeton, sans Devise.
  # Route à la racine (et non sous /public) : c'est l'URL envoyée aux clients et
  # la cible des redirections Stripe, on la garde courte, comme /reservation/sejour.
  # Portail client (epic #126, Phase 2) — connexion par code à usage unique
  # envoyé par email. Session propre (cookie signé dédié), aucun lien avec
  # Devise : le portail n'ouvre JAMAIS d'accès admin.
  get    "portail",              to: "portal/sessions#new",         as: :portal
  post   "portail/code",         to: "portal/sessions#create_code",  as: :portal_code
  get    "portail/verification", to: "portal/sessions#verify",       as: :portal_verify
  post   "portail/connexion",    to: "portal/sessions#create",       as: :portal_login
  delete "portail/deconnexion",  to: "portal/sessions#destroy",      as: :portal_logout
  get    "portail/sejours",      to: "portal/stays#index",           as: :portal_stays
  # Espace artisan en dépôt-vente (epic #359, phase 1) — cloisonné du contexte
  # client : un artisan connecté n'atteint ni les séjours ni le coworking.
  get    "portail/depot-vente",  to: "portal/consignments#show",     as: :portal_consignments
  # Ses produits et ses relevés (epic #359, phase 2). Aucun identifiant
  # d'artisan dans l'URL : tout part de la session de l'artisan connecté.
  scope "portail/depot-vente", module: :portal, as: :portal_consignor do
    resources :products, path: "produits", controller: "consignor_products",
                         only: %i[index new create edit update] do
      patch :toggle_active, on: :member
    end
    get   "releves/:period", to: "consignor_reports#show", as: :report, constraints: { period: /\d{4}-\d{2}/ }
    # Sa feuille à imprimer et ce qui y figure : photo, phrase (phase 3).
    get   "feuille", to: "consignor_sheets#show", as: :sheet
    get   "profil",  to: "consignor_profiles#edit", as: :profile
    # Ses virements reçus à la fondation, lecture seule (phase 4).
    get   "virements", to: "consignor_transfers#index", as: :transfers
    patch "profil",  to: "consignor_profiles#update"
    patch "releves/:period", to: "consignor_reports#update", constraints: { period: /\d{4}-\d{2}/ }
  end

  # Coworking (epic #126, Phase 3) — solde, achat de packs (Stripe Checkout) et
  # réservation/annulation de journées, en self-service.
  get    "portail/coworking",              to: "portal/coworking#index",    as: :portal_coworking
  post   "portail/coworking/achat",        to: "portal/coworking#purchase", as: :portal_coworking_purchase
  post   "portail/coworking/reservations", to: "portal/coworking_reservations#create", as: :portal_coworking_reservations
  delete "portail/coworking/reservations/:id", to: "portal/coworking_reservations#destroy", as: :portal_coworking_reservation

  get "sejour/:token", to: "public/stays#show", as: :public_stay
  # La carte du domaine pour les hôtes (epic #348, phase 4) : la couche Accueil,
  # à la place de la carte papier. Même jeton que la page séjour, sans compte.
  get "sejour/:token/carte", to: "public/maps#show", as: :public_stay_map

  # Décompte sourcier à jeton (issue #160) — sans session, sans Devise : le lien
  # du mail doit s'ouvrir sur le téléphone d'un sourcier qui n'a pas de compte.
  get "decompte/:token", to: "public/statements#show", as: :public_statement
  get "reversement/:token", to: "public/revenue_share_statements#show", as: :public_revenue_share_statement
  # La page à jeton du relevé d'un porteur (epic #244, phase 3) : un porteur n'a
  # pas forcément de compte Claudy, le lien du mail s'ouvre sans session.
  get "releve-activites/:token", to: "public/carrier_statements#show", as: :public_carrier_statement

  # Paiement du solde exigible du séjour (epic #55, Phase 3) — POST scellé par le
  # même jeton que la page client ; crée/rafraîchit le paiement puis part sur
  # Stripe Checkout.
  post "sejour/:token/payer-le-solde", to: "public/stay_balance_payments#create", as: :public_stay_balance_payment
  # Le client signale qu'il a payé par virement (Michael, 2026-10-19) : un email
  # part à la compta, la page affiche « virement signalé ».
  post "sejour/:token/virement-envoye", to: "public/stay_transfer_notices#create", as: :public_stay_transfer_notice

  # Demande de modification de séjour par le client (issue #133) — canal jeton.
  # C'est une DEMANDE : rien n'est appliqué avant validation par l'équipe.
  get  "sejour/:token/modification",       to: "public/stay_change_requests#new",    as: :new_public_stay_change_request
  post "sejour/:token/modification/devis", to: "public/stay_change_requests#quote",  as: :public_stay_change_request_quote
  post "sejour/:token/modification",       to: "public/stay_change_requests#create", as: :public_stay_change_requests

  # Déclaration de dépôt-vente par l'artisan (epic #248, phase 2) — canal jeton,
  # sans connexion. Le jeton EST l'authentification : il est long et non devinable.
  get   "depot-vente/:token", to: "public/consignment_reports#show",   as: :public_consignment_report
  patch "depot-vente/:token", to: "public/consignment_reports#update"

  namespace :public do
    # Épic #81, Phase 9 — demande de réservation publique legacy retirée
    # (new/create). Le funnel natif /reservation est le seul point d'entrée public.
    # On conserve `edit_estimated_arrival`/`update_estimated_arrival` (services aux
    # clients existants) : ce sont des routes membres qui n'ont pas besoin de
    # new/create.
    resources :bookings, only: [] do
      get "edit_estimated_arrival", on: :member
      patch "update_estimated_arrival", on: :member
    end
    resources :payments, param: :uuid do
      member do
        get "pay"
      end
    end
    get "reservation/:token", to: "bookings#show", as: :booking
    get "espaces/:token", to: "space_bookings#show", as: :space_booking
    get "calendrier-hebergements", to: "calendars#lodgings"
    get "calendar-lodgings-modal", to: "calendars#lodgings_modal"
  end

  namespace :webhooks do
    resource :stripe_hooks, only: :create
    # Amazon SES → SNS : rebonds et plaintes des emails envoyés.
    resource :ses_notifications, only: :create
    # Ligne de garde (Twilio) : appel entrant, puis issue de chaque <Dial>.
    post "twilio/voice", to: "twilio_voice#incoming", as: :twilio_voice
    post "twilio/voice/dial_status", to: "twilio_voice#dial_status", as: :twilio_voice_dial_status
  end

  # Private read-only API for AI agents. Authenticated by a static bearer token
  # (ENV["AGENT_API_TOKEN"]). Self-documented: GET /api/v1 lists resources and
  # GET /api/v1/openapi serves the OpenAPI 3 spec.
  namespace :api, defaults: { format: :json } do
    # API PUBLIQUE, sans authentification, lecture seule : ce que le site
    # les4sources.be lit au build (contrat `docs/CLAUDY.md` du site). Rien
    # d'autre que GET n'existe ici — toute écriture passe par l'admin.
    namespace :public do
      namespace :v1 do
        resources :events, only: [:index]
        resources :experiences, only: [:index]
        resources :event_categories, only: [:index]
      end
    end

    namespace :v1 do
      get "/", to: "index#show"
      get "openapi", to: "openapi#show"
      get "availability", to: "availability#index"

      # Reads (index/show) plus edit (PATCH/PUT update) and delete (soft-delete).
      # Create (POST) is intentionally not exposed.
      resources :customers, only: [:index, :show, :update, :destroy]
      resources :stays, only: [:index, :show, :update, :destroy]
      resources :bookings, only: [:index, :show, :update, :destroy]
      resources :space_bookings, only: [:index, :show, :update, :destroy]
      resources :lodgings, only: [:index, :show, :update, :destroy]
      resources :rooms, only: [:index, :show, :update, :destroy]
      resources :spaces, only: [:index, :show, :update, :destroy]
      resources :humans, only: [:index, :show, :update, :destroy]
      resources :cycles, only: [:index, :show, :update, :destroy]
      resources :cycle_actions, only: [:index, :show, :update, :destroy]
      # Pizza Party Tranches de Vie (issue #339) — lecture seule : elles se
      # rattachent et se détachent depuis la fiche séjour, jamais par l'API.
      resources :party_reservations, only: [:index, :show]
      resources :human_roles, only: [:index, :show]
      resources :tasks, only: [:index, :show, :update, :destroy]
      resources :payments, only: [:index, :show, :update, :destroy]

      # Notes du calendrier (#217). POST est exposé — et c'est le point : le
      # calendrier est la vue partagée du Domaine, et ce qui se réserve
      # ailleurs (une pizza party sur la boulangerie) doit pouvoir venir s'y
      # poser tout seul. UPSERT sur `external_ref` : un appelant qui rejoue son
      # appel ne colle pas deux fois le même post-it.
      resources :notes, only: [:index, :show, :create, :update, :destroy]

      # Événements (epic #245) : lecture brouillons compris, POST = upsert sur
      # `slug`, publication sur le site par `published`. Les catégories se lisent
      # et reçoivent leur pôle ; POST crée (upsert sur le slug).
      resources :events, only: [:index, :show, :create, :update, :destroy]
      resources :event_categories, only: [:index, :create, :update]
      # Reconstructions du site : historique (GET) et demande immédiate (POST).
      resources :website_rebuilds, only: [:index, :create]

      # Finances internes (#155-#158). Seul endroit de l'API où POST existe :
      # le catalogue du bar et les fiches papier se remontent depuis des
      # documents papier, et ces données d'exploitation n'ont pas à passer par
      # un script versionné dans un dépôt public.
      resources :catalog_items, only: [:index, :show, :create, :update, :destroy] do
        resources :prices, only: [:index, :create, :update, :destroy], controller: "catalog_prices"
      end
      # Reprise de l'historique (#193) : les comptes des sourciers, leurs
      # écritures et leurs règlements s'écrivent par ici. Les fiches de bar
      # d'avant 2025 portent des ménages partis et des personnes de passage qui
      # n'ont aucun compte dans claudy — sans création, leur consommation est
      # perdue et aucun total mensuel ne se recoupe.
      resources :member_accounts, only: [:index, :show, :create, :update] do
        resources :settlements, only: [:index, :create], controller: "account_settlements"
      end
      resources :account_entries, only: [:index, :show, :create]

      # Référentiel comptable (#196). Le vrai plan comptable vit dans les bilans
      # internes du comptable, pas dans un seed : il entre par ici. L'écriture
      # d'à-nouveau est la SEULE écriture comptable que l'API pose — elle ne
      # dérive d'aucun document métier de claudy, elle vient d'un bilan produit
      # ailleurs. Tout le reste se génère.
      resources :general_accounts, only: [:index, :show, :create, :update]
      resources :third_parties, only: [:index]
      resources :analytic_accounts, only: [:index, :show, :create, :update]
      resources :fiscal_years, only: [:index, :show, :create, :update]
      resources :opening_entries, only: [:index, :create]
      # Trésorerie (#198). Le compte se crée EXPLICITEMENT, jamais depuis
      # l'import : décider qu'un compte bancaire existe, et avec quelle
      # contrepartie générale, n'appartient pas à un import de fichier.
      resources :cash_accounts, only: [:index, :show, :create, :update]
      resources :coda_imports, only: [:index, :show, :create]
      # La caisse en espèces ne produit pas de CODA : ses lignes s'écrivent ici.
      resources :cash_entries, only: [:index, :show, :create]
      resources :paper_sheets, only: [:index, :show, :create, :update] do
        member { post :encode }
      end

      # Configuration du rapprochement assisté (#183, epic #243). Ouvert en
      # écriture parce qu'un agent doit pouvoir poser lui-même ses règles ; PAS
      # l'acceptation des suggestions, qui comptabilise et reste devant un
      # humain. Une règle propose, elle ne décide jamais.
      resources :allocation_rules, only: [:index, :show, :create, :update, :destroy]
      resources :cash_motifs, only: [:index, :show, :create, :update]
      # Échéancier comptable. POST sur les obligations est un UPSERT (titre +
      # entité) qui génère les échéances ; une échéance ne se crée jamais, elle
      # se met à jour — c'est par là que l'historique Notion est repris.
      resources :compliance_obligations, only: [:index, :show, :create, :update]
      resources :compliance_deadlines, only: [:index, :show, :update]

      # Carte du domaine et plantes nourricières (epic #348, phase 8). POST est
      # ouvert : les ~95 plantes vivent dans une base Notion et entrent par un
      # import agent. Espèces, variétés et plantes (sur `notion_url`) sont des
      # UPSERT — un import rejoué ne double rien.
      resources :plant_species, only: [:index, :show, :create, :update]
      # Les fiches des plantes bio-indicatrices : POST est un UPSERT sur le nom
      # latin, une analyse rejouée complète la fiche au lieu de la doubler.
      resources :bioindicator_species, only: [:index, :show, :create, :update]
      resources :plant_varieties, only: [:index, :show, :create]
      # `map_notes` / `map_tasks` : les notes et tâches de la CARTE, distinctes
      # des post-it du calendrier (`notes`) et des tâches du collectif (`tasks`).
      resources :plants, only: [:index, :show, :create, :update, :destroy] do
        resources :notes, only: [:create], controller: "map_notes"
        resources :photos, only: [:create, :destroy], controller: "map_photos"
      end
      resources :map_features, only: [:index, :show, :create, :update, :destroy] do
        resources :notes, only: [:create], controller: "map_notes"
        resources :photos, only: [:create, :destroy], controller: "map_photos"
      end
      resources :map_notes, only: [:update, :destroy]
      resources :map_tasks, only: [:index, :show, :create, :update, :destroy]
    end
  end

  # Serveur MCP (Michael, 2026-10-05) : Claude branché sur Claudy comme
  # connecteur claude.ai. `/mcp` parle JSON-RPC ; le reste est le serveur OAuth
  # qui l'authentifie (découverte, enregistrement du client, consentement,
  # jetons). Voir `app/services/mcp/server.rb`.
  scope module: :mcp do
    post "mcp", to: "server#handle", as: :mcp
    match "mcp", to: "server#unsupported", via: %i[get delete]
    get ".well-known/oauth-protected-resource(/*resource)", to: "oauth#protected_resource", format: false
    get ".well-known/oauth-authorization-server(/*issuer)", to: "oauth#authorization_server", format: false
    get ".well-known/openid-configuration", to: "oauth#authorization_server"
    post "oauth/register", to: "oauth#register", as: :mcp_oauth_register
    post "oauth/token", to: "oauth#token", as: :mcp_oauth_token
    get "oauth/authorize", to: "authorizations#new", as: :mcp_authorization
    post "oauth/authorize", to: "authorizations#create"
  end

  # Defines the root path route ("/")
  root "pages#calendar"
end
