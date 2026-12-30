// `@rails/actioncable` ne livre pas ses types : seulement ce qu'on en utilise.
declare module '@rails/actioncable' {
  type Subscription = { perform(action: string, data?: object): boolean; unsubscribe(): void }
  type Consumer = { subscriptions: { create(channel: string, mixin: object): Subscription }; disconnect(): void }
  export function createConsumer(url?: string): Consumer
}
