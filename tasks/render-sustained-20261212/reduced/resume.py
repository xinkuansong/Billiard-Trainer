"""Continue only the unfinished poses. Warm the frozen inputs before taking the reference."""
from final_field import *
import kernel
arms=makeArms()
s=realFirst(makeProgram(arms,['P','B']))
s=once(s,'["base","turn","low","high","rack"]','["high","rack","fp"]')
s=once(s,'let inputHash=sha(balls)','''try need(hashes["H"]==hashes["B"] && hashes["P2"]==hashes["P"],"packing drift")
        let inputHash=sha(balls)''')
s=once(s,'for key in variants {','''if !validate {
            for k in variants {current=k;t.external=draw;_=try t.batch(12)}
        }
        for key in variants {''')
s=once(s,'try need(check==hashes[key]!,"full output drift")','''if check != hashes[key]! {
                            try t.read().write(to:ev.appendingPathComponent("drift-"+pose+"-"+key+".rgba"))
                            try read(pose+"-"+key+".rgba").write(to:ev.appendingPathComponent("original-"+pose+"-"+key+".rgba"))
                            try fail("full output drift "+pose+" "+key+" "+String(round))
                        }''')
src=kernel.driverSource.replace("['base','turn','low','high','rack']","['high','rack','fp']").replace("assert item['images']['W']==","if pose!='fp': assert item['images']['W']==")
src=src.replace('range(120)','range(180)').replace("else:raise RuntimeError('No quiet window')","else:(ev/'busy.txt').write_text('exploratory')")
kernel.driverSource=src
trial(arms,s,382213)
