# Fichiers de transit laissés par la reprise du Drive dans Documents
# (Michael, 2026-12-30). Les documents sont arrivés par paquets chiffrés
# (`b0.bin`, `b1.bin`…, `transit-test.bin`), dépliés ensuite dans leurs
# dossiers : les paquets eux-mêmes ne sont rattachés à rien et occupent le
# disque pour rien (environ 540 Mo).
#
# On ne vise QUE ces noms-là, du type binaire brut, sans aucun rattachement :
# ni un document de la section, ni une image du Guide ou un envoi en cours.
# Dry-run par défaut ; APPLY=1 pour supprimer. Relançable sans risque.
namespace :documents do
  desc "Supprime les paquets de transit de la reprise du Drive (dry-run par défaut, APPLY=1)"
  task purge_transit: :environment do
    apply = ENV["APPLY"] == "1"
    blobs = ActiveStorage::Blob.unattached
      .where(content_type: "application/octet-stream")
      .where("filename ~ ?", '\A(b[0-9]{1,2}|transit-test)\.bin\Z')
      .order(:id).to_a

    puts "=== documents:purge_transit (#{apply ? "RÉEL" : "DRY-RUN"}) ==="
    blobs.each do |blob|
      puts "#{blob.filename} : #{(blob.byte_size / 1_000_000.0).round(1)} Mo"
      blob.purge if apply
    end
    total = (blobs.sum(&:byte_size) / 1_000_000.0).round
    puts "#{blobs.size} fichier(s), #{total} Mo #{apply ? "supprimés" : "à supprimer (APPLY=1)"}"
  end
end

# Relie les anciennes factures du Drive, rangées dans Documents, à leur écriture
# reprise de Winbooks (Michael, 2026-12-30) : voir `Documents::InvoiceArchive`.
# Dry-run par défaut ; APPLY=1 pour relier. Relançable sans risque.
namespace :documents do
  desc "Relie les factures d'avant Claudy à leur écriture (dry-run par défaut, APPLY=1)"
  task link_invoices: :environment do
    apply = ENV["APPLY"] == "1"
    result = Documents::InvoiceArchive.new.call(apply: apply)

    puts "=== documents:link_invoices (#{apply ? "RÉEL" : "DRY-RUN"}) ==="
    result.skipped.each { |line| puts "laissée : #{line}" }
    puts "#{result.linked.size} facture(s) #{apply ? "reliées" : "à relier (APPLY=1)"}, " \
         "#{result.already} déjà reliée(s), #{result.skipped.size} laissée(s)"
  end
end
