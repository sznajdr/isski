"""py -m pytest scripts/pdfdiag/tests -q adds scripts/ to sys.path via conftest."""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.dirname(os.path.dirname(os.path.abspath(__file__)))))
