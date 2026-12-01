"""Run existing offline suites without installing dependencies or running studies."""
import argparse
import os
from pathlib import Path
import shutil
import subprocess
import sys


def default_rscript():
    configured = os.environ.get('ISSKI_RSCRIPT')
    if configured:
        return configured
    found = shutil.which('Rscript') or shutil.which('Rscript.exe')
    if found:
        return found
    return str(Path(os.environ.get('LOCALAPPDATA', '')) / 'Programs/R/R-4.3.3/bin/Rscript.exe')


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument('--rscript', default=default_rscript())
    args = parser.parse_args()
    root = Path(__file__).resolve().parents[1]
    commands = [
        [args.rscript, '-e', "testthat::test_dir('tests/testthat', stop_on_failure = TRUE)"],
        [sys.executable, '-m', 'pytest', 'scripts/or_pdf/tests', 'scripts/pdfdiag/tests', 'scripts/test_batch2_speed.py', '-q'],
    ]
    for command in commands:
        try:
            subprocess.run(command, cwd=root, check=True)
        except FileNotFoundError:
            print('Runtime not found. Use --rscript to select Rscript.', file=sys.stderr)
            return 1
        except subprocess.CalledProcessError as error:
            return error.returncode or 1
    print('All offline R and Python checks passed.')
    return 0


if __name__ == '__main__':
    sys.exit(main())
