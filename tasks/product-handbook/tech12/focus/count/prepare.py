"""Generate an isolated V57 host. Never edit the supplied source in place."""
from hashlib import sha256
from pathlib import Path
import sys

if len(sys.argv) != 3:
    raise SystemExit("usage: prepare.py RootView.swift NEW_OUTPUT")
source, output = map(Path, sys.argv[1:])
original = source.read_bytes()
if sha256(original).hexdigest() != "14d6fb2c3b179988998ead696993b778e29c0b081009c6c427835ab79633fc48":
    raise SystemExit("RootView.swift changed, review fixture before generating")
if output.resolve() == source.resolve() or output.is_symlink() or output.exists():
    raise SystemExit("output must be a new path")
text = original.decode()
start = text.index("/// Explicit UI-test host with its own in-memory container.")
end = text.index("\n#endif", start)
host = text[start:end]


def replace(old, new, occurrences=1):
    global host
    if host.count(old) != occurrences:
        raise SystemExit(f"unexpected V57 anchor: {old!r}")
    host = host.replace(old, new)


replace(host[:host.index("private struct V57PracticeCountFixtureHost: View {")],
        "/// Use the app's disposable store, active reader and offline fixture identity.\n")
replace("    @State private var container = ModelContainerFactory.makeInMemoryContainer()",
        r"""    @Environment(\.modelContext) private var context
    @EnvironmentObject private var identity: CurrentOwnerContext""")
replace('    private let owner = "guest:v57-library-fixture"',
        "    private var owner: String { identity.ownerKey }")
replace("""        .modelContainer(container)
        .task {
            guard session == nil else { return }""",
        """        .task(id: owner) {
            let process = ProcessInfo.processInfo
            guard process.arguments.contains("-v50.inMemoryStore"),
                  process.arguments.contains("-v53.authenticatedProfileFixture"),
                  process.arguments.contains("-profile.fixtureOffline"),
                  let id = process.environment["CUEPHYS_ACCOUNT_FIXTURE_ID"], !id.isEmpty else {
                failure = "缺少隔离内存库或离线测试身份"
                return
            }
            guard owner == OwnerKey.account(id) else {
                if session != nil { failure = "测试身份已变化" }
                return
            }
            router.selectedTab = .drillLibrary
            guard session == nil else { return }""")
replace("        let context = container.mainContext\n", "", 2)
replace("container.mainContext.", "context.", 3)
replace("guard let session else", "guard let session, session.ownerKey == owner else")
replace("guard let entry = session?.drillEntries.last else { return }",
        """guard let session, session.ownerKey == owner, let entry = session.drillEntries.last else {
            failure = "未找到当前身份的动作条目"
            return
        }""")
replace('Button("保存动作条目", action: appendEntry)',
        'Button("保存动作条目", action: appendEntry)\n                            .disabled(session == nil)')
result = (text[:start] + host + text[end:]).encode()
output.parent.mkdir(parents=True, exist_ok=True)
with output.open("xb") as stream:
    stream.write(result)
