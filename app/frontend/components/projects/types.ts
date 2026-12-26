// Les morceaux communs aux pages d'un projet et d'une action
// (`Projects::PageProps`).
import type { AvatarPerson } from '../ui'

export type Due = { label: string; late: boolean } | null
export type Linked = { name: string; url: string }
export type Person = AvatarPerson & { id: number }

export type TaskRow = { id: number; name: string; url: string; due: Due }
export type Todo = TaskRow & { done: boolean; inProgress: boolean; humans: AvatarPerson[]; editUrl: string }
export type TaskList = { id: number; name: string; url: string; openTasks: Todo[]; doneTasks: Todo[] }
