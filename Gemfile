source "https://rubygems.org"
git_source(:github) { |repo| "https://github.com/#{repo}.git" }

ruby "3.4.13"

# Bundle edge Rails instead: gem "rails", github: "rails/rails", branch: "main"
gem "rails", "~> 8.1.0"


# The original asset pipeline for Rails [https://github.com/rails/sprockets-rails]
# gem "sprockets-rails"

# Use postgresql as the database for Active Record
gem "pg", "~> 1.1"

# Use the Puma web server [https://github.com/puma/puma]
gem "puma", "~> 7.0"


# Hotwire's SPA-like page accelerator [https://turbo.hotwired.dev]
gem "turbo-rails"

# Hotwire's modest JavaScript framework [https://stimulus.hotwired.dev]
gem "stimulus-rails"

# Éditeur de texte riche d'Action Text, bâti sur Lexical [https://github.com/basecamp/lexxy]
# Remplace Trix partout (issue #312). En Rails 8.1, le gem surcharge les helpers d'Action Text :
# `rich_text_area` rend un `<lexxy-editor>` sans configuration supplémentaire.
gem "lexxy", "~> 0.9.32"

# Build JSON APIs with ease [https://github.com/rails/jbuilder]
gem "jbuilder"

# Use Redis adapter to run Action Cable in production
gem "redis", "~> 5.0"

# Fix compatibility with macOS Sequoia
gem "nio4r", ">= 2.5.9"

# Use Kredis to get higher-level data types in Redis [https://github.com/rails/kredis]
# gem "kredis"

# Use Active Model has_secure_password [https://guides.rubyonrails.org/active_model_basics.html#securepassword]
# gem "bcrypt", "~> 3.1.7"

# Windows does not include zoneinfo files, so bundle the tzinfo-data gem
gem "tzinfo-data", platforms: %i[ mingw mswin x64_mingw jruby ]

# Reduces boot times through caching; required in config/boot.rb
gem "bootsnap", require: false

# Use Sass to process CSS
# gem "sassc-rails"

# Use Active Storage variants [https://guides.rubyonrails.org/active_storage_overview.html#transforming-images]
# NB : depuis image_processing 2.0, ruby-vips et mini_magick ne sont plus tirés par lui et
# doivent être listés ici. Ils le sont avec `require: false` : Bundler.require ne les charge
# pas (il envelopperait tout échec en GemRequireError fatale) ; seul Active Storage require
# ruby-vips, et il rescue proprement l'absence de libvips (retiré du serveur : 8.12 < 8.13
# exigé par la garde de sécurité de Rails 8.1.3.1 ; les uploaders sont MiniMagick).
gem "image_processing", "~> 2.2"
gem "ruby-vips", require: false
gem "mini_magick", require: false

gem "dotenv-rails", groups: [:development, :test]

# Sorties des default gems (csv : bundled dès Ruby 3.4 ; ostruct : annoncé pour Ruby 4).
# csv est requis par lib/tasks (imports/exports), ostruct par service_base et neuf specs.
gem "csv"
# Le Guide des 4 Sources (2026-10-19) : ses pages sont en Markdown, rendues
# côté serveur (CommonMark + tableaux, sans HTML brut).
gem "commonmarker", "~> 2.0"
gem "ostruct"

gem "awesome_print"
gem "by_star"
gem "carrierwave", "~> 3.0"
# gem "cssbundling-rails"
# gem "dartsass-rails", "~> 0.4.0"
gem "devise"
gem "draper"
gem "loaf"
gem "money-rails", "~>1.12"

# QR bancaires EPC des carnets de l'épicerie, en SVG inline (epic #359, phase 3).
gem "rqrcode", "~> 3.1"
gem "paper_trail"
gem "phonelib", "~> 0.10.27"
gem "postmark-rails"
# Amazon SES (envoi des emails, EMAIL_DELIVERY=ses) et vérification des
# notifications SNS de rebonds et de plaintes.
gem "aws-actionmailer-ses", "~> 1.2"
gem "aws-sdk-sns", "~> 1"
gem "public_activity"
gem "sentry-ruby"
gem "sentry-rails"
gem "simple_calendar", "~> 2.4"
gem "simple_form"
gem "slim"
gem "soft_deletion"
# Pinnée volontairement : la montée 10.x -> 19.x touche le chemin des paiements et se fait
# dans un chantier séparé, pas au fil des `bundle update` de la migration Rails.
gem "stripe", "~> 10.13"
# Ligne de garde : le webhook voix répond en TwiML et valide la signature Twilio.
gem "twilio-ruby", "~> 7.11"
gem "validates_email_format_of"
gem "will_paginate", "~> 3.3"
# gem "tailwindcss-rails"

# A framework for building reusable, testable & encapsulated view components in Ruby on Rails. (https://viewcomponent.org)
gem "view_component"

# Use Vite in Rails and bring joy to your JavaScript experience (https://github.com/ElMassimo/vite_ruby)
gem "vite_rails"
# Le gem Ruby et le plugin JS (vite-plugin-ruby, via package.json) doivent avancer en
# tandem : leurs formats de manifest divergent au-delà. Le chantier Vite/Node est hors
# périmètre de l'epic #144 — on épingle le gem au niveau du plugin JS actuel, et on ne
# prend de rack-proxy que le correctif Rack 3 (HeaderHash supprimé → 0.8+).
gem "vite_ruby", "~> 3.2.12"
gem "rack-proxy", ">= 0.8"
# Écrans React de la nouvelle interface (2026-12-15) : un contrôleur Rails rend
# une page React avec ses props (`render inertia:`), sans API à écrire. Le client
# est @inertiajs/react 3 (package.json). Voir docs/ecrans-react.md.
gem "inertia_rails", "~> 3.24"

group :development, :test do
  # See https://guides.rubyonrails.org/debugging_rails_applications.html#debugging-with-the-debug-gem
  gem "byebug"
  gem "debug", platforms: %i[ mri mingw x64_mingw ]
  gem "rspec-rails", "~> 8.0"
  # La suite tourne sur tous les cœurs (`bundle exec parallel_rspec spec`, et la CI) : une
  # base de test par processus, `claudy_test`, `claudy_test2`… (database.yml).
  gem "parallel_tests"
  # Chasse aux bugs, sans règle de style (.rubocop.yml), en CI avant RSpec.
  gem "rubocop", "~> 1.80", require: false
  gem "rubocop-rails", "~> 2.33", require: false
end

group :development do
  gem "annotaterb"

  # UI de prévisualisation des ViewComponent, montée sur /lookbook (routes.rb).
  # STRICTEMENT development : hors de ce groupe, son moteur boote AUSSI en
  # production, y parse les previews de `spec/components/previews` — absentes des
  # chemins d'autoload en prod — et loggue « uninitialized constant
  # …ComponentPreview » à chaque démarrage de Puma.
  gem "lookbook"
  
  # Use console on exceptions pages [https://github.com/rails/web-console]
  gem "web-console"

  # Add speed badges [https://github.com/MiniProfiler/rack-mini-profiler]
  # gem "rack-mini-profiler"

  # Speed up commands on slow machines / big apps [https://github.com/rails/spring]
  # gem "spring"
end

group :test do
  # Use system testing [https://guides.rubyonrails.org/testing.html#system-testing]
  gem "capybara"
  # Selenium Manager (intégré depuis selenium-webdriver 4.11) remplace la gem `webdrivers`,
  # dépréciée et qui plafonnait selenium-webdriver sous la 4.11.
  gem "selenium-webdriver"

  # Appels sortants sous contrôle (issue #339) : `TranchesDeVie::Client` parle à
  # une API tierce, et une spec qui sort vraiment sur le réseau n'est pas une
  # spec. WebMock la coupe et laisse vérifier l'en-tête d'auth et les filtres.
  gem "webmock"
end

gem "pdf-reader", "~> 2.14"

# Écriture d'un PDF (devis des mises au vert) : en Ruby pur, la prod n'a pas de
# navigateur pour en imprimer un.
# 2.4 et non 2.5 : celle-ci ferait redescendre bigdecimal de 4.1 à 3.3.
gem "prawn", "~> 2.4.0"
gem "matrix" # attendue par prawn 2.4, sortie de Ruby depuis la 3.1
gem "prawn-table", "~> 0.2.2"

# Lecture de l'export Excel de Beobank (`lib/xlsx/reader.rb`) : un .xlsx est
# une archive zip. Déjà tirée en test par selenium-webdriver, il la faut aussi
# en production.
gem "rubyzip", "~> 3.7"
