import test from 'node:test';
import assert from 'node:assert/strict';
import { readFileSync, existsSync } from 'node:fs';
import { resolve } from 'node:path';
import { root, specification, plist } from './generate-project.mjs';
import { validateDeviceFamily, validateSupportedPlatform, validateLaunchScreen } from './verify-archive.mjs';

const config = JSON.parse(readFileSync(resolve(root, 'probe.config.json'), 'utf8'));
const make = () => specification('full', resolve(root, 'build/full'), config);

test('um único pacote inclui obrigatoriamente iPhone, Watch e HealthKit', () => {
  const { project, files } = make();
  assert.deepEqual(Object.keys(project.targets).sort(), ['GymProbe', 'GymProbeUITests', 'GymProbeWatch']);
  assert.equal(project.targets.GymProbeWatch.settings.base.PRODUCT_BUNDLE_IDENTIFIER, `${config.bundleId}.watchkitapp`);
  assert.match(files['Watch-Info.plist'], new RegExp(`<key>WKCompanionAppBundleIdentifier</key><string>${config.bundleId.replaceAll('.', '\\.')}</string>`));
  assert.deepEqual(project.targets.GymProbe.dependencies[0].copy, {
    destination: 'productsDirectory', subpath: '$(CONTENTS_FOLDER_PATH)/Watch'
  });
  assert.match(project.targets.GymProbe.settings.base.SWIFT_ACTIVE_COMPILATION_CONDITIONS, /HAS_WATCH_COMPANION/);
  assert.match(project.targets.GymProbeWatch.settings.base.SWIFT_ACTIVE_COMPILATION_CONDITIONS, /HEALTH_PROBE/);
  assert.equal(project.schemes.GymProbe.build.targets.GymProbe, 'all');
});

test('HealthKit está declarado apenas no Watch e inclui descrições de acesso', () => {
  const { project, files } = make();
  assert.equal(project.targets.GymProbe.settings.base.CODE_SIGN_ENTITLEMENTS, undefined);
  assert.equal(project.targets.GymProbeWatch.settings.base.CODE_SIGN_ENTITLEMENTS, 'Watch.entitlements');
  assert.match(files['Watch.entitlements'], /<key>com.apple.developer.healthkit<\/key><true\/>/);
  assert.match(files['Watch-Info.plist'], /NSHealthShareUsageDescription/);
  assert.match(files['Watch-Info.plist'], /NSHealthUpdateUsageDescription/);
  assert.match(files['Watch-Info.plist'], /workout-processing/);
  assert.doesNotMatch(JSON.stringify(project) + Object.values(files).join(''), /application-groups|associated-domains|nfc/);
});

test('fontes existem e versões coincidem nos dois dispositivos', () => {
  const { project, files } = make();
  for (const target of Object.values(project.targets)) {
    for (const source of target.sources) assert.ok(existsSync(resolve(root, 'build/full', source.path)), source.path);
  }
  for (const name of ['Phone-Info.plist', 'Watch-Info.plist']) {
    assert.ok(files[name].includes(`<key>CFBundleShortVersionString</key><string>${config.version}</string>`));
    assert.ok(files[name].includes(`<key>CFBundleVersion</key><string>${config.buildNumber}</string>`));
  }
});

test('rejeita variantes parciais e parâmetros inválidos', () => {
  for (const variant of ['iphone', 'watch', 'health', '../full', '']) assert.throws(() => specification(variant, root, config));
  assert.throws(() => specification('full', root, { ...config, bundleId: 'inválido' }));
  assert.throws(() => specification('full', root, { ...config, buildNumber: '1; comando' }));
  assert.throws(() => specification('full', root, { ...config, buildNumber: '0' }));
  assert.match(plist({ title: '<tag>&"' }), /&lt;tag&gt;&amp;&quot;/);
});

test('workflow distribui um IPA completo sem escolha de variantes', () => {
  const workflow = readFileSync(resolve(root, '.github/workflows/ios-probe.yml'), 'utf8');
  assert.doesNotMatch(workflow, /inputs\.variant|matrix:|PROBE_VARIANT/);
  assert.match(workflow, /GymApp-unsigned\.ipa/);
  assert.match(workflow, /github\.event\.repository\.private == false/);
});

test('shell Capacitor exige o storyboard usado pelo plugin SplashScreen', () => {
  const { files } = make();
  assert.match(files['Phone-Info.plist'], /<key>UILaunchStoryboardName<\/key><string>LaunchScreen<\/string>/);
  const storyboard = readFileSync(resolve(root, 'Fork/NativeShell/LaunchScreen.storyboard'), 'utf8');
  assert.match(storyboard, /launchScreen="YES"/);
  assert.match(storyboard, /initialViewController="gym-launch-controller"/);
  assert.throws(() => validateLaunchScreen({ GymAppFrontend: 'opengym', UILaunchStoryboardName: 'LaunchScreen' }, root), /SplashScreen/);
  assert.doesNotThrow(() => validateLaunchScreen({ GymAppFrontend: 'native' }, root));
  assert.doesNotThrow(() => validateLaunchScreen({ GymAppFrontend: 'opengym', WKApplication: true }, root));
});

test('testes UI estão isolados do esquema de arquivo e executam um percurso no simulador', () => {
  const { project } = make();
  assert.deepEqual(Object.keys(project.schemes.GymProbe.build.targets), ['GymProbe']);
  assert.equal(project.targets.GymProbeUITests.type, 'bundle.ui-testing');
  assert.equal(project.targets.GymProbeUITests.settings.base.TEST_TARGET_NAME, 'GymProbe');
  assert.equal(project.targets.GymProbeUITests.settings.base.SKIP_INSTALL, 'YES');
  assert.equal(project.schemes.GymProbeUITests.test.targets[0].name, 'GymProbeUITests');
  const workflow = readFileSync(resolve(root, '.github/workflows/ios-probe.yml'), 'utf8');
  assert.match(workflow, /-scheme GymProbeUITests/);
  assert.match(workflow, /UITests\.xcresult/);
  assert.doesNotMatch(workflow, /-sdk\s+iphonesimulator/);
  assert.match(workflow, /build-for-testing/);
  assert.match(workflow, /test-without-building/);
  assert.ok(workflow.indexOf('Disponibilizar IPA unico antes') < workflow.indexOf('Preparar e iniciar simulador'));
  assert.doesNotMatch(workflow, /^\s+build\/full\/(?:Archive|UITests)\.xcresult\s*$/m);
});

test('UIDeviceFamily é gerada pelo Xcode e verificada como array de inteiros', () => {
  const { project, files } = make();
  assert.equal(project.targets.GymProbe.settings.base.TARGETED_DEVICE_FAMILY, '1');
  assert.equal(project.targets.GymProbeWatch.settings.base.TARGETED_DEVICE_FAMILY, '4');
  assert.doesNotMatch(files['Phone-Info.plist'] + files['Watch-Info.plist'], /<key>UIDeviceFamily<\/key>/);
  assert.doesNotThrow(() => validateDeviceFamily({ UIDeviceFamily: [1] }, 1, 'iPhone'));
  assert.doesNotThrow(() => validateDeviceFamily({ UIDeviceFamily: [4] }, 4, 'Watch'));
  for (const invalid of [undefined, '4', 4, ['4'], [1], [4, '1']]) {
    assert.throws(() => validateDeviceFamily({ UIDeviceFamily: invalid }, 4, 'Watch'));
  }
  assert.match(plist({ family: [4], factor: 1.5 }), /<key>family<\/key><array><integer>4<\/integer><\/array>/);
  assert.match(plist({ factor: 1.5 }), /<real>1.5<\/real>/);
  assert.throws(() => plist({ invalid: Number.NaN }));
  assert.doesNotThrow(() => validateSupportedPlatform({ CFBundleSupportedPlatforms: ['WatchSimulator'] }, 'WatchSimulator', 'Watch'));
  assert.throws(() => validateSupportedPlatform({ CFBundleSupportedPlatforms: ['iPhoneSimulator'] }, 'WatchSimulator', 'Watch'));
  assert.throws(() => validateSupportedPlatform({}, 'WatchSimulator', 'Watch'));
});
