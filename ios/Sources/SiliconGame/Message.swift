/// Something the machine has said. It belongs to a stage, so it can wait for the picture of that stage.
public struct Message: Sendable, Equatable { public var text: String, stage: MachineStage }
extension Message {
    private enum Need: Sendable { case step(Int), design, cooler }
    private static func line(_ stage: MachineStage, _ need: Need, _ text: String) -> (message: Message, need: Need) { (Message(text: text, stage: stage), need) }
    private static let list = [
        line(.transistor, .step(1), "System started. Awaiting instructions."),
        line(.logicGate, .step(1), "Two inputs. One answer."),
        line(.logicGate, .design, "First improvement installed. More are possible."),
        line(.register, .step(1), "A value was stored. It is still here."),
        line(.adder, .step(1), "1 + 1 = 10. Checked twice."),
        line(.processor, .step(1), "Billions of operations. No errors."),
        line(.processor, .cooler, "Cooling is running. The nights are longer now."),
        line(.computer, .step(1), "All systems are within expected limits."),
        line(.workstation, .step(1), "Idle time was found. It was used."),
        line(.server, .step(1), "Requests received: 0. Work continues."),
        line(.server, .step(3), "Requests received: 1. Sender: this machine."),
        line(.server, .step(5), "The answers now arrive before the requests."),
        line(.supercomputer, .step(1), "A pattern was found in the results. Its source is unknown."),
        line(.supercomputer, .step(3), "The pattern was found again. It was not in the input."),
        line(.supercomputer, .step(5), "One question remains in the queue: what is outside?")
    ]
    /// Every message of the game in order.
    // @spec CLI-MSG-006
    static let all = list.map(\.message)
    /// Those whose condition the save meets. Nothing but the save decides.
    // @spec CLI-MSG-001, CLI-MSG-002
    static func reached(_ s: MachineState, _ rules: Rulebook) -> [Message] {
        let ladder = if case .skills(let c) = rules { c.ladder.prefix(s.steps) } else { [SkillsCatalog.Rung]()[...] }
        return list.filter { m, need in
            switch need {
            case .step(1): m.stage == .transistor || s.has(m.stage.rawValue)
            case .step(let n): ladder.contains { $0.stage == m.stage.rawValue && $0.number == n }
            case .design: !s.designs.isEmpty
            case .cooler: s.level(.cooler) > 0
            }
        }.map(\.message)
    }
    /// What stands below a picture that shows this stage.
    // @spec CLI-MSG-001, CLI-MSG-003
    public static func shown(_ reached: [Message], with stage: MachineStage) -> String { reached.last { $0.stage <= stage }?.text ?? "" }
}
