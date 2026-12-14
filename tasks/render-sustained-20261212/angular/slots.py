"""Per-fragment ball incidence retained through the loss integral, no texture or history."""
from angular_variants import sub
from special import fastColumns

def slots(v,packed):
    v=fastColumns(v) if packed else v
    v=sub(v,'uint activeCols=', 'uint4 byColumn=uint4(0u);\nuint activeCols=')
    if packed:
        v=sub(v,'float4 ball=contactUniforms.contactBalls[ctz(pending)];',
              'uint slot=ctz(pending);float4 ball=contactUniforms.contactBalls[slot];')
        v=sub(v,'activeCols|=bits<<(4u*halfIndex);','''activeCols|=bits<<(4u*halfIndex);
            byColumn|=select(uint4(0u),uint4(1u<<(slot+16u*halfIndex)),possible);''')
    else:
        v=sub(v,'float4 ball=contactUniforms.contactBalls[ctz(pending)];',
              'uint slot=ctz(pending);float4 ball=contactUniforms.contactBalls[slot];')
        v=sub(v,'contributes=contributes || q*J<=B*B+1.e-7f;','''bool hit=q*J<=B*B+1.e-7f;
            contributes=contributes || hit;
            byColumn[ix&3]|=uint(hit)<<(slot+(ix>=4?16u:0u));''')
    v=sub(v,'uint remaining=shadowMask;', '''uint remaining=domain?((byColumn[ix&3]>>(ix>=4?16u:0u))&65535u):shadowMask;''')
    return v
