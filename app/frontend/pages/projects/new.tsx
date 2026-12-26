// Rendu par `ProjectsController#new` (`Projects::PageProps`).
import { ProjectForm, type ProjectFormProps } from '../../components/projects/ProjectForm'

export default function New(props: ProjectFormProps) {
  return <ProjectForm {...props} />
}
