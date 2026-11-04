"""Run unchanged production sources with cached Flutter dependencies, in temp."""
import json
import os
from pathlib import Path
import shutil
import subprocess
import sys
import tempfile

app = Path(__file__).resolve().parents[1] / 'app'
with tempfile.TemporaryDirectory(prefix='pipocket-lifecycle-') as directory:
    root = Path(directory)
    shutil.copytree(app / 'lib', root / 'lib')
    shutil.copytree(app / 'test/runtime', root / 'test/runtime')
    (root / '.dart_tool').mkdir()
    config = json.loads((app / '.dart_tool/package_config.json').read_text())
    for package in config['packages']:
        if package['name'] == 'pipocket':
            package['rootUri'] = root.as_uri() + '/'
    (root / '.dart_tool/package_config.json').write_text(json.dumps(config))
    shutil.copyfile(app / '.dart_tool/package_graph.json', root / '.dart_tool/package_graph.json')
    (root / 'pubspec.yaml').write_text('name: pipocket\nenvironment:\n  sdk: ^3.13.4\ndependencies:\n  flutter:\n    sdk: flutter\ndev_dependencies:\n  flutter_test:\n    sdk: flutter\nflutter:\n  uses-material-design: true\n')
    command = ['F:/flutter-sdk/bin/flutter.bat', '--no-version-check', 'test',
               '--no-pub', '--reporter', 'expanded', '--timeout=30s',
               'test/runtime', *sys.argv[1:]]
    print('COMMAND:', subprocess.list2cmdline(command), flush=True)
    result = subprocess.run(command, cwd=root,
                            env={**os.environ, 'CI': 'true', 'FLUTTER_SUPPRESS_ANALYTICS': 'true'})
print('TEMP_CLEANED', flush=True)
raise SystemExit(result.returncode)
