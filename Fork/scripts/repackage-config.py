"""Configuration-only repair of GymApp's own unsigned build 15; never signs an app."""
import argparse
import copy
import hashlib
import json
import plistlib
import re
import subprocess
import zipfile
from datetime import datetime, timezone
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
BASE_COMMIT = '40b35d484cb85a6726a7951a023cdb6d56ce4de2'
BASE_SHA256 = 'aea85a96435707224d6e20cbee8bec1b072bb16b6a65ef2401b1a550d4d5711f'
PHONE = 'Payload/GymProbe.app/'
WATCH = PHONE + 'Watch/GymProbeWatch.app/'
SOURCE = PHONE + 'public/gymapp-corresponding-source/'
APP_ID = 'com.brunoffcabrita98.gymapp.probe'


def encoded(value):
    return (json.dumps(value, ensure_ascii=False, indent=2) + '\n').encode('utf-8')


def patch_config(original):
    config = copy.deepcopy(original)
    if config.get('appId') != APP_ID:
        raise ValueError('Unexpected app identity')
    classes = config.get('packageClassList', [])
    if classes.count('SplashScreenPlugin') != 1 or 'FilesystemPlugin' not in classes:
        raise ValueError('Unexpected native plugin manifest')
    config['packageClassList'] = [name for name in classes if name != 'SplashScreenPlugin']
    config.get('plugins', {}).pop('SplashScreen', None)
    return config


def patch_info(original, bundle_id, family, build):
    info = copy.deepcopy(original)
    if (info.get('CFBundleIdentifier') != bundle_id or info.get('UIDeviceFamily') != [family]
            or info.get('CFBundleVersion') != '15' or info.get('CFBundleShortVersionString') != '0.3.0'):
        raise ValueError('Unexpected original app version or device family')
    info['CFBundleVersion'] = build
    if family == 1:
        # iOS's native launch-screen dictionary works without Capacitor's optional splash plugin.
        info.pop('UILaunchStoryboardName', None)
        info['UILaunchScreen'] = {}
    return info


def git(*args):
    return subprocess.check_output(['git', '-c', f'safe.directory={ROOT.as_posix()}', *args],
                                   cwd=ROOT, text=True).strip()


def repair(input_path, output_path, build, source_commit):
    if not re.fullmatch(r'[1-9][0-9]*', build) or int(build) <= 15:
        raise ValueError('Build must be an integer greater than 15')
    if not re.fullmatch(r'[0-9a-f]{40}', source_commit) or git('rev-parse', 'HEAD') != source_commit:
        raise ValueError('Source commit must match the current checkout')
    if git('diff', '--name-only', 'HEAD', '--', 'Native', 'Fork'):
        raise ValueError('Commit the source changes before packaging')
    paths = ['Native', 'Fork/NativeShell/*.swift', 'Fork/Web', 'Fork/patches']
    if git('diff', '--name-only', BASE_COMMIT, source_commit, '--', *paths):
        raise ValueError('Native code or frontend changed: a new compilation is required')
    with input_path.open('rb') as stream:
        if hashlib.file_digest(stream, 'sha256').hexdigest() != BASE_SHA256:
            raise ValueError('Input is not the verified unsigned GymApp build 15')
    if output_path.exists():
        raise ValueError('Output already exists; choose a fresh output path')
    output_path.parent.mkdir(parents=True, exist_ok=True)
    temporary = output_path.with_suffix('.tmp.ipa')
    if temporary.exists():
        raise ValueError('Temporary output already exists')
    now = datetime.now(timezone.utc).isoformat()
    with zipfile.ZipFile(input_path) as original:
        names = original.namelist()
        if len(names) != len(set(names)):
            raise ValueError('Duplicate ZIP member')
        if any(name.startswith(PHONE + '_CodeSignature/') or name.startswith(WATCH + '_CodeSignature/') for name in names):
            raise ValueError('Only the original unsigned application is accepted')
        metadata = json.loads(original.read('build-metadata.json'))
        if metadata.get('signed') is not False or metadata.get('commit') != BASE_COMMIT or metadata.get('build') != '15':
            raise ValueError('Unexpected compilation provenance')
        config = patch_config(json.loads(original.read(PHONE + 'capacitor.config.json')))
        changes = {PHONE + 'capacitor.config.json': encoded(config)}
        for prefix, bundle_id, family in [(PHONE, APP_ID, 1), (WATCH, APP_ID + '.watchkitapp', 4)]:
            info = patch_info(plistlib.loads(original.read(prefix + 'Info.plist')), bundle_id, family, build)
            changes[prefix + 'Info.plist'] = plistlib.dumps(info, fmt=plistlib.FMT_BINARY, sort_keys=False)
        metadata.update(commit=source_commit, build=build, packagedAt=now,
                        packagingMethod='configuration-only; native executables unchanged',
                        nativeCompiledCommit=BASE_COMMIT,
                        sourceURL=f'https://github.com/brunoffcabrita98/gymapp-device-probe/tree/{source_commit}',
                        repackagedFrom={'build': '15', 'ipaSHA256': BASE_SHA256, 'workflowRun': 52150454178},
                        disabledOptionalPlugins=['SplashScreenPlugin'], uiValidated=False)
        changes['build-metadata.json'] = encoded(metadata)
        changes[PHONE + 'public/gymapp-package.json'] = encoded(metadata)
        for tracked in git('ls-files', '--', 'Fork').splitlines():
            path = ROOT / tracked
            changes[SOURCE + path.relative_to(ROOT / 'Fork').as_posix()] = path.read_bytes()
        try:
            with zipfile.ZipFile(temporary, 'w', compression=zipfile.ZIP_DEFLATED) as repaired:
                for member in original.infolist():
                    # Preserve Unix modes, symlinks, timestamps and every untouched file's bytes.
                    repaired.writestr(copy.copy(member), changes.pop(member.filename, original.read(member.filename)))
                for name, contents in changes.items():
                    member = zipfile.ZipInfo(name)
                    member.create_system = 3
                    member.external_attr = 0o100644 << 16
                    member.compress_type = zipfile.ZIP_DEFLATED
                    repaired.writestr(member, contents)
            with zipfile.ZipFile(temporary) as repaired:
                changed = []
                media = 0
                for member in original.infolist():
                    before, after = original.read(member.filename), repaired.read(member.filename)
                    if before != after:
                        changed.append(member.filename)
                        allowed = {PHONE + 'Info.plist', WATCH + 'Info.plist', PHONE + 'capacitor.config.json', 'build-metadata.json'}
                        if member.filename not in allowed and not member.filename.startswith(SOURCE):
                            raise ValueError('Unexpected changed file: ' + member.filename)
                    if '/public/exercise-media/' in member.filename and member.filename.endswith(('.webp', '.mp4')):
                        media += 1
                        if before != after:
                            raise ValueError('Exercise media changed')
                    if member.external_attr != repaired.getinfo(member.filename).external_attr:
                        raise ValueError('File permissions changed')
                if media != 13108:
                    raise ValueError('Unexpected media count')
                for binary, path in zip(metadata['binaries'], [PHONE + 'GymProbe', WATCH + 'GymProbeWatch']):
                    if hashlib.sha256(repaired.read(path)).hexdigest() != binary['sha256']:
                        raise ValueError('Executable changed')
                manifest = json.loads(repaired.read(PHONE + 'capacitor.config.json'))
                if 'SplashScreenPlugin' in manifest['packageClassList']:
                    raise ValueError('Optional native splash remains active')
                for prefix in [PHONE, WATCH]:
                    if plistlib.loads(repaired.read(prefix + 'Info.plist'))['CFBundleVersion'] != build:
                        raise ValueError('App versions differ')
            temporary.replace(output_path)
        except Exception:
            temporary.unlink(missing_ok=True)
            raise
    with output_path.open('rb') as stream:
        digest = hashlib.file_digest(stream, 'sha256').hexdigest()
    output_path.with_suffix('.ipa.sha256').write_text(f'{digest}  {output_path.name}\n', encoding='utf-8')
    output_path.with_name('build-metadata.json').write_bytes(encoded(metadata))
    report = {'build': build, 'sourceCommit': source_commit, 'nativeCompiledCommit': BASE_COMMIT,
              'sha256': digest, 'verifiedUnchangedMedia': media, 'verifiedUnchangedBinaries': 2,
              'changedOriginalFiles': changed, 'uiValidated': False}
    output_path.with_name('package-verification.json').write_bytes(encoded(report))
    return report


if __name__ == '__main__':
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('input', type=Path)
    parser.add_argument('output', type=Path)
    parser.add_argument('--build', required=True)
    parser.add_argument('--source-commit', required=True)
    arguments = parser.parse_args()
    print(json.dumps(repair(arguments.input, arguments.output, arguments.build, arguments.source_commit), indent=2))
