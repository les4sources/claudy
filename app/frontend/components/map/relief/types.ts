import type { ReliefOptions } from '../../../utils/map_relief_engine'

// `Maps::ReliefProps`.
export type Props = {
  relief: ReliefOptions | null
  canEdit: boolean
  mapUrl: string
  downloadedOn: string | null
  today: string
}
