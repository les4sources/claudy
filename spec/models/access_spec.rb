require "rails_helper"

# Rôles d'accès (2026-10-09) : ce que chaque rôle ouvre, et comment plusieurs
# rôles s'additionnent.
RSpec.describe Access do
  describe ".level" do
    it "donne tout au Sourcier, y compris ce qui n'est attribué à aucun rôle, sauf la Comptabilité" do
      expect(described_class.level(%w[sourcier], :full)).to eq(:write)
      expect(described_class.level(%w[sourcier], :accounting)).to be_nil
      expect(described_class.level(%w[sourcier], :situation)).to eq(:write)
    end

    # Michael, 2026-11-12 : la Comptabilité aux seuls Administratifs, la
    # Situation financière aux seuls Sourciers. Les deux rôles se cumulent.
    it "réserve la Comptabilité à l'Administratif et la Situation financière au Sourcier" do
      (Access::ROLE_NAMES - %w[administratif]).each do |role|
        expect(described_class.level([role], :accounting)).to be_nil
      end
      (Access::ROLE_NAMES - %w[sourcier]).each do |role|
        expect(described_class.level([role], :situation)).to be_nil
      end
      expect(described_class.level(%w[sourcier administratif], :accounting)).to eq(:write)
      expect(described_class.level(%w[sourcier administratif], :situation)).to eq(:write)
    end

    it "ouvre le calendrier et la carte en lecture seule au Kid, et rien d'autre" do
      expect(described_class.level(%w[kid], :calendar)).to eq(:read)
      expect(described_class.level(%w[kid], :map)).to eq(:read)
      expect(described_class.level(%w[kid], :events)).to be_nil
      expect(described_class.level(%w[kid], :full)).to be_nil
    end

    it "ouvre les événements et activités à la Communication" do
      expect(described_class.level(%w[communication], :events)).to eq(:write)
      expect(described_class.level(%w[communication], :accounting)).to be_nil
    end

    it "ouvre comptes et comptabilité à l'Administratif" do
      expect(described_class.level(%w[administratif], :accounting)).to eq(:write)
      expect(described_class.level(%w[administratif], :accounts)).to eq(:write)
      expect(described_class.level(%w[administratif], :situation)).to be_nil
      expect(described_class.level(%w[administratif], :map)).to be_nil
    end

    it "ouvre les Documents aux Sourciers et à l'Administratif, à personne d'autre" do
      expect(described_class.level(%w[sourcier], :documents)).to eq(:write)
      expect(described_class.level(%w[administratif], :documents)).to eq(:write)
      (Access::ROLE_NAMES - %w[sourcier administratif]).each do |role|
        expect(described_class.level([role], :documents)).to be_nil
      end
    end

    it "additionne les droits de plusieurs rôles, en gardant le plus fort" do
      roles = %w[kid communication]
      expect(described_class.level(roles, :map)).to eq(:read)
      expect(described_class.level(roles, :events)).to eq(:write)
      expect(described_class.level(roles, :calendar)).to eq(:read)
    end

    it "ouvre l'espace personnel à tout compte qui a un rôle, pas à un compte sans rôle" do
      expect(described_class.level(%w[kid], :everyone)).to eq(:write)
      expect(described_class.level([], :everyone)).to be_nil
      expect(described_class.level([], :calendar)).to be_nil
    end

    it "n'ouvre que le Guide à l'Ânier·ère, en lecture, tant que sa section n'existe pas" do
      %i[calendar events accounts accounting map full].each do |section|
        expect(described_class.level(%w[anier], section)).to be_nil
      end
      expect(described_class.level(%w[anier], :guide)).to eq(:read)
      expect(described_class.level(%w[anier kid], :everyone)).to eq(:write)
      expect(described_class.level(%w[anier kid], :map)).to eq(:read)
    end

    # Une personne externe (Michael, 2026-12-30) : la compta de la SSI, en
    # lecture, sans l'espace personnel, le Guide ni la messagerie.
    it "n'ouvre que la comptabilité de la SSI, en lecture, au rôle Compta SSI" do
      expect(described_class.level(%w[compta_ssi], :entity_accounting)).to eq(:read)
      (Access::SECTIONS.keys + %i[everyone full] - %i[entity_accounting]).each do |section|
        expect(described_class.level(%w[compta_ssi], section)).to be_nil, section.to_s
      end
      expect(described_class.level(%w[sourcier administratif], :entity_accounting)).to be_nil
      expect(described_class.entity_forms(%w[kid compta_ssi])).to eq(%w[simple_company])
    end

    it "ouvre le Guide en lecture à tous les rôles de la maison, en écriture aux Sourciers" do
      (Access::TEAM_ROLES - %w[sourcier]).each do |role|
        expect(described_class.level([role], :guide)).to eq(:read)
      end
      expect(described_class.level(%w[sourcier], :guide)).to eq(:write)
    end

    it "ignore un rôle inconnu" do
      expect(described_class.level(%w[pirate], :full)).to be_nil
    end
  end

  describe "User" do
    it "refuse un rôle inconnu" do
      user = User.new(email: "x@example.com", password: "password123", access_roles: %w[pirate])
      expect(user).not_to be_valid
      expect(user.errors[:access_roles]).to be_present
    end

    it "nettoie les cases vides et les doublons du formulaire" do
      user = User.create!(email: "y@example.com", password: "password123", access_roles: ["", "kid", "kid"])
      expect(user.access_roles).to eq(%w[kid])
    end

    it "naît sans rôle hors des specs (défaut de la base)" do
      expect(User.column_defaults["access_roles"]).to eq([])
    end

    it "retrouve les comptes d'un rôle" do
      kid = User.create!(email: "kid@example.com", password: "password123", access_roles: %w[kid])
      User.create!(email: "com@example.com", password: "password123", access_roles: %w[communication])
      expect(User.with_access_role("kid")).to contain_exactly(kid)
    end
  end
end
