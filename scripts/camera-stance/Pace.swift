                        // Scale only after the original path and clock profile are chosen.
                        let aScale: Double = down ? 0.90 / 0.66 : 0.85 / 0.61
                        let bScale: Double = down ? 1.15 / 0.66 : 1.05 / 0.61
                        #if targetEnvironment(simulator)
                        let scale: Double
                        switch UserDefaults.standard.string(forKey: "stancePace") {
                        case "A": scale = aScale
                        case "B": scale = bScale
                        case "C": scale = down ? 1.40 / 0.66 : 1.30 / 0.61
                        default: scale = 1
                        }
                        #else
                        let scale = bScale
                        #endif
                        seconds *= scale
                        ramp = ramp.map { $0 * scale }
