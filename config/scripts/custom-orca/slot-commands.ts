import { getRemoteHostPlatform } from '../../../src/main/ssh/remote-host/ssh-remote-platform'
import { orcadLaunchCommand } from '../../../src/main/managed-server/install/orcad-remote-launch'
import { stopOrcadCommand } from '../../../src/main/managed-server/install/orcad-remote-process-control'

const [action, slot, version, userDataDir, activationRoot] = process.argv.slice(2)
const host = getRemoteHostPlatform('linux-x64')
if (action === 'launch') {
  process.stdout.write(
    orcadLaunchCommand(host, {
      remoteInstallDir: slot,
      nodePath: '',
      fullVersion: version,
      userDataDir,
      bindHost: '127.0.0.1',
      port: 6768,
      activationRoot
    })
  )
} else if (action === 'stop') {
  process.stdout.write(stopOrcadCommand(host, slot, { waitSeconds: 20, nodePath: '' }))
} else {
  throw new Error(`Unknown action: ${action}`)
}
