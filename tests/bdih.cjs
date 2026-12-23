// Run BDIH's release matcher, manifest parser and env merger without Electron.
const assert = require('node:assert/strict');
const fs = require('node:fs');
const path = require('node:path');
const root = path.resolve(process.argv[2] || '../BDIH-Launcher');
const ts = require(path.join(root, 'node_modules/typescript'));
const read = name => fs.readFileSync(path.join(root, 'src', name + '.ts'), 'utf8');
function load(source, imports = {}, fetch) {
  const out = ts.transpileModule(source, { compilerOptions: {
    module: ts.ModuleKind.CommonJS, target: ts.ScriptTarget.ES2022
  }}).outputText;
  const exports = {};
  Function('exports', 'require', 'fetch', out)(exports, key => {
    assert(key in imports, key);
    return imports[key];
  }, fetch);
  return exports;
}
const raw = fs.readFileSync(process.argv[3] || 'metadata/bdhi-launcher-options.crossover-26.1.0-v2.json', 'utf8');
const utils = load(read('Common/Util/WineLauncherOptions'));
const manifest = utils.parse_wine_launcher_options_manifest(raw);
const options = manifest.groups.flatMap(g => g.options);
assert.equal(new Set(options.map(o => o.name)).size, options.length);
const option = options.find(o => o.name === 'WINEMAC_EXCLUDE_NOTCH');
const vulkan = options.find(o => o.name === 'WINE_ENABLE_BUNDLED_VULKAN');
assert.equal(vulkan.default, '1');
assert.equal(option.owner, 'wine-patch');
assert.deepEqual(option.scope, ['prefix', 'process']);
assert.equal(option.ui, 'toggle');
assert.deepEqual(option.values, ['0','1']);
assert.equal(option.default, '0');
assert.equal(option.restartWineserver, true);
assert.equal(manifest.capabilities.bdihProcessTelemetry.protocol, 1);
const launch = load(read('Common/Util/LaunchOptions'), {
  '../Constant/DxmtGpuPresets': load(read('Common/Constant/DxmtGpuPresets'))
});
const manager = read('Main/Manager/BottleExecutionManager');
const functions = ts.createSourceFile('manager.ts', manager, ts.ScriptTarget.Latest, true).statements
  .filter(s => ts.isFunctionDeclaration(s) && ['apply_launch_options_to_env','set_boolean_env','set_number_env','set_dxmt_config','set_dxmt_gpu_identity'].includes(s.name?.text));
assert.equal(functions.length, 5);
const merger = load(functions.map(s => 'export ' + s.getText()).join('\n'));
for (const value of [undefined,'0','1']) {
  const env = {};
  utils.apply_wine_launcher_options_manifest_defaults(env, manifest);
  const opts = launch.resolve_launch_options_for_app(undefined, {
    presetId: 'steam', environmentVariables: value ? [{ name: option.name, value }, { name: vulkan.name, value }] : []
  });
  merger.apply_launch_options_to_env(env, launch.filter_launch_options_by_manifest(opts, manifest));
  assert.equal(env[option.name], value ?? '0');
  assert.equal(env[vulkan.name], value ?? '1');
  console.log('BDIH', value ?? 'default', '=>', option.name, env[option.name], vulkan.name, env[vulkan.name]);
}
const flavor = process.argv[5] || 'wine-crossover-26.1.0-v2';
const assets = ['.tar.gz.sha256','.json','.tar.gz'].map(ext => ({
  name: flavor + ext, browser_download_url: 'https://example.invalid/' + flavor + ext
}));
const catalog = load(read('Main/Runtime/GitHubReleaseCatalog'), {}, async () => ({
  ok: true, json: async () => [{ tag_name: flavor, prerelease: true, assets }]
}));
catalog.fetch_github_release_catalog('', 'bdih-wine').then(([item]) => {
  assert.equal(item.metadataUrl, assets[1].browser_download_url);
  assert.equal(item.downloadUrl, assets[2].browser_download_url);
  console.log('BDIH prerelease asset + metadata OK');
});
if (process.argv[4]) {
  const runtime = read('Main/Manager/WineManager');
  const names = ['find_wine_runtime_root', 'collect_wine_runtime_candidates', 'is_wine_runtime_root',
    'is_directory', 'is_executable_file', 'read_wine_launcher_options_metadata', 'wine_runtime_manifest_candidates'];
  const declarations = ts.createSourceFile('wine.ts', runtime, ts.ScriptTarget.Latest, true).statements
    .filter(s => ts.isFunctionDeclaration(s) && names.includes(s.name?.text));
  assert.equal(declarations.length, names.length);
  const api = load(`const path = require("path");
    const {existsSync, readdirSync, statSync, readFileSync} = require("fs");
    const {parse_wine_launcher_options_manifest} = require("parser");
    ` + declarations.map(s => 'export ' + s.getText()).join('\n'), {path, fs, parser: utils});
  const dir = api.find_wine_runtime_root(process.argv[4]);
  assert(dir && path.basename(dir) === flavor, dir);
  assert.deepEqual(api.read_wine_launcher_options_metadata(dir).manifest, manifest);
  console.log('BDIH runtime detection + internal metadata OK');
}
