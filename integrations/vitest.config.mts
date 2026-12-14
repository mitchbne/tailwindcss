import { createRequire } from 'node:module'
import { defineConfig } from 'vitest/config'

const require = createRequire(import.meta.url)

export default defineConfig({
  test: {
    hideSkippedTests: true,
    reporters: [
      'default',
      ['buildkite-test-collector/vitest/reporter', { otelEnabled: true }],
      ...(process.env.BUILDKITE_JOB_ID ? ['../.buildkite/test-annotations.cjs'] : []),
    ],
    includeTaskLocation: true,
    experimental: {
      openTelemetry: {
        enabled: true,
        sdkPath: require.resolve('buildkite-test-collector/vitest/otel.js'),
      },
    },
  },
})
