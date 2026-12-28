import { mkdirSync, readFileSync, writeFileSync } from 'node:fs';
import { resolve, relative, dirname } from 'node:path';
import { fileURLToPath } from 'node:url';

export const root = resolve(dirname(fileURLToPath(import.meta.url)), '..');
const xml = value => String(value).replaceAll('&', '&amp;').replaceAll('<', '&lt;')
  .replaceAll('>', '&gt;').replaceAll('"', '&quot;').replaceAll("'", '&apos;');
function plistValue(value) {
  if (typeof value === 'boolean') return value ? '<true/>' : '<false/>';
  if (typeof value === 'number') {
    if (!Number.isFinite(value)) throw new Error('Um valor plist numérico tem de ser finito.');
    return Number.isInteger(value) ? `<integer>${value}</integer>` : `<real>${value}</real>`;
  }
  if (Array.isArray(value)) return `<array>${value.map(plistValue).join('')}</array>`;
  if (value && typeof value === 'object') return `<dict>${Object.entries(value)
    .map(([key, item]) => `<key>${xml(key)}</key>${plistValue(item)}`).join('')}</dict>`;
  return `<string>${xml(value)}</string>`;
}
export const plist = value => `<?xml version="1.0" encoding="UTF-8"?>\n<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n<plist version="1.0">${plistValue(value)}</plist>\n`;

export function specification(variant, directory, config) {
  if (variant !== 'full') throw new Error('O único pacote suportado é full (iPhone, Watch e Saúde).');
  if (!/^[a-zA-Z][a-zA-Z0-9-]*(\.[a-zA-Z][a-zA-Z0-9-]*){2,}$/.test(config.bundleId)) throw new Error('Bundle ID inválido.');
  if (!/^\d+$/.test(config.buildNumber)) throw new Error('buildNumber tem de ser inteiro positivo.');
  if (Number(config.buildNumber) < 1) throw new Error('buildNumber tem de ser positivo.');
  const companion = true;
  const health = true;
  const fork = config.frontend === 'opengym';
  const source = path => relative(directory, resolve(root, path)).replaceAll('\\', '/');
  const baseInfo = {
    CFBundleDisplayName: config.displayName,
    CFBundleDevelopmentRegion: 'pt',
    CFBundleShortVersionString: config.version,
    CFBundleVersion: config.buildNumber,
    CFBundleName: '$(PRODUCT_NAME)',
    CFBundleIdentifier: '$(PRODUCT_BUNDLE_IDENTIFIER)',
    CFBundleExecutable: '$(EXECUTABLE_NAME)',
    CFBundlePackageType: 'APPL',
    ProbeVariant: variant,
    GymAppFrontend: fork ? 'opengym' : 'native'
  };
  const files = {
    'Phone-Info.plist': plist({ ...baseInfo, LSRequiresIPhoneOS: true, UILaunchScreen: {},
      UISupportedInterfaceOrientations: ['UIInterfaceOrientationPortrait'] })
  };
  const targets = {
    GymProbe: {
      type: 'application', platform: 'iOS', deploymentTarget: config.iOS,
      sources: [{ path: source('Native/Shared') }, { path: source('Native/iPhone') }],
      settings: { base: { PRODUCT_BUNDLE_IDENTIFIER: config.bundleId, INFOPLIST_FILE: 'Phone-Info.plist',
        TARGETED_DEVICE_FAMILY: '1', SUPPORTS_MACCATALYST: 'NO', SKIP_INSTALL: 'NO',
        SWIFT_ACTIVE_COMPILATION_CONDITIONS: companion ? '$(inherited) HAS_WATCH_COMPANION' : '$(inherited)' } }
    }
  };
  if (fork) {
    // CocoaPods embeds its frameworks through generated shell phases.
    targets.GymProbe.settings.base.ENABLE_USER_SCRIPT_SANDBOXING = 'NO';
    targets.GymProbe.sources = [
      { path: source('Native/Shared') },
      { path: source('Native/iPhone'), excludes: ['GymProbeApp.swift'] },
      { path: source('Fork/NativeShell') },
      { path: 'public', type: 'folder', buildPhase: 'resources' },
      { path: 'capacitor.config.json', buildPhase: 'resources' }
    ];
    files['Phone-Info.plist'] = plist({ ...baseInfo, LSRequiresIPhoneOS: true, UILaunchStoryboardName: 'LaunchScreen',
      UIApplicationSceneManifest: { UIApplicationSupportsMultipleScenes: false,
        UISceneConfigurations: { UIWindowSceneSessionRoleApplication: [{ UISceneConfigurationName: 'GymApp' }] } },
      NSCameraUsageDescription: 'Ler códigos de alimentos ou de equipamento quando escolher essa função.',
      NSFaceIDUsageDescription: 'Confirmar a sua identidade nas funções que optar por proteger.',
      NSPhotoLibraryAddUsageDescription: 'Guardar uma imagem de resumo quando escolher partilhar o treino.',
      UISupportedInterfaceOrientations: ['UIInterfaceOrientationPortrait'] });
    const frontend = resolve(process.env.OPEN_GYM_SOURCE || resolve(root, 'build/opengym-fork'), 'frontend');
    const pods = relative(directory, resolve(frontend, 'node_modules')).replaceAll('\\', '/');
    const dependencies = [
      ['Capacitor', '@capacitor/ios'], ['CapacitorCordova', '@capacitor/ios'],
      ['AparajitaCapacitorSecureStorage', '@aparajita/capacitor-secure-storage'],
      ['CapacitorMlkitBarcodeScanning', '@capacitor-mlkit/barcode-scanning'],
      ['CapacitorApp', '@capacitor/app'], ['CapacitorFilesystem', '@capacitor/filesystem'],
      ['CapacitorLocalNotifications', '@capacitor/local-notifications'],
      ['CapacitorShare', '@capacitor/share'], ['CapacitorSplashScreen', '@capacitor/splash-screen']
    ];
    files.Podfile = `require_relative '${pods}/@capacitor/ios/scripts/pods_helpers'\nplatform :ios, '${config.iOS}'\nuse_frameworks!\nproject 'GymProbe.xcodeproj'\ntarget 'GymProbe' do\n${dependencies.map(([name, path]) => `  pod '${name}', :path => '${pods}/${path}'`).join('\n')}\nend\npost_install do |installer|\n  assertDeploymentTarget(installer)\n  installer.pods_project.targets.each do |target|\n    target.build_configurations.each do |configuration|\n      configuration.build_settings['IPHONEOS_DEPLOYMENT_TARGET'] = '${config.iOS}'\n      configuration.build_settings['CODE_SIGNING_ALLOWED'] = 'NO'\n    end\n  end\nend\n`;
  }
  if (companion) {
    targets.GymProbe.dependencies = [{ target: 'GymProbeWatch', embed: true, link: false,
      codeSign: false, copy: { destination: 'productsDirectory', subpath: '$(CONTENTS_FOLDER_PATH)/Watch' } }];
    files['Watch-Info.plist'] = plist({ ...baseInfo, WKApplication: true,
      WKCompanionAppBundleIdentifier: config.bundleId, WKWatchOnly: false,
      WKSupportsRunningWithoutiOSApp: false,
      ...(health ? {
        NSHealthShareUsageDescription: 'Ler frequência cardíaca e energia ativa durante o treino iniciado no relógio.',
        NSHealthUpdateUsageDescription: 'Guardar na aplicação Saúde a sessão de treino que decidir concluir.',
        WKBackgroundModes: ['workout-processing']
      } : {}) });
    targets.GymProbeWatch = {
      type: 'application', platform: 'watchOS', deploymentTarget: config.watchOS,
      sources: [{ path: source('Native/Shared') }, { path: source('Native/Watch') }],
      settings: { base: { PRODUCT_BUNDLE_IDENTIFIER: `${config.bundleId}.watchkitapp`,
        INFOPLIST_FILE: 'Watch-Info.plist', TARGETED_DEVICE_FAMILY: '4', SKIP_INSTALL: 'YES',
        SWIFT_ACTIVE_COMPILATION_CONDITIONS: health ? '$(inherited) HEALTH_PROBE' : '$(inherited)',
        ...(health ? { CODE_SIGN_ENTITLEMENTS: 'Watch.entitlements' } : {}) } }
    };
    if (health) files['Watch.entitlements'] = plist({ 'com.apple.developer.healthkit': true,
      'com.apple.developer.healthkit.access': [] });
  }
  targets.GymProbeUITests = {
    type: 'bundle.ui-testing', platform: 'iOS', deploymentTarget: config.iOS,
    sources: [{ path: source('Native/UITests') }],
    dependencies: [{ target: 'GymProbe', link: false, embed: false }],
    settings: { base: { PRODUCT_BUNDLE_IDENTIFIER: `${config.bundleId}.uitests`,
      TEST_TARGET_NAME: 'GymProbe', GENERATE_INFOPLIST_FILE: 'YES',
      TARGETED_DEVICE_FAMILY: '1', SKIP_INSTALL: 'YES' } }
  };
  return { files, project: {
    name: 'GymProbe', options: { minimumXcodeGenVersion: '2.49.1', developmentLanguage: 'pt',
      createIntermediateGroups: true },
    settings: { base: { SWIFT_VERSION: '5.0', SWIFT_STRICT_CONCURRENCY: 'targeted',
      CODE_SIGN_STYLE: 'Automatic', GENERATE_INFOPLIST_FILE: 'NO', ENABLE_USER_SCRIPT_SANDBOXING: 'YES',
      MARKETING_VERSION: config.version, CURRENT_PROJECT_VERSION: config.buildNumber,
      LD_RUNPATH_SEARCH_PATHS: ['$(inherited)', '@executable_path/Frameworks'] } },
    targets, schemes: {
      GymProbe: { build: { targets: { GymProbe: 'all' } },
        run: { config: 'Debug' }, archive: { config: 'Release' } },
      GymProbeUITests: { build: { targets: { GymProbe: 'test', GymProbeUITests: 'test' } },
        run: { config: 'Debug', executable: 'GymProbe' },
        test: { config: 'Debug', targets: [{ name: 'GymProbeUITests', parallelizable: false }],
          language: 'pt', region: 'PT', captureScreenshotsAutomatically: false,
          preferredScreenCaptureFormat: 'screenshots' } }
    }
  } };
}

if (process.argv[1] && resolve(process.argv[1]) === fileURLToPath(import.meta.url)) {
  const variant = process.argv[2] ?? 'full';
  const directory = resolve(root, 'build', variant);
  const config = JSON.parse(readFileSync(resolve(root, 'probe.config.json'), 'utf8'));
  if (process.env.PROBE_BUILD_NUMBER) config.buildNumber = process.env.PROBE_BUILD_NUMBER;
  const { project, files } = specification(variant, directory, config);
  mkdirSync(directory, { recursive: true });
  for (const [name, content] of Object.entries(files)) writeFileSync(resolve(directory, name), content);
  writeFileSync(resolve(directory, 'project.json'), JSON.stringify(project, null, 2) + '\n');
  console.log(`Preparado: build/${variant}/project.json (${config.bundleId}, build ${config.buildNumber})`);
}
