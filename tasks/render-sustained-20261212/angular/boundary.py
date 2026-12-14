"""Two unseen 10-ball streams cross the coverage threshold in both directions."""
from pathlib import Path
src=Path(__file__).with_name('holdout.py').read_text()
a=src.index('                let start:')
b=src.index('                stream[id]',a)
src=src[:a]+'''                let start:Float = frame<12 ? -0.83:-0.735
                let pitch:Float = frame<12 ? 0.25:0.06
                let spacing:Float = frame<12 ? 0.19:0.06
                let x=Float(id/5)*pitch+start+Float(j)*0.05
                let z=Float(id%5-2)*spacing
'''+src[b:]
exec(src.replace('==(frame<12),"selection"','==(j<6),"selection"'))
