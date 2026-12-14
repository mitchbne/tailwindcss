const { spawnSync } = require('node:child_process')
const path = require('node:path')
const { stripVTControlCharacters } = require('node:util')

const root = path.resolve(__dirname, '..')

function failure(file, location, title, error) {
  let source = path.relative(root, file).replaceAll('\\', '/')
  if (location) source += `:${location.line}:${location.column}`
  let detail = error.name ? `${error.name}: ${error.message}` : error.message
  let message = [source, title, detail, error.diff].filter(Boolean).join('\n')
  return stripVTControlCharacters(message).replace(/^/gm, '    ')
}

function annotate(failures) {
  if (!failures.length) return

  // Leave room for multibyte characters under the agent's 1 MiB limit.
  let body = failures.join('\n\n')
  if (body.length > 300_000) body = body.slice(0, 300_000) + '\n\nSee the job log for the rest.'
  let result = spawnSync(
    'buildkite-agent',
    ['annotate', '--scope', 'job', '--style', 'error', '--context', 'test-failures'],
    { input: body, stdio: ['pipe', 'inherit', 'inherit'], timeout: 10000 },
  )
  if (result.status !== 0) {
    console.warn('Could not annotate test failures', result.error ?? result.status)
  }
}

module.exports = class TestAnnotations {
  // Vitest
  onTestRunEnd(modules, unhandledErrors) {
    let failures = []
    for (let file of modules) {
      for (let task of [file, ...file.children.allSuites(), ...file.children.allTests('failed')]) {
        let errors = task.type === 'test' ? task.result().errors : task.errors()
        for (let error of errors) {
          let frame = error.stacks?.find((frame) => frame.file === file.moduleId)
          failures.push(
            failure(
              file.moduleId,
              frame ?? task.location,
              task.fullName ?? file.relativeModuleId,
              error,
            ),
          )
        }
      }
    }
    for (let error of unhandledErrors) failures.push(failure(root, null, 'Unhandled error', error))
    annotate(failures)
  }

  // Playwright: wait for retries before reporting failures.
  onBegin(config, suite) {
    this.suite = suite
  }

  onEnd() {
    let failures = []
    for (let test of this.suite.allTests()) {
      if (test.outcome() !== 'unexpected') continue
      for (let error of test.results.at(-1).errors) {
        let location = error.location ?? test.location
        let title = test.titlePath().filter(Boolean).join(' > ')
        failures.push(failure(location.file, location, title, error))
      }
    }
    annotate(failures)
  }
}
