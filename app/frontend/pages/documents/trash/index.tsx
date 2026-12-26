// La corbeille des Documents : un dossier y entre avec tout ce qu'il contient.
// Restaurer le remet à sa place ; « Supprimer définitivement » est le seul
// geste sans retour, et il le dit.
// Rendu par `Documents::TrashController#index` (`Documents::PageProps`).
import { Head } from '@inertiajs/react'
import type { ReactNode } from 'react'

import { Desk, useDesk } from '../../../components/documents/Desk'
import { FolderTree } from '../../../components/documents/FolderTree'
import { FileIcon, FolderIcon } from '../../../components/documents/icons'
import { PathCrumbs } from '../../../components/documents/PathCrumbs'
import type { DeskProps, FileRow, FolderTile } from '../../../components/documents/types'
import { ActionButton, Icon, PageHeader } from '../../../components/ui'

export type Props = DeskProps & { folders: FolderTile[]; files: FileRow[]; purgeUrl: string; restoreUrl: string }

export default function Index(props: Props) {
  const { folders, files, purgeUrl, restoreUrl, canWrite } = props
  const count = folders.length + files.length
  const elements = count > 1 ? `${count} éléments` : '1 élément'
  return (
    <Desk {...props}>
      <Head title="Corbeille des documents" />
      <PageHeader
        tags={<PathCrumbs current="Corbeille" />}
        title="Corbeille"
        intro={<p>{count === 0 ? 'La corbeille est vide.' : `${elements}. Rien ne s’efface tant que tu ne le supprimes pas définitivement.`}</p>}
        actions={
          canWrite &&
          count > 0 && (
            <ActionButton
              icon="trash"
              href={purgeUrl}
              method="delete"
              data={{ all: '1' }}
              confirm={{ title: 'Vider la corbeille ?', text: `${elements}, avec tout ce qu’ils contiennent : c’est effacé pour de bon.`, confirmLabel: 'Vider la corbeille', danger: true }}
            >
              Vider la corbeille
            </ActionButton>
          )
        }
      />
      <div className="ui-docs-layout">
        <FolderTree inTrash />
        <section className="ui-docs-main" aria-label="À la corbeille">
          {count === 0 ? (
            <div className="ui-docs-empty">
              <Icon name="trash" size={30} />
              <p className="ui-docs-empty-t">Rien à la corbeille</p>
              <p className="ui-muted">Ce que tu mets à la corbeille attend ici : tu peux le restaurer tant que tu ne l’as pas supprimé définitivement.</p>
            </div>
          ) : (
            <div className="ui-docs-files" role="list">
              {folders.map((folder) => (
                <Line key={`d${folder.id}`} icon={<FolderIcon />} name={folder.name} detail={folder.detail} data={{ folder_ids: [folder.id] }} urls={{ purgeUrl, restoreUrl }} />
              ))}
              {files.map((file) => (
                <Line key={`f${file.id}`} icon={<FileIcon icon={file.icon} />} name={file.name} detail={file.detail} data={{ file_ids: [file.id] }} urls={{ purgeUrl, restoreUrl }} />
              ))}
            </div>
          )}
        </section>
      </div>
    </Desk>
  )
}

function Line({ icon, name, detail, data, urls }: { icon: ReactNode; name: string; detail: string; data: { folder_ids?: number[]; file_ids?: number[] }; urls: { purgeUrl: string; restoreUrl: string } }) {
  const { canWrite } = useDesk()
  return (
    <div className="ui-docs-row" role="listitem">
      <span className="ui-docs-row-a">
        {icon}
        <span className="ui-row-m">
          <span className="ui-docs-row-t">{name}</span>
          <span className="ui-row-s">{detail}</span>
        </span>
      </span>
      {canWrite && (
        <span className="ui-row-act">
          <ActionButton small icon="undo" href={urls.restoreUrl} method="patch" data={data}>
            Restaurer
          </ActionButton>
          <ActionButton
            small
            variant="ghost"
            href={urls.purgeUrl}
            method="delete"
            data={data}
            confirm={{ title: `Supprimer « ${name} » définitivement ?`, text: 'Ce geste est sans retour.', confirmLabel: 'Supprimer définitivement', danger: true }}
          >
            Supprimer définitivement
          </ActionButton>
        </span>
      )}
    </div>
  )
}
