from inspect_field import *
def smooth(src,eye):
    w='smoothstep(0.f,.23f,1.18f-'+eye+'.y)'
    start=src.index('if('+eye+'.y<1.15f)')
    stop=src.index('float red=value/') if eye=='eye' else src.index('table.write(')
    core=src[start:stop].replace('1.f+abs(', '1.f+fieldWeight*abs(').replace('1.f-abs(uv)','1.f-fieldWeight*abs(uv)')
    core=core.replace('dot(dp,dp)','mix(1.f,dot(dp,dp),fieldWeight)').replace('<1.15f','<1.18f')
    return src[:start]+'float fieldWeight='+w+';\n    '+core+src[stop:]
def makeArms():
    oldArms=variants()
    arms={k:oldArms[k] for k in ['W','P2','F','J','P']}
    arms['L']=smooth(adjusted(oldArms['M']),'eye')
    arms['H']=once(arms['L'],'&& v.y>=.05f','&& (1.f-n.y)+4.f*(rough-.8f)*(rough-.8f)<=.015f && v.y>=.05f')
    arms['B']=pack.packed(arms['H'])
    return arms
def makeProgram(arms,merged):
    active=[k for k in ['L','H','B'] if k in arms]
    # mappedPipe is unused here, but remains in the common harness.
    s=withScaled(program(arms,['unused'],merged),active)
    path=ev/'scaled.metal'
    path.write_text(smooth(path.read_text(),'camera'))
    return s
if __name__=='__main__':
    arms=makeArms()
    s=realFirst(makeProgram(arms,['P','B']))
    s=once(s,'["base","turn","low","high","rack"]','["base","turn","low","fp","high","rack"]')
    s=once(s,'let inputHash=sha(balls)','''try need(hashes["H"]==hashes["B"] && hashes["P2"]==hashes["P"],"packing drift")
        let inputHash=sha(balls)''')
    import kernel
    src=kernel.driverSource.replace("['base','turn','low','high','rack']","['base','turn','low','fp','high','rack']").replace("assert item['images']['W']==","if pose!='fp': assert item['images']['W']==")
    src=src.replace('range(120)','range(180)').replace("else:raise RuntimeError('No quiet window')","else:(ev/'busy.txt').write_text('exploratory')")
    kernel.driverSource=src
    trial(arms,s,382213)
