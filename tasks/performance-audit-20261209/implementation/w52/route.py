"""One W52 variable. Equal assignments, full-scope guards and all other publications keep W47 behavior."""
from patch import sub
def route(text):
    for name in ('isComputing','isFeasible'):
        key='willSet { dailyAimUpdatePending = '+name+' == newValue }'
        text=sub(text,key,'''willSet {
            // While the table is being adjusted, shotControlsBusy is already true
            // and showsShotComputationStatus is false. consumeDailyAimUpdate()
            // still checks the complete page, camera and closeup scope.
            dailyAimUpdatePending = '''+name+''' == newValue || isAimTableDragging
        }''')
    return text

def counting(s):
    s=sub(s,'    private var dailyAimUpdatePending = false','''    private var dailyAimUpdatePending = false
    private var flip52 = 0
    private(set) var counts52 = [0, 0, 0]''')
    for i,key in enumerate(('isComputing','isFeasible'),1):
        old='dailyAimUpdatePending = '+key+' == newValue || isAimTableDragging'
        s=sub(s,old,old+'\n            flip52 = '+key+' != newValue ? '+str(i)+' : 0')
        a=s.index(old)
        b=s.index('didSet { dailyAimUpdatePending = false }',a)
        s=s[:b]+s[b:].replace('didSet { dailyAimUpdatePending = false }','didSet { dailyAimUpdatePending = false; flip52 = 0 }',1)
    return sub(s,'        if Self.requiresFullAimUpdates { return false }','''        if Self.requiresFullAimUpdates { return false }
        counts52[flip52] += 1''')
