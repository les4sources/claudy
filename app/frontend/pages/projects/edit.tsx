// Rendu par `ProjectsController#edit` (`Projects::PageProps`).
import { ProjectForm, type ProjectFormProps } from '../../components/projects/ProjectForm'

export default function Edit(props: ProjectFormProps) {
  return <ProjectForm {...props} />
}
