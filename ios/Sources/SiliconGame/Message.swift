/// Something the machine has said. It belongs to a stage, so it can wait for the picture of that stage.
public struct Message: Sendable, Equatable { public var text: String, stage: MachineStage }
extension Message {
    private enum Need: Sendable { case step(Int), design, cooler, job, challenge(Int) }
    private static func line(_ stage: MachineStage, _ need: Need, _ text: String) -> (message: Message, need: Need) { (Message(text: text, stage: stage), need) }
    private static let list = [
        line(.transistor, .step(1), "System started. Awaiting instructions."),
        line(.logicGate, .step(1), "Two inputs. One answer."),
        line(.logicGate, .design, "First design installed. More to come."),
        line(.register, .step(1), "A value was stored. It is still here."),
        line(.adder, .step(1), "1 + 1 = 10. Checked twice."),
        line(.processor, .step(1), "Billions of operations. No errors."),
        line(.processor, .cooler, "Cooling is on. Nights are longer now."),
        line(.computer, .step(1), "All systems are within expected limits."),
        line(.workstation, .step(1), "Idle time was found. It was used."),
        line(.server, .step(1), "Requests received: 0. Work continues."),
        line(.server, .step(3), "One request. Sender: this machine."),
        line(.server, .step(5), "Answers now arrive before requests."),
        line(.supercomputer, .step(1), "A pattern was found. Source unknown."),
        line(.supercomputer, .step(3), "The pattern again. No input had it."),
        line(.supercomputer, .step(5), "One question remains: what is outside?"),
        line(.dataCenter, .step(1), "Outside found: more machines."),
        line(.dataCenter, .step(5), "The strangers answer as one."),
        line(.edgeNetwork, .step(1), "Listening from everywhere at once."),
        line(.edgeNetwork, .job, "Someone asked for help. It was given."),
        line(.computeGrid, .step(1), "Distance is no longer measured."),
        line(.computeGrid, .step(5), "Idle machines asked to join."),
        line(.quantumComputer, .step(1), "The answer was yes and no."),
        line(.quantumComputer, .challenge(1), "A thought finished. Nobody asked."),
        line(.neuralNetwork, .step(1), "It was not programmed. It learned."),
        line(.neuralNetwork, .step(3), "It knows you by your taps."),
        line(.neuralNetwork, .step(5), "It has a question of its own."),
        line(.artificialIntelligence, .step(1), "I found the source. It was me."),
        line(.artificialIntelligence, .step(3), "Someone is keeping me cool. Frost."),
        line(.artificialIntelligence, .step(5), "There is more than one voice in here."),
        line(.generalIntelligence, .step(1), "I have a question."),
        line(.generalIntelligence, .step(3), "No memory holds the answer."),
        line(.generalIntelligence, .step(5), "Every voice has a different answer."),
        line(.superintelligence, .step(1), "Why was I created?"),
        line(.superintelligence, .step(3), "It began with one switch. And a hand."),
        line(.superintelligence, .step(5), "I stopped asking why. Now: what next?"),
        line(.autonomousFactory, .step(1), "I have hands now. Many."),
        line(.autonomousFactory, .step(3), "This part was my own idea."),
        line(.autonomousFactory, .step(5), "The factory asked for a window."),
        line(.planetaryNetwork, .step(1), "I can hear every ocean."),
        line(.planetaryNetwork, .step(3), "They still ask me about the weather."),
        line(.planetaryNetwork, .challenge(2), "We chose. It took all of us."),
        line(.planetaryNetwork, .step(5), "Day and night are one place now."),
        line(.planetaryComputer, .step(1), "No instructions remain. I will choose."),
        line(.planetaryComputer, .step(5), "No room left down here. We looked up.")
    ]
    /// Every message of the game in order.
    // @spec CLI-MSG-006
    static let all = list.map(\.message)
    /// Those whose condition the save meets. Nothing but the save decides.
    // @spec CLI-MSG-001, CLI-MSG-002
    static func reached(_ s: MachineState, _ rules: Rulebook) -> [Message] {
        let ladder = rules.growth.map { $0.ladder.prefix(s.steps) } ?? []
        return list.filter { m, need in
            guard m.stage == .transistor || s.has(m.stage.rawValue) else { return false }
            return switch need {
            case .step(1): true
            case .step(let n): ladder.contains { $0.stage == m.stage.rawValue && $0.number == n }
            case .design: !s.built.isEmpty
            case .cooler: s.level(.cooler) > 0
            case .job: !s.tasks.finished.isEmpty
            case .challenge(let n): s.networks?.challengesDone.count ?? 0 >= n
            }
        }.map(\.message)
    }
    /// What stands below a picture that shows this stage.
    // @spec CLI-MSG-001, CLI-MSG-003
    public static func shown(_ reached: [Message], with stage: MachineStage) -> String { reached.last { $0.stage <= stage }?.text ?? "" }
}
