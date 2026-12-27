require "rails_helper"
require Rails.root.join("spec/support/map_sheet_helpers")

# Epic #348, phase 11 — les commentaires en fil sur la carte : création
# atomique du point et de son premier message, réponse inline, résolution,
# suppression de ses propres messages, notifications.
RSpec.describe "Carte du domaine — commentaires en fil (epic #348, phase 11)", type: :request do
  include Devise::Test::IntegrationHelpers
  include MapSheetHelpers
  include ActiveSupport::Testing::TimeHelpers

  let(:alice) { User.create!(email: "alice-fil@les4sources.be", password: "password123") }
  let(:bob) { User.create!(email: "bob-fil@les4sources.be", password: "password123") }
  let(:carol) { User.create!(email: "carol-fil@les4sources.be", password: "password123") }
  let(:layer) { MapLayer.for_kind(:comments) }
  let(:point) do
    layer.map_features.create!(feature_kind: "comment", created_by: alice,
                               geometry: { "type" => "Point", "coordinates" => [4.9078, 50.3414] })
  end
  let(:root) { point.map_comments.create!(author: alice, body: "La clôture est cassée ici") }

  def with_base_layer
    MapBaseLayer.create!(key: "test-layer", name: "Couche de test", min_zoom: 12, max_zoom: 20,
                         bounds: { "south" => 50.339, "west" => 4.903, "north" => 50.343, "east" => 4.912 })
  end

  it "exige une session Devise" do
    post map_comments_path, headers: sheet_format, params: { lat: 50.34, lng: 4.9, map_comment: { body: "Coucou" } }
    expect(MapFeature.where(feature_kind: "comment").count).to eq(0)
    expect(MapComment.count).to eq(0)
  end

  context "connecté" do
    before { sign_in bob }

    it "crée la couche Commentaires en ouvrant la carte" do
      with_base_layer
      expect { get map_path }.to change { MapLayer.where(kind: "comments").count }.from(0).to(1)
      expect(inertia.props[:map]["layers"].pluck("kind")).to include("comments")
      expect(inertia.props[:map]["urls"]["newComment"]).to eq(new_map_comment_path)
    end

    it "sert la fiche d'un point pas encore créé, sans rien créer" do
      expect do
        sheet_at(new_map_comment_path(lat: 50.3412, lng: 4.9071))
      end.not_to change(MapFeature, :count)

      expect(sheet).to include("kind" => "commentNew", "canEdit" => true, "url" => map_comments_path,
                               "point" => { "lat" => 50.3412, "lng" => 4.9071 })
    end

    describe "POST /map/comments (création atomique)" do
      it "crée le point et son premier message ensemble, et rend le fil" do
        expect do
          post map_comments_path, headers: sheet_format,
                                  params: { lat: "50.3412", lng: "4.9071", map_comment: { body: "Ici, un nid de frelons\nÀ surveiller" } }
        end.to change(MapFeature, :count).by(1).and change(MapComment, :count).by(1)

        feature = MapFeature.order(:id).last
        expect(feature).to have_attributes(feature_kind: "comment", map_layer_id: layer.id, created_by_id: bob.id)
        expect(feature.geometry).to eq("type" => "Point", "coordinates" => [4.9071, 50.3412])
        comment = feature.map_comments.sole
        expect(comment).to have_attributes(author_id: bob.id, parent_id: nil, body: "Ici, un nid de frelons\nÀ surveiller")

        expect(sheet).to include("kind" => "comment", "id" => feature.id)
        expect(sheet["messages"].sole["body"]).to eq("Ici, un nid de frelons\nÀ surveiller")
        expect(sheet_event).to eq("type" => "saved", "id" => feature.id, "layerId" => layer.id.to_s)
      end

      it "ne crée rien sans premier message" do
        expect do
          post map_comments_path, headers: sheet_format, params: { lat: "50.3412", lng: "4.9071", map_comment: { body: "  " } }
        end.not_to change(MapFeature, :count)
        expect(response).to have_http_status(:unprocessable_content)
        expect(sheet_errors).to eq("Écris un premier message.")
      end

      it "ne crée rien sans position lisible" do
        expect do
          post map_comments_path, headers: sheet_format, params: { lat: "nord", lng: "4.9", map_comment: { body: "Perdu" } }
        end.not_to change(MapComment, :count)
        expect(response).to have_http_status(:unprocessable_content)
      end
    end

    it "ouvre le fil d'un point au clic, dans l'ordre, avec date relative et exacte" do
      travel_to(Time.zone.local(2026, 9, 27, 14, 0)) do
        root.update_column(:created_at, 2.hours.ago)
        root.reply!(author: bob, body: "Je passe demain")

        messages = sheet_at(map_feature_path(point))["messages"]

        expect(messages.pluck("body")).to eq(["La clôture est cassée ici", "Je passe demain"])
        expect(messages.first).to include("ago" => "il y a 2 h", "at" => "27 septembre 2026 à 12h00", "root" => true)
        # Bob ne peut supprimer que son propre message.
        expect(messages.pluck("removeUrl")).to eq([nil, map_comment_path(MapComment.last)])
        expect(sheet).to include("resolved" => nil)
        expect(sheet["urls"]["toggle"]).to eq(resolve_map_comment_path(root))
      end
    end

    describe "réponse" do
      it "ajoute le message au fil et prévient les participants sauf l'auteur" do
        carol_reply = root.reply!(author: carol, body: "Vu aussi")
        Notification.delete_all

        expect do
          post reply_map_comment_path(carol_reply), headers: sheet_format, params: { map_comment: { body: "J'y vais" } }
        end.to change(MapComment, :count).by(1)

        reply = MapComment.order(:id).last
        expect(reply).to have_attributes(parent_id: root.id, author_id: bob.id, map_feature_id: point.id)
        expect(sheet["messages"].pluck("body")).to eq(["La clôture est cassée ici", "Vu aussi", "J'y vais"])
        expect(sheet_event).to eq("type" => "comments")

        notifications = Notification.where(kind: "map_comment")
        expect(notifications.map(&:recipient)).to contain_exactly(alice, carol)
        expect(notifications.map(&:url).uniq).to eq(["/map?feature=#{point.id}"])
        expect(notifications.map(&:actor).uniq).to eq([bob])
      end

      it "refuse une réponse vide sans rien créer" do
        root
        expect do
          post reply_map_comment_path(root), headers: sheet_format, params: { map_comment: { body: "" } }
        end.not_to change(MapComment, :count)
        expect(response).to have_http_status(:unprocessable_content)
        expect(Notification.where(kind: "map_comment")).to be_empty
      end
    end

    describe "résolution" do
      it "résout le fil, prévient l'auteur de la racine, puis le rouvre" do
        post resolve_map_comment_path(root), headers: sheet_format

        expect(root.reload.resolved_at).to be_present
        expect(sheet["resolved"]).to start_with("Résolu le ")
        expect(sheet["urls"]["toggle"]).to eq(reopen_map_comment_path(root))
        expect(sheet_event).to include("type" => "saved", "id" => point.id)
        notification = Notification.find_by!(kind: "map_comment_resolved")
        expect(notification).to have_attributes(recipient_id: alice.id, actor_id: bob.id, url: "/map?feature=#{point.id}")

        post reopen_map_comment_path(root), headers: sheet_format
        expect(root.reload.resolved_at).to be_nil
        expect(sheet["resolved"]).to be_nil
      end

      it "ne prévient personne quand l'auteur résout son propre fil" do
        sign_in alice
        post resolve_map_comment_path(root), headers: sheet_format
        expect(root.reload.resolved_at).to be_present
        expect(Notification.where(kind: "map_comment_resolved")).to be_empty
      end
    end

    describe "suppression" do
      it "supprime sa propre réponse (soft-delete) et la retire du fil" do
        reply = root.reply!(author: bob, body: "Oups")
        delete map_comment_path(reply), headers: sheet_format

        expect(sheet["messages"].pluck("id")).to eq([root.id])
        expect(sheet_event).to eq("type" => "comments")
        expect(MapComment.exists?(reply.id)).to be(false)
        expect(MapComment.with_deleted { MapComment.exists?(reply.id) }).to be(true)
        expect(MapFeature.exists?(point.id)).to be(true)
      end

      it "refuse de supprimer le message d'autrui (403)" do
        delete map_comment_path(root), headers: sheet_format
        expect(response).to have_http_status(:forbidden)
        expect(MapComment.exists?(root.id)).to be(true)
      end

      it "répond 404 pour un message déjà supprimé" do
        reply = root.reply!(author: bob, body: "Oups")
        reply.remove!
        expect { delete map_comment_path(reply), headers: sheet_format }.to raise_error(ActiveRecord::RecordNotFound)
      end

      it "supprimer la racine efface le fil et le point, et le dit à la carte" do
        sign_in alice
        root.reply!(author: bob, body: "Je passe demain")

        delete map_comment_path(root), headers: sheet_format

        expect(MapComment.where(map_feature_id: point.id)).to be_empty
        expect(MapFeature.exists?(point.id)).to be(false)
        expect(sheet).to be_nil
        expect(sheet_event).to eq("type" => "deleted", "id" => point.id, "layerId" => layer.id.to_s)
      end
    end

    it "donne à la couche la bulle de chaque point : messages et état résolu" do
      root.reply!(author: bob, body: "Je passe demain")
      root.resolve!(by: bob)

      get map_features_path(layer_id: layer.id), headers: { "Accept" => "application/json" }

      props = response.parsed_body["features"].sole["properties"]
      expect(props).to include("feature_kind" => "comment", "comments_count" => 2, "resolved" => true)
    end

    it "ouvre /map?feature=<id> sur un point de commentaire" do
      with_base_layer
      get map_path(feature: root.map_feature_id)
      expect(inertia.props[:map]["focusFeature"]).to eq(point.id)
    end
  end
end
