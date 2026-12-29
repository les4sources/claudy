require "rails_helper"

# Issue #124 — les tarifs viennent de la base d'abord, des constantes en repli.
RSpec.describe "Tarifs paramétrés (Pricing::Rates)" do
  # Draft composite : hébergement + camping + van + salle + repas + terrasse +
  # pizza party + chien. Il touche TOUTES les familles de tarifs paramétrées.
  def composite_draft
    lodging = Lodging.find_by(name: "La Hulotte") ||
              Lodging.create!(name: "La Hulotte", price_night_cents: 48_500)

    Reservations::Draft.new(
      lodging_id: lodging.id,
      arrival_date: Date.new(2026, 9, 7),   # lundi → tarifs semaine
      departure_date: Date.new(2026, 9, 10),
      dogs_count: 1,
      campings: [{ kind: "tente", people: 3, nights: 2 }],
      vans: [{ nights: 2 }],
      halls: [{ kind: "grande_salle", date: "2026-09-08", period: "journee" }],
      meals: [{ kind: "buffet_vege", people: 4 }],
      terrasses: [{ date: "2026-09-09", people: 5 }],
      pizza_parties: [{ people: 6 }]
    )
  end

  before { Pricing::Rates.reset! }

  describe "invariance après le seed" do
    it "produit exactement le même devis avant et après rates:seed_from_catalog" do
      before_quote = PricingModel.quote(composite_draft)

      Rates::SeedFromCatalog.new.run

      after_quote = PricingModel.quote(composite_draft)

      expect(after_quote.total_cents).to eq(before_quote.total_cents)
      expect(after_quote.deposit_cents).to eq(before_quote.deposit_cents)
      expect(after_quote.breakdown).to eq(before_quote.breakdown)
    end

    it "est idempotent : rejouer le seed ne crée aucun doublon" do
      Rates::SeedFromCatalog.new.run
      expect { Rates::SeedFromCatalog.new.run }.not_to change(Rate, :count)
    end

    it "matérialise toutes les familles de tarifs du catalogue" do
      Rates::SeedFromCatalog.new.run

      %w[
        lodging.la_hulotte.weeknight
        lodging.la_hulotte.package_4_nights
        lodging.la_cheveche.weekend_2_nights
        lodging.tiny_house.first_night
        hall.grande_salle.journee
        hall_weekend.grande_salle.journee
        hall.deux_salles.journee
        camping.tente_per_person_night
        van.per_night
        terrace.per_person_day
        hamac.simple
        meal.petit_dejeuner.per_person
        meal.repas.per_person
        meal.trio.per_person
        meal.buffet_vege.per_person
        meal.buffet_viande.per_person
        meal.apero.per_person
        coworking.pack_1
        dog.supplement
        deposit.default_rate
      ].each do |key|
        expect(Rate.find_by(key: key)).to be_present, "clé manquante : #{key}"
      end

      expect(Rate.find_by(key: "deposit.default_rate").unit).to eq("percent")
    end

    it "ne réécrit pas un montant édité par l'équipe" do
      Rates::SeedFromCatalog.new.run
      Rate.find_by(key: "van.per_night").update!(amount_cents: 2_500)

      Rates::SeedFromCatalog.new.run

      expect(Rate.find_by(key: "van.per_night").amount_cents).to eq(2_500)
    end
  end

  describe "un tarif modifié en base change le devis" do
    before { Rates::SeedFromCatalog.new.run }

    it "van : +10 €/nuit se répercute sur le total" do
      base = PricingModel.quote(composite_draft).total_cents

      Rate.find_by(key: "van.per_night").update!(amount_cents: 2_500)
      Pricing::Rates.reset!

      # 2 nuits × (25 − 15) € = +20 €
      expect(PricingModel.quote(composite_draft).total_cents).to eq(base + 2_000)
    end

    # Depuis l'epic #260, le gîte se tarifie par BRIQUES du site : c'est la
    # « nuit en semaine » qui est paramétrée, plus la « première nuit ».
    it "hébergement : la nuit en semaine paramétrée est utilisée" do
      base = PricingModel.quote(composite_draft).total_cents

      Rate.find_by(key: "lodging.la_hulotte.weeknight").update!(amount_cents: 41_000)
      Pricing::Rates.reset!

      # 3 nuits semaine (lundi → jeudi) × (410 − 400) € = +30 €
      expect(PricingModel.quote(composite_draft).total_cents).to eq(base + 3_000)
    end

    it "salle : le tarif journée paramétré est utilisé" do
      base = PricingModel.quote(composite_draft).total_cents

      Rate.find_by(key: "hall.grande_salle.journee").update!(amount_cents: 30_000)
      Pricing::Rates.reset!

      expect(PricingModel.quote(composite_draft).total_cents).to eq(base + 1_000)
    end

    it "taux d'acompte : 30 % paramétré s'applique au devis" do
      Rate.find_by(key: "deposit.default_rate").update!(amount_cents: 30)
      Pricing::Rates.reset!

      quote = PricingModel.quote(composite_draft)
      expect(quote.deposit_rate).to eq(0.3)
      expect(quote.deposit_cents)
        .to eq(((quote.total_cents - quote.experiences_cents) * 0.3).round)
    end

    it "chien / camping / repas / terrasse suivent aussi la base" do
      base = PricingModel.quote(composite_draft).total_cents

      Rate.find_by(key: "dog.supplement").update!(amount_cents: 6_000)
      Rate.find_by(key: "camping.tente_per_person_night").update!(amount_cents: 850)
      Rate.find_by(key: "meal.buffet_vege.per_person").update!(amount_cents: 1_300)
      Rate.find_by(key: "terrace.per_person_day").update!(amount_cents: 350)
      Pricing::Rates.reset!

      delta = 1_000 +                # chien +10 €
              (100 * 3 * 2) +        # camping +1 €/pers/nuit × 3 pers × 2 nuits
              (100 * 4) +            # buffet +1 €/pers × 4
              (100 * 5)              # terrasse +1 €/pers × 5
      expect(PricingModel.quote(composite_draft).total_cents).to eq(base + delta)
    end
  end

  describe "cache par requête" do
    it "ne fait qu'un seul chargement des tarifs pour un devis composite" do
      Rates::SeedFromCatalog.new.run
      Pricing::Rates.reset!

      allow(Pricing::Rates).to receive(:load_lookup).and_call_original
      PricingModel.quote(composite_draft)

      expect(Pricing::Rates).to have_received(:load_lookup).once
    end
  end

  # Issue #156 — la dimension temporelle s'ajoute SANS rien changer aux lectures
  # existantes. C'est la contrainte non négociable : ces clés servent le devis
  # public en production.
  describe "lecture datée (issue #156)" do
    before { Rates::SeedFromCatalog.new.run }

    describe "non-régression" do
      it "ne change aucun montant courant après le backfill des versions" do
        before_amounts = Rate.pluck(:key, :amount_cents).to_h
        before_lookup = before_amounts.keys.index_with { |key| Pricing::Rates.cents(key) }

        Rates::BackfillVersions.new(dry_run: false).run

        expect(Rate.pluck(:key, :amount_cents).to_h).to eq(before_amounts)
        expect(before_lookup.keys.index_with { |key| Pricing::Rates.cents(key) }).to eq(before_lookup)
      end

      it "produit le même devis composite avant et après le backfill" do
        before_quote = PricingModel.quote(composite_draft)

        Rates::BackfillVersions.new(dry_run: false).run

        after_quote = PricingModel.quote(composite_draft)
        expect(after_quote.total_cents).to eq(before_quote.total_cents)
        expect(after_quote.breakdown).to eq(before_quote.breakdown)
      end

      it "ne touche pas au chemin sans `on:` : toujours un seul chargement" do
        Rates::BackfillVersions.new(dry_run: false).run
        Pricing::Rates.reset!

        allow(Pricing::Rates).to receive(:load_lookup).and_call_original
        PricingModel.quote(composite_draft)

        expect(Pricing::Rates).to have_received(:load_lookup).once
      end
    end

    describe "cents(key, on:)" do
      let(:van) { Rate.find_by(key: "van.per_night") }

      before do
        van.rate_versions.create!(amount_cents: 1_200, active_from: Date.new(2023, 1, 1),
                                  active_until: Date.new(2023, 12, 31))
        van.rate_versions.create!(amount_cents: 1_500, active_from: Date.new(2024, 1, 1))
        Pricing::Rates.reset!
      end

      it "renvoie le montant de la version qui couvre la date" do
        expect(Pricing::Rates.cents("van.per_night", on: Date.new(2023, 6, 1))).to eq(1_200)
        expect(Pricing::Rates.cents("van.per_night", on: Date.new(2025, 6, 1))).to eq(1_500)
      end

      it "renvoie nil avant la première version" do
        expect(Pricing::Rates.cents("van.per_night", on: Date.new(2022, 12, 31))).to be_nil
      end

      it "renvoie nil pour une clé dont aucune version ne couvre la date" do
        closed = Rate.create!(key: "pot.swing_share", amount_cents: 500)
        closed.rate_versions.create!(amount_cents: 500, active_from: Date.new(2023, 1, 1),
                                     active_until: Date.new(2027, 4, 30))
        Pricing::Rates.reset!

        expect(Pricing::Rates.cents("pot.swing_share", on: Date.new(2027, 4, 30))).to eq(500)
        expect(Pricing::Rates.cents("pot.swing_share", on: Date.new(2027, 5, 1))).to be_nil
      end

      it "ne fait qu'un chargement par date, même sur plusieurs clés" do
        allow(Pricing::Rates).to receive(:load_dated_lookup).and_call_original

        Pricing::Rates.cents("van.per_night", on: Date.new(2023, 6, 1))
        Pricing::Rates.cents("dog.supplement", on: Date.new(2023, 6, 1))

        expect(Pricing::Rates).to have_received(:load_dated_lookup).once
      end
    end
  end
end
