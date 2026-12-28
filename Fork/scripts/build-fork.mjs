import { spawnSync } from 'node:child_process';
import { cpSync, existsSync, mkdirSync, readFileSync, readdirSync, writeFileSync } from 'node:fs';
import { resolve, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = resolve(dirname(fileURLToPath(import.meta.url)), '../..');
const source = resolve(process.env.OPEN_GYM_SOURCE || resolve(root, 'build/opengym-fork'));
const frontend = resolve(source, 'frontend');
const output = resolve(root, 'build/full');
const expected = '1160bc003c7f568482331a089dcba18e6a472036';
function run(command, args, cwd = frontend, env = {}) {
  const result = spawnSync(command, args, { cwd, env: { ...process.env, ...env }, encoding: 'utf8', stdio: 'inherit' });
  if (result.error) throw result.error;
  if (result.status !== 0) throw new Error(`${command} terminou com código ${result.status}`);
}
const actual = spawnSync('git', ['-c', `safe.directory=${source.replaceAll('\\', '/')}`, 'rev-parse', 'HEAD'], { cwd: source, encoding: 'utf8' });
if (actual.status !== 0 || actual.stdout.trim() !== expected) throw new Error('O fork exige o checkout completo do commit upstream fixado.');

const patches = resolve(root, 'Fork/patches');
if (existsSync(patches)) {
  for (const name of readdirSync(patches).filter(name => name.endsWith('.patch')).sort()) {
    const path = resolve(patches, name);
    const applied = spawnSync('git', ['apply', '--reverse', '--check', path], { cwd: source, stdio: 'ignore' });
    if (applied.status === 0) continue;
    run('git', ['apply', '--check', path], source);
    run('git', ['apply', path], source);
  }
}

const webSources = resolve(root, 'Fork/Web');
if (existsSync(webSources)) cpSync(webSources, resolve(frontend, 'src/lib'), { recursive: true });
const uiSources = resolve(root, 'Fork/UI');
if (existsSync(uiSources)) cpSync(uiSources, resolve(frontend, 'src/lib'), { recursive: true });
if (process.argv.includes('--prepare-only')) {
  console.log('Patches e módulos do fork aplicados antes de npm ci.');
  process.exit(0);
}
if (!existsSync(resolve(frontend, 'node_modules/.package-lock.json'))) throw new Error('Executar npm ci em frontend depois de --prepare-only.');

// Invoke JS entry points directly so Windows and macOS use the same commands.
run(process.execPath, ['node_modules/vite/bin/vite.js', 'build'], frontend, { VITE_MOBILE: '1' });
run(process.execPath, ['scripts/check-season-clock.mjs', 'dist']);
// Upstream staging keeps the unmodified 180 px media inside the complete non-commercial fork.
// No APP_MEDIA_DIR and no separate media download or export are permitted by this build.
run(process.execPath, ['../scripts/catalogue/stage-media.mjs', 'dist'], frontend, { APP_MEDIA_DIR: '', VITE_CLIP_EXT: '' });
const configPath = resolve(frontend, 'capacitor.config.json');
const original = readFileSync(configPath, 'utf8');
const config = JSON.parse(original);
const own = JSON.parse(readFileSync(resolve(root, 'probe.config.json'), 'utf8'));
writeFileSync(configPath, JSON.stringify({ ...config, appId: own.bundleId, appName: own.displayName }, null, 2));
try {
  run(process.execPath, ['node_modules/@capacitor/cli/bin/capacitor', 'copy', 'ios']);
  mkdirSync(output, { recursive: true });
  const app = resolve(frontend, 'ios/App/App');
  cpSync(resolve(app, 'public'), resolve(output, 'public'), { recursive: true });
  cpSync(resolve(app, 'capacitor.config.json'), resolve(output, 'capacitor.config.json'));
  const nativeConfig = JSON.parse(readFileSync(resolve(output, 'capacitor.config.json'), 'utf8'));
  if (!nativeConfig.packageClassList?.includes('FilesystemPlugin')) throw new Error('O CLI não registou FilesystemPlugin no manifesto iOS.');
  for (const name of ['LICENSE', 'NOTICE.md']) cpSync(resolve(source, name), resolve(output, 'public', name));
  cpSync(resolve(root, 'Fork'), resolve(output, 'public/gymapp-corresponding-source'), {
    recursive: true, filter: path => !path.includes(`${String.fromCharCode(92)}node_modules`) && !path.includes('/node_modules') && !path.includes('__pycache__') && !path.endsWith('.pyc')
  });
  writeFileSync(resolve(output, 'fork-build.json'), JSON.stringify({ upstream: 'DuarteSantos8/openGym', commit: expected, media: 'unmodified-180px', mobile: true }, null, 2) + '\n');
} finally {
  writeFileSync(configPath, original);
}
console.log('Fork completo preparado; media mantidos dentro da aplicação openGym derivada.');
