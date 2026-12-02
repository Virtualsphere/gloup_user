// Builds e2e/harness/main.dart for the web into build/e2e_web.
// Uses FLUTTER_ROOT if set, otherwise `flutter` from PATH.
import { spawnSync } from 'node:child_process';
import { existsSync, readFileSync, writeFileSync } from 'node:fs';
import { dirname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const repo = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const exe = process.platform === 'win32' ? 'flutter.bat' : 'flutter';
const flutter = process.env.FLUTTER_ROOT ? join(process.env.FLUTTER_ROOT, 'bin', exe) : exe;

// Flutter rewrites these tracked files as a side effect of a build (line
// endings, and a .gitignore "upgrade"). Put them back afterwards.
const sideEffects = [
  '.gitignore',
  'linux/flutter/generated_plugin_registrant.cc',
  'linux/flutter/generated_plugin_registrant.h',
  'linux/flutter/generated_plugins.cmake',
  'macos/Flutter/GeneratedPluginRegistrant.swift',
  'windows/flutter/generated_plugin_registrant.cc',
  'windows/flutter/generated_plugin_registrant.h',
  'windows/flutter/generated_plugins.cmake',
]
  .map((file) => join(repo, file))
  .filter(existsSync)
  .map((file) => [file, readFileSync(file)]);

const run = (...args) => spawnSync(`"${flutter}"`, args, { cwd: repo, stdio: 'inherit', shell: true }).status;

// On Windows without Developer Mode, the first pub get in a checkout resolves
// everything and then fails to symlink desktop plugins, which a web build does
// not need. It works from then on, so its exit code is ignored: a real
// dependency problem still fails the build.
run('pub', 'get');

const status = run(
  'build',
  'web',
  // Debug keeps asserts on; without them Flutter does not report overflows.
  '--debug',
  '--no-web-resources-cdn',
  '--no-wasm-dry-run',
  '--target=e2e/harness/main.dart',
  '--output=build/e2e_web',
  // Same origin as the test server: no CORS, and no path to a real backend.
  '--dart-define=API_BASE_URL=http://127.0.0.1:4590',
);

for (const [file, bytes] of sideEffects) {
  if (!readFileSync(file).equals(bytes)) writeFileSync(file, bytes);
}

if (status !== 0) {
  console.error(`\nBuild failed, see above. If Flutter was not found, set FLUTTER_ROOT (tried: ${flutter})`);
}
process.exit(status ?? 1);
