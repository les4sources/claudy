# This file is copied to spec/ when you run 'rails generate rspec:install'
require 'spec_helper'
# Ruby 3.4 : ostruct n'est plus auto-chargé ; neuf fichiers de specs stubbent avec OpenStruct.
require 'ostruct'
ENV['RAILS_ENV'] ||= 'test'
require_relative '../config/environment'
# Prevent database truncation if the environment is production
abort("The Rails environment is running in production mode!") if Rails.env.production?
require 'rspec/rails'
require 'view_component/test_helpers'
require 'capybara/rspec'
# Écrans React (Inertia) : `inertia`, `have_props`… dans les request specs.
require 'inertia_rails/rspec'
# Appels sortants coupés par défaut (issue #339) : une spec qui sort vraiment sur
# le réseau n'est pas une spec — elle est lente, dépendante d'un tiers, et verte
# ou rouge pour de mauvaises raisons. `allow_localhost` laisse passer ce qui
# parle à l'app elle-même (Capybara, build Vite).
require 'webmock/rspec'
WebMock.disable_net_connect!(allow_localhost: true)

# Vite : les specs lisent les assets construits (`bin/vite build`), jamais un
# serveur de dev. Hors CI pourtant, vite_ruby sonde localhost:3037 avant CHAQUE
# entrée du manifest, rechargé à chaque requête (`autoBuild`) : 2 à 3 s de plus
# par page rendue (mesuré le 2026-10-13). En CI la sonde est déjà coupée
# (`ENV["CI"]`) ; on la coupe partout pour que le local aille aussi vite.
ViteRuby.instance.define_singleton_method(:dev_server_running?) { false }
# Add additional requires below this line. Rails is not loaded until this point!

# Requires supporting ruby files with custom matchers and macros, etc, in
# spec/support/ and its subdirectories. Files matching `spec/**/*_spec.rb` are
# run as spec files by default. This means that files in spec/support that end
# in _spec.rb will both be required and run as specs, causing the specs to be
# run twice. It is recommended that you do not name files matching this glob to
# end with _spec.rb. You can configure this pattern with the --pattern
# option on the command line or in ~/.rspec, .rspec or `.rspec-local`.
#
# The following line is provided for convenience purposes. It has the downside
# of increasing the boot-up time by auto-requiring all files in the support
# directory. Alternatively, in the individual `*_spec.rb` files, manually
# require only the support files necessary.
#
# Dir[Rails.root.join('spec', 'support', '**', '*.rb')].sort.each { |f| require f }
require Rails.root.join('spec', 'support', 'tranches_de_vie_helpers')
require Rails.root.join('spec', 'support', 'default_access_roles')
require Rails.root.join('spec', 'support', 'agenda_ribbons')
require Rails.root.join('spec', 'support', 'shell_helpers')
require Rails.root.join('spec', 'support', 'chat_helpers')
require Rails.root.join('spec', 'support', 'fixed_year')

# Checks for pending migrations and applies them before tests are run.
# If you are not using ActiveRecord, you can remove these lines.
begin
  ActiveRecord::Migration.maintain_test_schema!
rescue ActiveRecord::PendingMigrationError => e
  abort e.to_s.strip
end
RSpec.configure do |config|
  # La suite tourne sous queue_adapter :inline (cf. config/environments/test.rb) :
  # les jobs s'exécutent dans le thread du test. Les specs qui assertent des
  # ENQUEUES (have_enqueued_mail / have_enqueued_job) ont besoin de l'adaptateur
  # :test — ils le déclarent via le tag `queue_adapter: :test` sur leur describe.
  # Depuis Rails 7.2, les tests respectent VRAIMENT l'adaptateur configuré (le
  # shim qui forçait TestAdapter a disparu) — d'où ce mécanisme explicite.
  config.around(:example, queue_adapter: :test) do |example|
    previous = ActiveJob::Base.queue_adapter
    ActiveJob::Base.queue_adapter = :test
    example.run
  ensure
    ActiveJob::Base.queue_adapter = previous
  end

  # Remove this line if you're not using ActiveRecord or ActiveRecord fixtures
  config.fixture_paths = ["#{::Rails.root}/spec/fixtures"]

  # If you're not using ActiveRecord, or you'd prefer not to run each of your
  # examples within a transaction, remove the following line or assign false
  # instead of true.
  config.use_transactional_fixtures = true

  # `Pricing::Rates` mémoïse ses lectures dans `ActiveSupport::CurrentAttributes`,
  # que Rails remet à zéro à chaque requête et à chaque job — mais pas entre deux
  # exemples RSpec. Sans ce reset, les tarifs seedés par un exemple fuient dans
  # le suivant, et comme la suite tourne en ordre ALÉATOIRE (`config.order =
  # :random`), l'échec ne se reproduit pas d'une fois sur l'autre. Ça a mordu en
  # écrivant #157 ; on le règle ici plutôt que dans chaque fichier.
  config.before { Pricing::Rates.reset! }

  # Specs de composants (`type: :component`, epic #242) : `render_inline` et les
  # matchers Capybara sur le fragment rendu. Le type est déduit du chemin, comme
  # pour les specs de requête.
  config.include ViewComponent::TestHelpers, type: :component
  config.include Capybara::RSpecMatchers, type: :component
  config.define_derived_metadata(file_path: %r{/spec/components/}) do |metadata|
    metadata[:type] ||= :component
  end

  # You can uncomment this line to turn off ActiveRecord support entirely.
  # config.use_active_record = false

  # RSpec Rails can automatically mix in different behaviours to your tests
  # based on their file location, for example enabling you to call `get` and
  # `post` in specs under `spec/controllers`.
  #
  # You can disable this behaviour by removing the line below, and instead
  # explicitly tag your specs with their type, e.g.:
  #
  #     RSpec.describe UsersController, type: :controller do
  #       # ...
  #     end
  #
  # The different available types are documented in the features, such as in
  # https://relishapp.com/rspec/rspec-rails/docs
  config.infer_spec_type_from_file_location!

  # `sign_in` dans les specs request des pages authentifiées (issue #10).
  config.include Devise::Test::IntegrationHelpers, type: :request

  # Filter lines from Rails gems in backtraces.
  config.filter_rails_from_backtrace!
  # arbitrary gems may also be filtered via:
  # config.filter_gems_from_backtrace("gem name")
end
