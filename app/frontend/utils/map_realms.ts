// Les règnes de la biodiversité : pictogrammes et couleurs, les mêmes sur la carte,
// dans ses fiches et dans la liste des relevés (`MapObservationsHelper` côté Ruby).
export const OBSERVATION_GLYPHS = {
  flora:
    '<path d="M11 20A7 7 0 0 1 9.8 6.1C15.5 5 17 4.48 19 2c1 2 2 4.18 2 8 0 5.5-4.78 10-10 10Z"/>' +
    '<path d="M2 21c0-3 1.85-5.36 5.08-6C9.5 14.52 12 13 13 12"/>',
  fauna:
    '<circle cx="11" cy="4" r="2"/><circle cx="18" cy="8" r="2"/><circle cx="20" cy="16" r="2"/>' +
    '<path d="M9 10a5 5 0 0 1 5 5v3.5a3.5 3.5 0 0 1-6.84 1.045Q6.52 17.48 4.46 16.84A3.5 3.5 0 0 1 5.5 10Z"/>',
  fungi: '<path d="M12 3C7 3 3 6.5 3 10.5c0 .8.7 1.5 1.5 1.5h15c.8 0 1.5-.7 1.5-1.5C21 6.5 17 3 12 3Z"/><path d="M9.5 12v6a2.5 2.5 0 0 0 5 0v-6"/>',
}
export const OBSERVATION_COLORS = { flora: '#2E7D4F', fauna: '#8A6F47', fungi: '#B4532A' }
