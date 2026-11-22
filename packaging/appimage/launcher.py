import os
import sys

# PyInstaller's Qt hook has finished. Qt's bundled qt.conf supplies its own
# paths; restore the host values before starting any external application.
for key, value in sys._sim_launcher_qt_environment.items():
    if value is None:
        os.environ.pop(key, None)
    else:
        os.environ[key] = value
del sys._sim_launcher_qt_environment

from sim_launcher.ui import main

raise SystemExit(main())
