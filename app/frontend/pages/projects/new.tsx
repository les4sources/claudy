// Rendu par `ProjectsController#new` (`Projects::FormProps`).
import { ProjectForm, type ProjectFormProps } from '../../components/projects/ProjectForm'

export default function New(props: ProjectFormProps) {
  return <ProjectForm {...props} />
}
