import { execFileSync } from 'node:child_process';
import { existsSync, readFileSync, writeFileSync, readdirSync } from 'node:fs';
import { createHash } from 'node:crypto';
import { resolve, dirname } from 'node:path';
import { root } from './generate-project.mjs';

const [variant, archiveArgument] = process.argv.slice(2);
if (!['iphone', 'watch', 'health'].includes(variant) || !archiveArgument) throw new Error('Uso: node scripts/verify-archive.mjs <iphone|watch|health> <archive.xcarchive>');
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
if (variant === 'iphone') {
  if (existsSync(resolve(bundle, 'Watch'))) throw new Error('Variante iPhone contém conteúdo Watch.');
} else {
  const companion = inspect(watch, `${config.bundleId}.watchkitapp`, 'WATCHOS');
  if (companion.info.WKCompanionAppBundleIdentifier !== config.bundleId || !companion.info.WKApplication) throw new Error('Relação do companion inválida.');
  if (companion.info.CFBundleVersion !== phone.info.CFBundleVersion) throw new Error('Versões iPhone/Watch diferentes.');
  if (variant === 'health' && (!companion.info.NSHealthShareUsageDescription || !companion.info.NSHealthUpdateUsageDescription)) throw new Error('Faltam descrições HealthKit.');
  binaries.push(companion.binary);
}
if (existsSync(resolve(bundle, 'PlugIns')) && readdirSync(resolve(bundle, 'PlugIns')).length) throw new Error('Extensões iPhone não previstas.');
const metadata = { variant, signed: false, commit: process.env.GITHUB_SHA ?? null,
  version: phone.info.CFBundleShortVersionString, build: phone.info.CFBundleVersion,
  xcode: execFileSync('xcodebuild', ['-version'], { encoding: 'utf8' }).trim(),
  generatedAt: new Date().toISOString(), binaries };
writeFileSync(resolve(dirname(resolve(archiveArgument)), 'build-metadata.json'), JSON.stringify(metadata, null, 2) + '\n');
console.log(`Arquivo verificado: ${variant}; ${binaries.length} aplicação(ões) de dispositivo; sem assinatura.`);
