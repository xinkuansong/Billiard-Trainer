"""Retain actual changes and every original publication. Only the guarded page route changes."""
from patch import sub
fields={
    'bankAlternatives':'bankAlternatives.isEmpty && newValue.isEmpty',
    'bankAlternativeIndex':'bankAlternativeIndex == newValue',
    'cutAngleDeg':'cutAngleDeg?.bitPattern == newValue?.bitPattern',
    'cuePocketed':'cuePocketed == newValue',
    'objectPocketed':'objectPocketed == newValue',
    'statusText':'statusText.utf8.elementsEqual(newValue.utf8)'
}
def equal(s):
    for field,check in fields.items():
        start=s.index('    @Published private(set) var '+field)
        end=s.index('\n',start)
        s=s[:end]+''' {
        willSet { dailyAimUpdatePending = isAimTableDragging && '''+check+''' }
        didSet { dailyAimUpdatePending = false }
    }'''+s[end:]
    return s
def measures(s):
    s=sub(s,'var counts52 = [0, 0, 0]','var counts52 = [Int](repeating: 0, count: 9)')
    for i,(field,check) in enumerate(fields.items(),3):
        key='willSet { dailyAimUpdatePending = isAimTableDragging && '+check+' }\n        didSet { dailyAimUpdatePending = false }'
        s=sub(s,key,key.replace(' && '+check+' }',' && '+check+'; flip52 = '+str(i)+' }').replace('Pending = false }','Pending = false; flip52 = 0 }'))
    return s
