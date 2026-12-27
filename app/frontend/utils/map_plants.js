// Les plantes nourricières sur la carte (epic #348, phase 7).
//
// Chaque plante placée est une pastille ronde : sa couleur dit sa santé, son
// pictogramme sa strate (visible à partir du zoom 17), et une plante morte
// devient une petite pastille grise. Les couleurs et les tracés sont ceux de la
// fiche (`PlantsHelper`) — garder les deux en phase.

import { plantColor, STRATUM_GLYPHS } from '~/utils/map_strata';

const DEFAULT_GLYPH = '<circle cx="12" cy="12" r="3"/>';

export function isPlantFeature(feature) {
  return feature?.properties?.feature_kind === 'plant';
}

export function plantIcon(L, feature, selected = false) {
  const props = feature?.properties || {};
  const dead = Boolean(props.dead);
  const base = dead ? 14 : 22;
  const size = selected ? base + 8 : base;
  const glyph = STRATUM_GLYPHS[props.stratum] || DEFAULT_GLYPH;
  const classes = ['map-plant-pin'];
  if (dead) classes.push('map-plant-pin--dead');
  // Pas encore plantée (« Sur plan »…) : en retrait, pleine au survol.
  if (props.planned && !dead) classes.push('map-plant-pin--planned');
  if (selected) classes.push('map-plant-pin--selected');
  return L.divIcon({
    className: 'map-plant-pin-wrapper',
    html:
      `<span class="${classes.join(' ')}" style="--plant-color: ${plantColor(props)}">` +
      `<svg xmlns="http://www.w3.org/2000/svg" viewBox="0 0 24 24" fill="none" stroke="currentColor" ` +
      `stroke-width="2.25" stroke-linecap="round" stroke-linejoin="round" aria-hidden="true">${glyph}</svg></span>`,
    iconSize: [size, size],
    iconAnchor: [size / 2, size / 2],
    tooltipAnchor: [size / 2, 0],
  });
}

// Une plante morte passe sous les vivantes quand elles se chevauchent.
export function plantMarker(L, feature, latlng) {
  return L.marker(latlng, {
    icon: plantIcon(L, feature),
    riseOnHover: true,
    zIndexOffset: feature?.properties?.dead ? -100 : 0,
    title: feature?.properties?.name || '',
  });
}
