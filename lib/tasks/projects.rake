namespace :projects do
  desc "Rappelle dans la cloche les projets sans nouvelles depuis trois semaines (tâche quotidienne)"
  task nudge: :environment do
    projects = Projects::Nudge.new.run!
    puts "#{projects.size} projet(s) rappelé(s)#{" : #{projects.map(&:name).join(', ')}" if projects.any?}"
  end
end
