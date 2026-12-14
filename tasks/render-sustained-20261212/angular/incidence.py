"""New slot lists on the same boundary inputs. Keep the frozen double W control."""
from pathlib import Path
from slots import slots
incidence=True
exec(Path(__file__).with_name('boundary.py').read_text())
