# Be sure to restart your server when you modify this file.

# Une fiche de la carte (React, `Maps::Sheets`, `MapSheetResponse`). Son format à
# elle, parce que `/map/features/12.json` rend déjà le GeoJSON de l'objet, que
# lit le moteur de la carte.
Mime::Type.register "application/vnd.claudy.sheet+json", :sheet
