import { useEffect, useRef, useState } from 'react'

// Le micro, par MediaRecorder. Le format est le premier que le navigateur sait
// enregistrer, mp4 d'abord : Safari, Chrome et Firefox savent tous le RELIRE.
const MIME_TYPES = ['audio/mp4;codecs=mp4a.40.2', 'audio/mp4', 'audio/webm;codecs=opus', 'audio/webm', 'audio/ogg;codecs=opus']
// Au-delà, on arrête de soi-même : une consigne tient en quelques minutes, et le
// serveur refuse les fichiers de plus de 25 Mo.
const MAX_SECONDS = 10 * 60

export type Recording = { file: File; url: string; seconds: number | null }

export const minutes = (seconds: number) => `${Math.floor(seconds / 60)}:${String(seconds % 60).padStart(2, '0')}`

const canRecord = () => Boolean(window.MediaRecorder && navigator.mediaDevices?.getUserMedia)

export function useRecorder() {
  // `fallback` : sans micro, on joint un mémo du téléphone.
  const [fallback, setFallback] = useState(() => !canRecord())
  const [error, setError] = useState<string | null>(null)
  const [elapsed, setElapsed] = useState<number | null>(null)
  const [recording, setRecording] = useState<Recording | null>(null)
  const recorder = useRef<MediaRecorder | null>(null)
  const ticker = useRef<ReturnType<typeof setInterval>>(undefined)
  const alive = useRef(true)

  function release() {
    clearInterval(ticker.current)
    recorder.current?.stream.getTracks().forEach((track) => track.stop())
  }

  // Quitter la fiche en plein enregistrement coupe le micro.
  useEffect(() => {
    alive.current = true
    return () => {
      alive.current = false
      if (recorder.current?.state === 'recording') recorder.current.stop()
      release()
    }
  }, [])

  const url = recording?.url
  useEffect(() => () => (url ? URL.revokeObjectURL(url) : undefined), [url])

  function keep(file: File, seconds: number | null) {
    setRecording({ file, url: URL.createObjectURL(file), seconds })
  }

  async function start() {
    setError(null)
    let stream: MediaStream
    try {
      stream = await navigator.mediaDevices.getUserMedia({ audio: true })
    } catch {
      setError('Le micro n’est pas accessible : autorise-le dans ton navigateur, ou joins un mémo audio.')
      setFallback(true)
      return
    }
    if (!alive.current) return stream.getTracks().forEach((track) => track.stop())
    const mimeType = MIME_TYPES.find((type) => MediaRecorder.isTypeSupported?.(type))
    let started: MediaRecorder
    try {
      started = new MediaRecorder(stream, mimeType ? { mimeType } : undefined)
    } catch {
      stream.getTracks().forEach((track) => track.stop())
      setError('Ce navigateur ne sait pas enregistrer : joins un mémo audio.')
      setFallback(true)
      return
    }
    recorder.current = started
    const chunks: Blob[] = []
    const startedAt = Date.now()
    started.addEventListener('dataavailable', (event) => {
      if (event.data?.size) chunks.push(event.data)
    })
    started.addEventListener('stop', () => {
      release()
      if (!alive.current) return
      setElapsed(null)
      const type = (started.mimeType || chunks[0]?.type || 'audio/webm').split(';')[0]
      const blob = new Blob(chunks, { type })
      if (!blob.size) return setError('L’enregistrement est vide : réessaie.')
      const extension = type.includes('mp4') ? 'm4a' : type.includes('ogg') ? 'ogg' : 'webm'
      keep(new File([blob], `note-vocale.${extension}`, { type }), (Date.now() - startedAt) / 1000)
    })
    started.start(1000)
    setElapsed(0)
    ticker.current = setInterval(() => {
      const seconds = Math.floor((Date.now() - startedAt) / 1000)
      setElapsed(seconds)
      if (seconds >= MAX_SECONDS) stop()
    }, 250)
  }

  function stop() {
    if (recorder.current?.state === 'recording') recorder.current.stop()
  }

  return {
    supported: canRecord(),
    fallback,
    error,
    elapsed,
    recording,
    start,
    stop,
    // Un mémo choisi dans le téléphone : on le réécoute aussi.
    pick: (file: File) => keep(file, null),
    discard() {
      setRecording(null)
      setError(null)
    },
  }
}
