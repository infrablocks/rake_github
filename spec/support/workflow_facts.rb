# frozen_string_literal: true

# Builds facts in the shape `arbitre --export-facts` prints (version 1).
module WorkflowFacts
  LOCATION = { 'line' => 1, 'column' => 1 }.freeze

  def facts(*workflows)
    { 'version' => 1, 'workflows' => workflows }
  end

  def workflow(file, name, events, jobs, extra = {})
    {
      'path' => ".github/workflows/#{file}",
      'parsed' => true,
      'name' => { 'value' => name, 'location' => LOCATION },
      'events' => events,
      'jobs' => jobs
    }.merge(extra)
  end

  def pr_workflow(jobs = [job('check')], extra = {})
    workflow('pr.yaml', 'Pull Request', [event('pull_request')], jobs, extra)
  end

  def main_workflow(jobs = [job('check')], extra = {})
    workflow(
      'main.yaml', 'Main', [event('push', 'branches' => ['main'])], jobs, extra
    )
  end

  def event(name, filters = nil)
    { 'name' => name, 'location' => LOCATION, 'filters' => filters }.compact
  end

  def job(id, extra = {})
    {
      'id' => id,
      'location' => LOCATION,
      'runs_on' => ['ubuntu-latest'],
      'steps' => []
    }.merge(extra)
  end

  def concurrency(group, cancel_in_progress:, queue: nil)
    {
      'form' => 'mapping',
      'group' => { 'value' => group, 'location' => LOCATION },
      'cancel_in_progress' => cancel_in_progress.to_s,
      'queue' => queue,
      'location' => { 'line' => 7, 'column' => 5 }
    }.compact
  end

  def action_step(uses, ref_kind)
    action, ref = uses.split('@')
    {
      'location' => { 'line' => 9, 'column' => 9 },
      'kind' => 'action',
      'uses' => { 'uses' => uses, 'ref' => ref, 'ref_kind' => ref_kind,
                  'repository' => action.split('/').first(2).join('/') }
    }
  end
end
