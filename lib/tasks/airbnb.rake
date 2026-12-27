namespace :airbnb do
  desc "Relit les calendriers Airbnb des hébergements (toutes les 30 minutes, cron Hatchbox)"
  task sync: :environment do
    puts "Airbnb : #{SyncAirbnbJob.perform_now} hébergement(s) relu(s)."
    Lodging.on_airbnb.where.not(airbnb_sync_error: nil).order(:name).each do |lodging|
      puts "  ⚠ #{lodging.name} : #{lodging.airbnb_sync_error}"
    end
  end
end
