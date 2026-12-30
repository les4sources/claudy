// La chanson du banquet et ses repères. Générée sur Magnific (Michael,
// 2026-12-30) : 120 battements par minute, « Mer-ci ! » scandé quatre fois, un
// couplet, puis « Merci les cuistots ! » et des applaudissements. Changer de
// chanson, c'est changer le fichier ET ces repères (en secondes).
import songUrl from '../../../sounds/merci-les-cuistots.mp3?url'

export type Cue = {
  bpm: number
  // Le premier battement.
  phase: number
  // Fin du « Mer-ci ! » scandé, arrivée des cuisiniers, cri final, fin du son.
  chantEnd: number
  arrive: number
  shout: number
  end: number
  // Les paroles, écrites sur la nappe : [début, fin, texte].
  lines: [number, number, string][]
}

export const CUE: Cue = {
  bpm: 120,
  phase: 0.16,
  chantEnd: 4.1,
  arrive: 8.1,
  shout: 12,
  end: 18,
  lines: [
    [4.1, 5.8, 'Des carottes et des poireaux,'],
    [6.1, 7.8, 'Du bonheur plein les bocaux !'],
    [8.1, 9.8, 'On a l’ventre tout rigolo,'],
    [10, 11.7, 'Merci, merci, les cuistots !'],
    [12, 13.4, 'Merci les cuistots !'],
  ],
}

let context: AudioContext | null = null
let song: Promise<AudioBuffer | null> | null = null

// À appeler DANS le clic sur « Enregistrer » : un navigateur (l'iPhone surtout)
// ne laisse jouer un son que s'il a été réveillé par un geste. Rien ne s'entend
// encore. Sans son possible, le banquet se joue en silence.
export function wakeSong(): void {
  if (typeof AudioContext === 'undefined') return
  try {
    context ??= new AudioContext()
    void context.resume().catch(() => undefined)
    loadSong()
  } catch {
    context = null
  }
}

function loadSong(): Promise<AudioBuffer | null> {
  song ??= (async () => {
    try {
      const response = await fetch(songUrl)
      return context && response.ok ? await context.decodeAudioData(await response.arrayBuffer()) : null
    } catch {
      song = null
      return null
    }
  })()
  return song
}

const PATIENCE_MS = 2500

// Lance la chanson dès qu'elle est chargée ; rend de quoi l'arrêter. Répond
// aussi quand il n'y a pas de son, pour que l'animation parte quand même.
export async function playSong(cancelled: () => boolean): Promise<() => void> {
  if (!context) return () => undefined
  const buffer = await Promise.race([loadSong(), new Promise<null>((resolve) => window.setTimeout(() => resolve(null), PATIENCE_MS))])
  if (!buffer || !context || context.state !== 'running' || cancelled()) return () => undefined

  const audio = context
  const source = audio.createBufferSource()
  const volume = audio.createGain()
  volume.gain.value = 0.8
  source.buffer = buffer
  source.connect(volume).connect(audio.destination)
  source.start()
  return () => {
    volume.gain.setTargetAtTime(0, audio.currentTime, 0.12)
    source.stop(audio.currentTime + 0.6)
  }
}
