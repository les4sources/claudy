import { createContext, useContext } from 'react'

// Un champ sans frappe (un choix dans une liste, une personne cochée) n'émet pas
// d'événement `input` : il dit lui-même à la fenêtre qui le contient qu'il a
// changé, pour qu'elle demande avant de fermer. Hors d'une fenêtre : rien.
export const MarkChanged = createContext<() => void>(() => undefined)
export const useMarkChanged = () => useContext(MarkChanged)
