    // Injected only into the actor in a disposable simulator snapshot.
    private var catalogProbeFired = false
    private func firstCatalogFault() async throws -> Bool {
        let flags = ProcessInfo.processInfo.arguments
        guard !catalogProbeFired, flags.contains("-catalogProbe") else { return false }
        catalogProbeFired = true
        if flags.contains("-catalogStall") {
            // Simulate a provider that acknowledges cancellation only after returning.
            await withCheckedContinuation { waiter in
                DispatchQueue.global().asyncAfter(deadline: .now() + 22) { waiter.resume() }
            }
            throw URLError(.timedOut)
        }
        if flags.contains("-catalogThrow") { throw URLError(.notConnectedToInternet) }
        if flags.contains("-catalogEmpty") { return true }
        preconditionFailure("Catalog probe missing a case")
    }
