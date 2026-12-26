import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, existsSync } from 'node:fs';
import { resolve } from 'node:path';
import { root, specification, plist } from './generate-project.mjs';

const config = JSON.parse(readFileSync(resolve(root, 'probe.config.json'), 'utf8'));
const make = variant => specification(variant, resolve(root, 'build', variant), config);

test('iPhone não necessita de Watch, HealthKit, grupos ou perfis adicionais', () => {
  const { project, files } = make('iphone');
  assert.deepEqual(Object.keys(project.targets), ['GymProbe']);
  assert.equal(project.targets.GymProbe.dependencies, undefined);
  assert.deepEqual(Object.keys(files), ['Phone-Info.plist']);
  assert.doesNotMatch(JSON.stringify(project), /CODE_SIGN_ENTITLEMENTS|application-groups|HealthKit/);
});

test('companion usa bundle ID próprio e relação com o iPhone sem terceiro target', () => {
  const { project, files } = make('watch');
  assert.deepEqual(Object.keys(project.targets).sort(), ['GymProbe', 'GymProbeWatch']);
  assert.equal(project.targets.GymProbeWatch.settings.base.PRODUCT_BUNDLE_IDENTIFIER, `${config.bundleId}.watchkitapp`);
  assert.match(files['Watch-Info.plist'], new RegExp(`<key>WKCompanionAppBundleIdentifier</key><string>${config.bundleId.replaceAll('.', '\\.')}</string>`));
  assert.deepEqual(project.targets.GymProbe.dependencies[0].copy, {
    destination: 'productsDirectory', subpath: '$(CONTENTS_FOLDER_PATH)/Watch'
  });
  assert.equal(files['Watch.entitlements'], undefined);
  assert.doesNotMatch(files['Watch-Info.plist'], /NSHealth|workout-processing/);
});

test('HealthKit está limitado ao Watch e só na variante health', () => {
  const { project, files } = make('health');
  assert.equal(project.targets.GymProbe.settings.base.CODE_SIGN_ENTITLEMENTS, undefined);
  assert.equal(project.targets.GymProbeWatch.settings.base.CODE_SIGN_ENTITLEMENTS, 'Watch.entitlements');
  assert.match(files['Watch.entitlements'], /<key>com.apple.developer.healthkit<\/key><true\/>/);
  assert.match(files['Watch-Info.plist'], /NSHealthShareUsageDescription/);
  assert.match(files['Watch-Info.plist'], /NSHealthUpdateUsageDescription/);
  assert.match(files['Watch-Info.plist'], /workout-processing/);
  assert.doesNotMatch(JSON.stringify(project) + Object.values(files).join(''), /application-groups|associated-domains|nfc/);
});

test('todas as fontes dos três modos existem e não incluem outros módulos', () => {
  for (const variant of ['iphone', 'watch', 'health']) {
    const { project } = make(variant);
    for (const target of Object.values(project.targets)) {
      for (const source of target.sources) assert.ok(existsSync(resolve(root, 'build', variant, source.path)), source.path);
    }
  }
});

test('rejeita parâmetros que poderiam corromper identificadores ou o projeto', () => {
  for (const variant of ['all', '../health', '']) assert.throws(() => make(variant));
  assert.throws(() => specification('watch', root, { ...config, bundleId: 'inválido' }));
  assert.throws(() => specification('watch', root, { ...config, buildNumber: '1; comando' }));
  assert.throws(() => specification('watch', root, { ...config, buildNumber: '0' }));
  const escaped = plist({ title: '<tag>&"' });
  assert.match(escaped, /&lt;tag&gt;&amp;&quot;/);
});
