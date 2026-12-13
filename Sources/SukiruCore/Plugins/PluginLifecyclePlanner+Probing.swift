import Foundation

extension PluginLifecyclePlanner {
    struct LifecycleProbePlan {
        let actions: [String]
        let target: (String) -> String
        let probe: ((String) throws -> Void)?
        let skipsProbe: (PluginLifecycleRequest) -> Bool

        init(
            actions: [String], target: @escaping (String) -> String,
            probe: ((String) throws -> Void)?,
            skipsProbe: @escaping (PluginLifecycleRequest) -> Bool = { _ in false }
        ) {
            self.actions = actions
            self.target = target
            self.probe = probe
            self.skipsProbe = skipsProbe
        }
    }

    func probedCapabilities(
        host: PluginHost, version: String, plan: LifecycleProbePlan,
        limitation: (PluginLifecycleRequest) -> String?
    ) -> PluginLifecycleCapabilities {
        var native: [String] = []
        var limits: [String: String] = [:]
        for action in plan.actions where action != "disable-local" {
            let request = PluginLifecycleRequest(
                host: host, action: action, target: plan.target(action), scope: "user",
                scopeRoot: environment.home)
            if let limit = limitation(request) {
                limits[action] = limit
            } else if plan.skipsProbe(request) {
                native.append(action)
            } else if let probe = plan.probe {
                do {
                    try probe(action)
                    native.append(action)
                } catch { limits[action] = error.localizedDescription }
            } else {
                native.append(action)
            }
        }
        return PluginLifecycleCapabilities(
            host: host, version: version, nativeCandidates: native, limits: limits)
    }
}
