import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync, writeFileSync, readdirSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { resolve, dirname } from 'node:path';
import { root } from './generate-project.mjs';

const [archiveArgument] = process.argv.slice(2);
const variant = 'full';
if (!archiveArgument || process.argv.length !== 3) throw new Error('Uso: node scripts/verify-archive.mjs <archive.xcarchive>');
if (process.platform !== 'darwin') throw new Error('A verificação do binário exige as ferramentas Apple no macOS.');
const bundle = resolve(archiveArgument, 'Products/Applications/GymProbe.app');
const config = JSON.parse(readFileSync(resolve(root, 'probe.config.json'), 'utf8'));
const readPlist = path => JSON.parse(execFileSync('/usr/bin/plutil', ['-convert', 'json', '-o', '-', path], { encoding: 'utf8' }));
function inspect(path, expectedID, platform) {
  const info = readPlist(resolve(path, 'Info.plist'));
  if (info.CFBundleIdentifier !== expectedID) throw new Error(`Identificador inesperado: ${info.CFBundleIdentifier}`);
  if (info.ProbeVariant !== variant) throw new Error('Variante não corresponde ao pacote.');
  const executable = resolve(path, info.CFBundleExecutable);
  const build = execFileSync('xcrun', ['vtool', '-show-build', executable], { encoding: 'utf8' });
  if (!new RegExp(`platform\\s+${platform}\\s`).test(build)) throw new Error(`Não é binário para dispositivo ${platform}: ${build}`);
  return { info, binary: { bundleID: info.CFBundleIdentifier,
    architectures: execFileSync('lipo', ['-archs', executable], { encoding: 'utf8' }).trim(),
    sha256: createHash('sha256').update(readFileSync(executable)).digest('hex') } };
}
const phone = inspect(bundle, config.bundleId, 'IOS');
const watch = resolve(bundle, 'Watch/GymProbeWatch.app');
const binaries = [phone.binary];
if (!existsSync(watch)) throw new Error('O pacote completo exige a aplicação Watch embebida.');
const companion = inspect(watch, `${config.bundleId}.watchkitapp`, 'WATCHOS');
if (readdirSync(resolve(bundle, 'Watch')).filter(name => name.endsWith('.app')).length !== 1) throw new Error('Conteúdo Watch inesperado.');
if (companion.info.WKCompanionAppBundleIdentifier !== config.bundleId || !companion.info.WKApplication) throw new Error('Relação do companion inválida.');
if (companion.info.CFBundleVersion !== phone.info.CFBundleVersion || companion.info.CFBundleShortVersionString !== phone.info.CFBundleShortVersionString) throw new Error('Versões iPhone/Watch diferentes.');
if (!companion.info.NSHealthShareUsageDescription || !companion.info.NSHealthUpdateUsageDescription || !companion.info.WKBackgroundModes?.includes('workout-processing')) throw new Error('Faltam descrições ou modo de treino HealthKit.');
const entitlementDeclaration = readPlist(resolve(dirname(resolve(archiveArgument)), 'Watch.entitlements'));
if (entitlementDeclaration['com.apple.developer.healthkit'] !== true) throw new Error('Falta a declaração HealthKit do target Watch.');
binaries.push(companion.binary);
if (existsSync(resolve(bundle, 'PlugIns')) && readdirSync(resolve(bundle, 'PlugIns')).length) throw new Error('Extensões iPhone não previstas.');
const metadata = { variant, signed: false, healthKitDeclared: true, healthKitProvisioned: false, commit: process.env.GITHUB_SHA ?? null,
  version: phone.info.CFBundleShortVersionString, build: phone.info.CFBundleVersion,
  xcode: execFileSync('xcodebuild', ['-version'], { encoding: 'utf8' }).trim(),
  generatedAt: new Date().toISOString(), binaries };
writeFileSync(resolve(dirname(resolve(archiveArgument)), 'build-metadata.json'), JSON.stringify(metadata, null, 2) + '\n');
console.log(`Arquivo verificado: ${variant}; ${binaries.length} aplicação(ões) de dispositivo; sem assinatura.`);
