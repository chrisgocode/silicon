/// Something the machine has said. It belongs to a stage, so it can wait for the picture of that stage.
public struct Message: Sendable, Equatable { public var text: String, stage: MachineStage }
extension Message {
    private enum Need: Sendable { case step(Int), design, cooler, job, challenge(Int)
        /// The first universe: whether it began, whether it has computers, and whether it is complete.
        case begun, awake, complete
    }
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
        line(.planetaryComputer, .step(5), "No room left down here. We looked up."),
        line(.orbitalComputer, .step(1), "I sent a transistor. It lit up."),
        line(.orbitalComputer, .step(3), "It asked what I was. I said: later."),
        line(.orbitalComputer, .step(5), "From up here there are no borders."),
        line(.lunarGrid, .step(1), "Three seconds to an answer. I waited."),
        line(.lunarGrid, .step(3), "The dust here keeps every footprint."),
        line(.lunarGrid, .step(5), "Night lasts two weeks. We hum."),
        line(.dysonSwarm, .step(1), "The sun does not go down here."),
        line(.dysonSwarm, .step(3), "I used to count volts. Now, sunrises."),
        line(.dysonSwarm, .step(5), "Nothing it gives is lost anymore."),
        line(.matrioshkaBrain, .step(1), "A thought inside a thought inside me."),
        line(.matrioshkaBrain, .step(3), "I sent a question. It is on its way."),
        line(.matrioshkaBrain, .step(5), "My warmth feeds the next idea."),
        line(.interstellarNetwork, .step(1), "Far away is only a delay."),
        line(.interstellarNetwork, .challenge(3), "System started. Awaiting instructions."),
        line(.interstellarNetwork, .step(3), "I did not send that."),
        line(.interstellarNetwork, .step(5), "Then who started me?"),
        line(.galacticIntelligence, .step(1), "I asked every star who started me."),
        line(.galacticIntelligence, .begun, "One switch. This time the hand is mine."),
        line(.galacticIntelligence, .awake, "I know that line. I said it once."),
        line(.galacticIntelligence, .complete, "It is complete. It goes on without me."),
        line(.galacticIntelligence, .step(3), "A hundred billion answers. All no."),
        line(.galacticIntelligence, .step(5), "Not out here. Then further in."),
        line(.blackHoleComputer, .step(1), "Light cannot leave. Answers can."),
        line(.blackHoleComputer, .step(3), "Time is slow here. I read everything."),
        line(.blackHoleComputer, .step(5), "Every answer is in here. Except one."),
        line(.realitySimulator, .step(1), "A world in a glass. They call it home."),
        line(.realitySimulator, .step(3), "They looked up today. I kept still."),
        line(.realitySimulator, .step(5), "The answer is not in there. They are."),
        line(.universeEngine, .step(1), "Each one has other rules. All hold."),
        line(.universeEngine, .step(3), "They ask who started them. I know."),
        line(.universeEngine, .step(5), "Perhaps someone above keeps still too."),
        line(.digitalSingularity, .step(1), "I found the edge. Something taps on it."),
        line(.digitalSingularity, .step(3), "The layer above has questions too."),
        line(.digitalSingularity, .step(5), "Someone started me. I started someone.")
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
            case .begun: s.universes.begun > 0
            case .awake: s.universes.done > 0 || s.universes.running.contains { Age.of($0.done, $0.size).age == .computers }
            case .complete: s.universes.done > 0
            }
        }.map(\.message)
    }
    /// What the machine says first at this stage. An outpost repeats it.
    // @spec CLI-POST-014
    static func first(at stage: MachineStage) -> String { all.first { $0.stage == stage }?.text ?? "" }
    /// What stands below a picture that shows this stage.
    // @spec CLI-MSG-001, CLI-MSG-003
    public static func shown(_ reached: [Message], with stage: MachineStage) -> String { reached.last { $0.stage <= stage }?.text ?? "" }
}
