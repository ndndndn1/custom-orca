#!/usr/bin/env node
// Custom fork: overlay this checkout's JavaScript on the official server package of the same release.
// Native binaries stay the official ones, so no Rust or C toolchain is needed.
//   node build-server.mjs --base <orca-server-linux-x64.tar.gz> --sha256 <digest> --out <dir>
import { createHash } from 'node:crypto'
import { spawnSync } from 'node:child_process'
import { existsSync, mkdirSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs'
import { join, resolve } from 'node:path'
import { parseArgs } from 'node:util'
import { build } from 'esbuild'
import { x as extractTar } from 'tar'
import { buildOrcadNodeJavaScript } from '../orcad-distribution/server-bundle/orcad-node-javascript.mjs'
import { computeOrcadFullVersion } from '../orcad-distribution/server-bundle/orcad-artifact-version.mjs'

const ROOT = resolve(import.meta.dirname, '../../..')
const TARGET = 'linux-x64-glibc'
const { values } = parseArgs({
  options: { base: { type: 'string' }, sha256: { type: 'string' }, out: { type: 'string' } }
})
if (!values.base || !values.sha256 || !values.out) {
  throw new Error('--base, --sha256 and --out are required')
}
const digest = createHash('sha256').update(readFileSync(values.base)).digest('hex')
if (digest !== values.sha256) {
  throw new Error(`${values.base} hashed ${digest}, expected ${values.sha256}`)
}
const { version } = JSON.parse(readFileSync(join(ROOT, 'package.json'), 'utf8'))
const out = resolve(values.out)
rmSync(out, { recursive: true, force: true })
mkdirSync(out, { recursive: true })
await extractTar({ file: values.base, cwd: out, strip: 1 })
const basePackage = JSON.parse(readFileSync(join(out, 'orcad/out/package.json'), 'utf8'))
if (basePackage.version !== version) {
  throw new Error(`Base package is ${basePackage.version} but this checkout is ${version}`)
}
process.env.ORCA_UPSTREAM_SOURCE_COMMIT = basePackage.commit
const slot = join(out, 'orcad')
await buildOrcadNodeJavaScript(slot)
if (process.exitCode) {
  throw new Error('JavaScript build reported a failure')
}
const runtimeSha = readFileSync(join(slot, '.runtime-node'), 'utf8').trim()
const runtime = join(out, 'runtimes', `node-${runtimeSha}`, 'bin/node')
if (createHash('sha256').update(readFileSync(runtime)).digest('hex') !== runtimeSha) {
  throw new Error('Pinned Node does not match its marker')
}
for (const check of ['--orcad-smoke-load-check', '--orcad-structured-provider-load-check']) {
  const smoke = spawnSync(runtime, [join(slot, 'orcad-server.js'), check], {
    encoding: 'utf8',
    timeout: 60_000
  })
  if (smoke.status !== 0) {
    throw new Error(`${check} exited ${smoke.status}\n${smoke.stderr.slice(-2000)}`)
  }
}
const fullVersion = computeOrcadFullVersion(slot, { target: TARGET })
writeFileSync(join(slot, '.version'), fullVersion)
// Upstream's own launch and stop commands, so the desktop recognizes the slot it finds running.
await build({
  entryPoints: [join(import.meta.dirname, 'slot-commands.ts')],
  outfile: join(out, 'slot-commands.cjs'),
  bundle: true,
  platform: 'node',
  format: 'cjs',
  target: 'node24',
  external: ['electron', 'ssh2', 'cpu-features'],
  absWorkingDir: ROOT,
  logLevel: 'error'
})
if (!existsSync(join(slot, 'bin/orca-terminal-host'))) {
  throw new Error('Terminal host is missing from the base package')
}
const finalDir = join(out, `orcad-${fullVersion}`)
renameSync(slot, finalDir)
writeFileSync(
  join(out, 'custom-build.json'),
  `${JSON.stringify({ version, fullVersion, base: digest })}\n`
)
console.log(`custom orca ${version} built as ${fullVersion}`)
