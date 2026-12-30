import { createConsumer } from '@rails/actioncable'

export type Signal = { t: 'sync' } | { t: 'typing'; conversation: number; thread: number | null; by: number }
export type Cable = { typing: (conversation: number, thread: number | null) => void; close: () => void }

// Le fil du temps réel (`ChatChannel`). Il dit seulement qu'il y a du nouveau ;
// les messages se lisent ensuite par l'adresse habituelle.
export function openCable(on: { signal: (signal: Signal) => void; state: (up: boolean) => void }): Cable {
  const consumer = createConsumer('/cable')
  const channel = consumer.subscriptions.create('ChatChannel', {
    connected: () => on.state(true),
    disconnected: () => on.state(false),
    rejected: () => on.state(false),
    received: (signal: Signal) => on.signal(signal),
  })
  return { typing: (conversation, thread) => void channel.perform('typing', { conversation, thread }), close: () => consumer.disconnect() }
}
