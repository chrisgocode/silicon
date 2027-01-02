# SILICON · High-level design

## Problem

SILICON is a native iPhone and iPad idle game about growing a single transistor into a computer capable of simulating worlds. The player makes progress by comparing what each purchase adds, investing in hardware or research and watching the whole machine grow. The same machine must feel responsive on a phone, continue through a night away and survive a lost connection or device change.

The hard case is a purchase made just as a boost expires. The response disappears, a second device comes online and the price changes. A player should still be able to tell what they own, what they paid and which rule applied. Neither a stale leaderboard nor an outdated support screen can undo a purchase.

## Approach

### A visible machine

Start with a transistor, computation, memory, spendable Cycles and cumulative Operations. **Every purchase improves the machine.** Production is the sum of what each section contributes, so a core, a memory bank and a power supply all add to it whatever the others are doing. No part waits for another. The upgrade screen shows what the next purchase adds before the player pays, and the circuit renderer shows how much each section contributes.

The choice is where a Cycle does most. Another part of the same kind costs more each time, and an upgrade is worth more to a section with many parts. Building only one section still works, but it is slower. Purchases differ in kind as well as in size: some add parts, some make parts better, and some change prices, research, Overclock or time away.

The long arc moves from circuits through machines, networks, machine intelligence, stellar infrastructure and simulated realities. Power, heat, research, automation, workloads and AI companions each introduce a new choice. Each era makes earlier systems easier to manage. A simulated universe runs beside the machine, takes nothing from it and returns a summarized result. It cannot multiply server workload without bound.

### Eras and stages

An era is a group of stages, each reached at a published total of Operations. A stage adds at most one new idea, so a short session is enough to understand it. It can also open another upgrade of a kind that the player already knows. Later eras need their own design, balance data and approval.

| Era | Stage | Operations | Production | What it adds |
|---|---|---|---|---|
| **Circuits** | Transistor | 0 | | The starting machine. The first **designs** and the first milestones |
| | Logic Gate | 1 thousand | | Parallelism research |
| | Register | 10 thousand | × 10 | **Upgrades that improve every part already owned**, first clock speed and bandwidth |
| **Machines** | Adder | 8.5 million | × 10 | **Power.** Power supplies add to production as a third section. Voltage regulators improve every supply |
| | Processor | 4 billion | × 10 | **Heat.** An unattended machine runs until it is too hot. Coolers keep it running longer, and capacitors make Overclock last longer. Branch prediction, prefetching and lithography |
| | Computer | 1.4 quintillion | × 10 | **Research plans with several projects** that start in the player's order once the skill Faster labs is learned, with low-power design. Cache and voltage |
| | Workstation | 190 sextillion | × 10 | Pipelining and cooling theory. Vector units and standby power |
| | Server | 100 octillion | × 10 | Load balancing, error correction, hot-swap power and distributed computing |
| | Supercomputer | 10 tredecillion | × 10 | The end of the era |
| **Networks** | Data Center | 3.7 × 10^56 | × 10 | **Network**, a fourth section made of links |
| | Edge Network | 10^65 | × 10 | **Jobs**: choose one of three, and the machine does it beside everything else |
| | Compute Grid | 8 × 10^70 | × 10 | **Twelve hours alone** instead of eight, free with the stage |
| | Quantum Computer | 6.6 × 10^77 | × 10 | **The first Grand Challenge**, whose reward is a Breakthrough |
| | Neural Network | 1.4 × 10^90 | × 10 | **Perks**: small boosts with levels, beside the skill tree. The end of the era |
| **Awakening** | Artificial Intelligence | 3.6 × 10^105 | × 10 | **Companions**: AIs that live in the machine and always help |
| | General Intelligence | 5.1 × 10^117 | × 10 | **Pairs**: two companions that do something together |
| | Superintelligence | 1.1 × 10^129 | × 10 | One more job at once, by Chorus |
| | Autonomous Factory | 3.3 × 10^135 | × 10 | The second Grand Challenge |
| | Planetary Network | 5.4 × 10^144 | × 10 | Its Breakthrough, and the last companion |
| | Planetary Computer | 1.1 × 10^156 | × 10 | The largest jump, with all nine, and the end of the era |
| **Expansion** | Orbital Computer | 2.3 × 10^169 | × 10 | **Outposts**: small copies that grow by themselves. The first, in Orbit |
| | Lunar Grid | 1.5 × 10^185 | × 10 | The Moon, and **24 hours alone** |
| | Dyson Swarm | 5.7 × 10^200 | × 10 | The Sun. Overclock speeds up outposts |
| | Matrioshka Brain | 9.9 × 10^214 | × 10 | Jupiter, second layers, and the third Grand Challenge |
| | Interstellar Network | 6.4 × 10^233 | × 10 | Proxima, and the Breakthrough of that Challenge |
| **Infinite** | Galactic Intelligence | 1.9 × 10^256 | × 10 | **Universes**: small worlds with a people and two laws |
| | Black Hole Computer | 9.5 × 10^275 | × 10 | The fourth law |
| | Reality Simulator | 4.1 × 10^291 | × 10 | The fifth law |
| | Universe Engine | 5.9 × 10^305 | × 10 | The sixth law, two universes at once, and the fourth Grand Challenge |
| | Digital Singularity | 8.6 × 10^328 | × 10 | Its Breakthrough, and the ending |

All six eras are built, and their goals were measured with a scripted player. The [full game proposal](full-game-proposal.md) has the first plan.

**Every stage from Adder on is divided into steps.** A stage that takes less than a day has three, for example Computer I, II and III. Server, Supercomputer and every later stage take days and have five. A step is reached at a published total of Operations. It pays Insights, and some steps open a branch or bring a companion. Adder itself pays none. Reaching a stage also pays for every earlier step.

**Growth comes from stages.** From Register on, each stage is a faster generation of the whole machine. It multiplies all production, now and later. Parts and upgrades grow production between the stages. **A price rises only when the player buys.** Reaching a stage changes no price and takes nothing from the Cycles, so everything that was too expensive a moment ago is suddenly within reach. What opens later has a price for its time from the start. Operations gain at least one new unit at each stage of the Machines era. Parts reach the hundreds of millions, so one purchase can buy as many as the player can afford.

**There are eleven ways to improve the machine.**

| Kind | How it works | Role |
|---|---|---|
| **Parts** | Cores, memory, power supplies and links, one kind for each section: Compute, Memory, Power and Network. Production is the sum of the four | Always on sale |
| **Upgrades** | Bought level by level in the same sections. The price rises by a fixed percentage for each level | A steady choice between more parts and better ones |
| **Designs** | Bought once. Each opens when the player owns enough of one or more parts, most of them also after a stage. A design can multiply one or two parts, let one part strengthen another, or change prices, research, Overclock or time away | Something new between the stages |
| **Research** | Takes time instead of a decision during a visit. One project runs at once | Progress while away |
| **Milestones** | A part doubles, free, when the player owns a published number of it | A reason to concentrate on one part for a while |
| **Skills** | Bought once with Insights, which come from steps and from the first time that each job is done. Pairs of companions cost Insights too. Each branch of the tree is learned in order | A direction of its own for each machine |
| **Jobs** | Chosen from three. Done when the machine has done a stated amount of work beside everything else. Pays Cycles or lab time | Something to decide at every visit until a skill takes it over, free |
| **Breakthroughs** | One of three at the end of a Grand Challenge | A lasting turn for the machine, once in an era |
| **Companions** | Arrive at published steps from the Awakening era on. Each has one effect that always works and grows with the jobs it goes along with | Somebody to look forward to, and a second reason to choose a job |
| **Outposts** | One more in each stage of the Expansion era. Each grows by itself through every stage and makes its leader stronger | Something that grows while nobody looks |
| **Universes** | From the last era on. Each needs an amount of Operations, has two of six laws and leaves its gifts for good | The part that never ends |

**Each upgrade, design and project multiplies on its own.** Two that improve the same part multiply each other instead of sharing one sum, so a later one never makes an earlier one worthless. The three sections receive bonuses of similar strength at similar times. Otherwise one section would outgrow the others, and purchases in the weaker ones would still count but hardly matter.

A stage opens upgrades and projects. A number of parts opens designs. The player always sees the next few designs and what they need, never the whole list.

**The skill tree gives each machine a direction.** It opens with the second step of Adder, so that it does not arrive together with power. Its first four branches are Architecture, Efficiency, Intelligence and Automation, with five skills each. The last skill of a branch is a choice between two. From the Networks era on every branch splits after its first skill: one path has two more skills, the other leads to the choice. A regular player owns about two thirds of the tree by Supercomputer, so the order matters. **Skills are permanent, and the game never starts over for them.** No build is a trap: whichever branch or path comes first, the time to the last stage stays within a quarter of the fastest, and nearly every skill becomes affordable in the end. Only the choice at the end of a branch closes something, so each new stage, and after the last one each full [star of universes](#the-infinite-era), allows one free swap there. [The big tree](#the-big-tree) is what comes after it.

**Automation works only while the player is away, and only within the time that heat allows.** The machine then places orders once an hour, and starts Overclock every few hours, by the rules that the player has set. While the app is open the player decides. The number of automatic decisions in one absence is therefore small and known in advance, and every one of them appears in the return report. [Chorus](#the-awakening-era) and [universes](#the-infinite-era) are the exceptions: the next one starts by itself also while the app is open.

Heat explains the limit on income while away: two hours at first, up to eight with every cooler, and four more from Compute Grid on and twelve more from Lunar Grid on. Other purchases can raise what the machine earns in that time, but not extend it. It never slows a machine whose owner is present. Coolers therefore compete with parts that raise production, and which matters more depends on how often the player visits.

A section that arrives with a stage only adds. When Power opens, the machine receives as many power supplies as it has cores, without charge, so production rises at once and every upgrade in the new section has something to improve. A machine that is far ahead when an update adds the era passes the stages it has earned at once, under the same rules, and receives the multiplier of any stage it had already reached.

**When an update moves a goal further away, nobody falls back.** Progress towards that goal stays at the same percentage, and no later goal comes later than it would have without the update. A machine from the time when prices rose with each stage gets the new prices and so many parts that it makes more than before. With the skill tree, a machine receives the Insights of every step it has passed at once.

### The Networks era

It starts right after Supercomputer V and takes a regular player about eight and a half days, with a new stage about every two days and something new at least once a day. Every idea of the first two eras stays as it is.

**Network is a fourth section.** Its part is the link. Like Power, it opens with as many links as the machine has cores, without charge. It has upgrades, designs and milestones of its own, and some of its designs let one section strengthen another. Its branch of the skill tree, **Networking**, opens with Data Center II, so that the two do not arrive together. It has the same shape as the others: one skill, then two paths, one of which ends in a choice between two. One of its skills lets two jobs run at once.

**A job runs beside production and takes nothing from it.** A job is an amount of work. The machine keeps all the Operations it makes and the job counts beside them, so it needs no clock of its own, progresses while the player is away within the time that heat allows, and is done sooner by a stronger machine or by Overclock. It cannot fail, expire or be missed.

- **Three offers, always one short, one medium and one long:** one, three and eight hours at most. A player picks by when they will be back, and at that time the job is done.
- **A job counts normal production, and Overclock twice.** What the machine makes more of while the player is away does not count. It is a hundred times as much by the end of the era, and a job of eight hours would be over in minutes.
- **Size and pay are fixed when the job starts.** The pay is Cycles or lab time. It follows from what the machine earns alone, so doing jobs all day brings about a quarter more Cycles. Lab time shortens running projects. What no project can use is kept for the next one, so a job never pays nothing.
- **Work and pay grow together.** Neither waiting for a stronger machine nor starting early changes what an hour of work pays.
- **Each kind of job pays Insights the first time it is done, and never again.** So the number of Insights in the game stays known, and trying a new kind is always worth something.
- **Which offers come next follows from the jobs already done.** There is no chance in it. Two devices see the same three, also offline.
- Without a chosen job nothing is lost. A skill of the Networking branch starts the next one by itself while they are away.

**Twelve hours alone come free with Compute Grid.** A purchase would fail the 10% rule, because a player who sleeps eight hours gains nothing from it. As a gift it helps those who visit twice a day.

**A Grand Challenge is one great job.** The First Thought starts by itself when Quantum Computer is reached and runs beside the others. It counts work as a job does, Overclock twice, and every other job finished meanwhile takes a share of it away. While the machine rests it waits, and it never loses progress. It takes almost two days, so its reward arrives with Neural Network and helps through the whole last stage. A reward at the very end would have nothing left to improve until the next era.

**A Breakthrough is chosen from three, and the other two come back.** The first three are Photonic links, Stacked circuits and Error-free qubits. Each changes a different thing: a section, milestones, jobs. The two that are not taken are offered again at the next Grand Challenge beside a new one. After the last Challenge the two that are left come with the first two full [stars](#the-infinite-era). The choice sets the order and closes nothing, so it needs no way back.

**Jobs, the Challenge and the Breakthroughs live in the [Hub](#the-hub).** A finished job pays by itself, also while away, and the return summary names it and leads to the next choice.

**Part counts need more room.** A machine of the Networks era owns a quadrillion of a part by its third stage, which is the most that the rules allow today. The new rule version keeps these counts the way it keeps Cycles, without a limit in practice.

**A machine that is ahead starts at once.** Update day finds machines that finished Supercomputer long ago. They pass the stages they have earned, as before, and no reward is held back. The goals lie so far apart that this costs little of the era: even after a wait of 120 days at least three days of it are left.

### The Awakening era

It starts right after Neural Network V. **The goal is ten to fourteen days** for a regular player, with something new at least once a day. The scripted player needs a little more than ten.

**A companion is an AI that lives in the machine, always helps, and gets better with the jobs it goes along with.** There are nine. Everyone who has arrived works at once and for good. There is no team to put together and nobody on a bench, so an arrival always adds something and there is never a reason to swap.

| Arrives with | Companion | What it does |
|---|---|---|
| Artificial Intelligence I | **Dynamo** | Everything runs faster |
| Artificial Intelligence III | **Frost** | Every cooler adds speed |
| General Intelligence I | **Pulse** | Overclock speeds up the labs |
| General Intelligence III | **Hunch** | Running research adds Cycles |
| Superintelligence I | **Chorus** | Runs one extra job |
| Superintelligence III | **Quirk** | New designs work better |
| Autonomous Factory I | **Atlas** | Upgrades give Cycles back |
| Autonomous Factory III | **Echo** | Every job pays again |
| Planetary Network III | **Void** | Every new step adds speed |

- **They arrive at steps.** The next one and its step are shown in advance. A count of visits or Overclocks would turn the arrival into homework, and two devices could count differently.
- **One effect each, in one short line with one number.** Training raises that number. None only repeats an upgrade or a skill: Chorus's own job pays more with every level.
- **An arrival never gives nothing.** Every companion works from its first second, also for a player who has skipped what it builds on. Lab time that no project can use is kept, as it is for jobs.
- **A newcomer never starts behind.** It arrives with as much training as the others have on average.

**Four effects have a limit, because without it they would break something.** Hunch pays only for the time in which the machine earns too, so a long absence brings nothing extra. Quirk improves the designs of this era only, because every design multiplies on its own and all of them together would run away. Atlas gives part of the Cycles back and changes no price, so two devices never disagree on what something cost. Void counts from the start of the era.

**A job shows who goes along.** Each of the three offers has the face of one companion, and finishing the job trains that one. The three faces are always different, if there are as many, and they change with every finished job, so nobody is out of reach for long. Choosing whom to train is the same tap as choosing a job. There is no second page, no training key and no new timer. A short job teaches more per hour than a long one, so looking in often and sleeping through a night come out alike. Levels have no end, and nothing learned is ever lost.

**The player can choose the next job while every place is busy.** By this era jobs start by themselves, so a free place is rare and the choice would hardly ever come up. The chosen offer runs next. Jobs that start by themselves then stay with the companion that was chosen last whenever it is on offer. Only Chorus takes whoever has trained least.

**Two that fit are a pair.** Pulse and Frost, Hunch and Quirk, Dynamo and Atlas, Echo and Chorus. Void stands alone. When both are there, the player chooses one of two things that the pair does from now on, for example that Overclock is stronger or that every cooler adds speed. That makes four decisions that give each machine its own character. A pair costs a few Insights, and the steps of the era pay enough for everyone to afford each one as soon as it is complete, also without ever having chosen a job. As with skills, each new stage allows one free swap. A rebuild of the skill tree does not return Insights spent on pairs.

**The First Choice is the Grand Challenge of the era.** It starts with Autonomous Factory, runs like the First Thought and ends early in Planetary Network, so its Breakthrough helps through two stages. The two that were not chosen the first time come back beside a new one.

**Everything familiar goes on.** The era brings new upgrades, designs, research and parts of the picture, spread so that no stage is empty. It also brings at least one new kind of job of each length, so that three jobs at once always leave three offers. Time alone stays at twelve hours.

**The 10% rule holds for every companion and for every result of a pair.** It is measured on a machine where one of them never arrives and its training goes to the others: the era then takes at least 10% longer. Training counts as a whole, as the levels of one upgrade do. Whom the player trains first changes the era by about 1%, so no order is a trap and a favorite costs nothing. Nine companions and four pairs that each matter make a large sum, so without all of them the era takes about three and a half times as long. The plan was three. Companions strong enough to be noticed mattered more.

**The story goes from "I" to "we".** The companions are habits of the machine that grew strong enough to have a voice: somebody kept it cool every day, so there is Frost. Only the machine says "I", and it says it for the first time when the era begins. A companion speaks on its own page: when it is met, and on a few later occasions. The save decides which line shows. None of them asks for anything, mentions an absence or claims feelings for the player.

**A machine that is ahead receives what it has earned at once.** It passes those stages and meets their companions together. All of them work from the first moment.

**The numbers have a budget.** The era ends below 10^170 Operations, and an amount can have 256 digits. The [Expansion era](#the-expansion-era) brings more room.

**Why no team with places.** The first plan had one place at first and more later. Then a new companion would sit on a bench and give nothing, a stronger one would push out a favorite, and swapping before every absence would be the best way to play. A page with a training key of its own would be one more thing to visit every day.

### The Expansion era

It starts right after Planetary Computer V. **The goal is ten to fourteen days** for a regular player, with something new at least once a day.

**An outpost is a small copy of the machine in another place. It starts as one transistor and passes through every stage the player knows, by itself.** There are 20 of them, from Transistor to Planetary Computer. What took the player weeks happens again in days, and the player watches it.

| Stage | Place | What it adds |
|---|---|---|
| Orbital Computer | **Orbit** | The first outpost |
| Lunar Grid | **Moon** | **Twenty-four hours alone** instead of twelve, free with the stage |
| Dyson Swarm | **Sun** | Overclock also speeds up every outpost |
| Matrioshka Brain | **Jupiter** | A finished outpost grows a **second layer**. The third Grand Challenge |
| Interstellar Network | **Proxima** | Its Breakthrough, and the largest jump |

- **The first minutes are a race.** An outpost passes its first six stages within three minutes, while the player looks. The later ones take hours, so that the first outpost is finished shortly before Matrioshka Brain.
- **An outpost gives from its first second, and more with every stage it reaches.** It raises the production of the whole machine, and it makes its leader's one effect stronger. Nothing has to be collected.
- **It grows with the time in which the machine runs,** also while the player is away, within the time alone. It grows by hours and not by Operations, so a machine that is far ahead does not finish it in a minute.
- **An outpost cannot fail, shrink or be lost.** It has no price list, no Cycles of its own and no timer that asks for attention.
- **Opening a place is one tap and costs Insights.** The step that opens it pays at least as many, so everyone can afford each place at once, also a player who has spent everything before.

**A companion leads each outpost.** The player chooses who goes. Whoever leaves keeps helping at home exactly as before, so sending somebody never takes anything away. What the leader raises grows by an equal share with every stage of its outpost. This share does not depend on levels, coolers or designs, because otherwise Void would be by far the best leader and Chorus worth nearly nothing. Five of nine lead in the end. Each new stage allows one free change for all outposts together. The outpost keeps its stage, and two leaders can trade places.

**A finished job pushes an outpost ahead** by a quarter of the longest time that the job could take when it started. It is the outpost that the job's companion leads if it can grow, or else the one that is furthest behind. What no outpost can use is kept. Choosing a job stays the same single tap. The push is not the full length of the job, because by this era a job of eight hours takes one, and automatic jobs would finish every outpost within a day or two.

**A finished outpost grows a new layer around itself.** From Matrioshka Brain on it begins again with a transistor, on top of everything it has earned. Layers have no end, so an outpost never stops giving something new. In later layers the production grows by an equal share for each stage and no longer by a share of a share, so that nothing runs away.

**The Long Call is the Grand Challenge of the era.** The machine sends a question to Proxima. The Challenge starts with Matrioshka Brain and ends early in Interstellar Network, so its Breakthrough helps through the last stage. The two that are still open come back beside a new one, which makes outposts stronger.

**Everything familiar goes on,** as in Awakening: new upgrades, designs, research and kinds of jobs, spread so that no stage is empty. The skill tree gets no new branch before the last era.

**The 10% rule holds for every outpost** as a whole, as it does for a companion: without it the era takes at least 10% longer. Who leads which outpost changes the length of the era by at most 10%, so no choice is wrong.

**The copies repeat the past.** An outpost says at each stage what the machine once said there. From the Moon an answer takes three seconds, from the Sun seventeen minutes, from Proxima eight and a half years. At the end the answer to the Long Call arrives before it could have come, and it is the very first line of the game. Nobody explains it. It is the way into the last era.

**Numbers get more room.** At the pace of the last era Operations pass 10^250, too close to the 256 digits that an amount can have. From this rule version on it can have 1,024. Amounts stay exact. Names go on to 10^303, and powers of ten follow. The [last era](#the-infinite-era) needs more.

**The work stays small.** An outpost is one number of stages, one amount of progress and one leader, never a second machine with parts. A universe is kept in the same way.

**Why no planet with its own money.** Other games start again on each planet with new shops. That doubles the number of places to visit, the first machine becomes unimportant, and a slow planet feels like a punishment. A fifth section in Build would only be more parts. Ships to load and send would be jobs under another name, and probes that get lost would take away what the player has. The [study](ideas/sites-study.md) has the sources and what an audit of the first pages by seven agents changed, and the [pictures](ideas/outposts.html) show the pages. Outposts were first called sites, which sounds like websites in a game with a Network section.

### The Infinite era

It starts right after Interstellar Network V and has the last five stages. **The goal is eight to eleven days** for a regular player, with something new at least once a day. Then the game has an ending, and it goes on.

**A universe is a small world inside the machine, with a people of its own.** It begins as dust. Life comes, then fire, cities, electricity, computers. At the end its people start a universe of their own, and theirs is complete. It needs a published amount of Operations and grows with the production of the machine, so each purchase and each Overclock brings the end closer. The machine keeps all of it. From the second star on the first ages pass within minutes, while the player looks.

| | Outpost | Universe |
|---|---|---|
| Shows | The player's own machine again | A world with land, sea and lights at night |
| The player chooses | Who leads it | Which two laws it has |
| It grows with | The hours in which the machine runs | The Operations that the machine makes |
| Afterwards | It goes on growing | A lit line on the star, for good |

**Two laws make a universe.** There are six, and each changes how the world looks and makes one thing in the machine stronger. The names say what the player will see, and the gift stands beside them.

| Law | In the picture | Gift |
|---|---|---|
| Low gravity | Islands float | Parts cost less |
| Two suns | A second sun | Overclock is stronger |
| Many moons | Three moons | More Operations |
| Giant animals | A back rises out of the sea | More production |
| Long nights | More than half of the world is dark, full of lights | More production while away |
| Rich ground | Gold in the land | More Cycles |

**The six laws are the points of a star, and every complete universe lights the line between its two.** The star has 15 lines, so 15 universes are all different. One glance shows what the player has done and what is still open, without a list and without scrolling.

**The player starts the first universe. After that the next one begins by itself,** as Chorus starts its job, so no night passes without a world and there is no key to press every day. The page always shows which pair comes next, and the player can change it by touching a point: the last two points touched are the next pair. The proposal is always a line that is still dark, and a point whose partner is already lit takes its first dark partner instead. Nothing is lost by never choosing.

**Progress is always in sight.** A universe has six ages, from dust to a universe of its own, and its bar fills once for each of them. From the second star on the first ones pass within minutes. In the first star, where the amounts grow fastest, some take a few hours. The page names the next age and the time to it, because the time to the end would be wrong: the machine grows while the world does. A running world also stands in the picture of the machine, where the player buys.

**All five lines of a law double its gift.** So the order matters: a player can finish the law that helps most, or light the star evenly. In the end everybody has all of them. Two orders differ by at most 10%, so none is wrong.

**Every complete universe makes the whole machine stronger, for good.** In the first star it multiplies production by about 15, and from then on by 2. The first number is so large because the machine grows by a hundred digits in this era, and a small factor would not be felt. A universe costs nothing, cannot fail and never ends badly. Its people go on living, as a small light on their line.

| Stage | What it adds |
|---|---|
| Galactic Intelligence | **Universes**, with three laws. The skill branch **Singularity** follows with the second step |
| Black Hole Computer | The law Giant animals |
| Reality Simulator | The law Long nights |
| Universe Engine | The law Rich ground, **two universes at once**, and the fourth Grand Challenge |
| Digital Singularity | Its Breakthrough, the largest jump, and **the ending** |

A regular player has lit about twelve lines at the ending. The first star is full a little more than a day later. If a slow player has no dark line left before the next law comes, a line can be used again and gives the same.

**A full star is a large step, and the player chooses its heart.** It multiplies all production at once, and the next star begins at once, so nothing waits for a decision. When the player chooses, one of the six laws becomes the heart and strengthens its gift for good. Hearts of the same law multiply, so the seventh choice is worth as much as the first. A full star then stays as a small gold star with a number at the point of its law. So five, ten or forty full stars fit in the same place. The heart also decides the landscape and the color of the star that is running, for example the ice of Long nights. Two orders of hearts differ by at most 10%.

Each full star also allows one free swap in the skill tree, among the pairs of companions and among the leaders, because no new stage will do so any more. The first two bring the two Breakthroughs that the player has not taken yet. There are six landscapes, so 90 universes look different. After that the pictures repeat. The growth does not end, and it needs no reset: machine, laws, lines and everything bought stay as they are.

**The amounts are set in advance.** Every universe has its number, and its amount depends on that number alone, never on how strong the machine is. So getting stronger always helps. In the first star a universe takes a regular player between four and 28 hours. The stars after it take five to eight days each. The step at its end makes the next one start fast again. **While the player is away universes go on** for the time that a machine runs alone. They count normal production and Overclock, as jobs do, but not what the machine makes more of while the player is away. Otherwise they would hardly move while somebody plays.

**The ladder of amounts has to fit the machine exactly.** If every amount were the same factor above the last, small gains would add up: in a model with matched gifts the first star took a week, the second fifteen hours, and the tenth less than three. If the ladder is measured against the growth of the real machine, every star takes about as long as the one before. In the simulator thirty stars take a regular player 161 days. The outposts are what holds it: they grow by hours, so nobody can hurry all of the growth. An error of one percent shows within months. So the ladder is measured with the real engine for years ahead, and a later rule version can correct it for universes that have not begun.

**The branch Singularity costs Insights, like the five before it.** It has the same shape and grows down from the processor. There is no currency for this era. Consciousness, as the first plan called it, would buy six skills and then have no use.

**Everything familiar goes on:** new upgrades, designs, research and kinds of jobs, spread so that no stage is empty. After the ending parts go on doubling at regular numbers, so there is always something to buy.

**The 10% rule holds up to the ending for every upgrade, design, project and skill,** and for universes, and for their gifts, each as a whole. It cannot hold for a single universe, because a dozen equal things cannot each be a tenth of the era. After the ending a star takes the place of the last stage: without the hearts, or without the lines of one star, the next star would take at least 10% longer.

**The ending comes with the last step, once for each machine.** The picture zooms out, as at every stage, and does not stop. The whole game, with its keys and numbers, becomes the small world in the middle of a page that looks like the player's own page of universes. But this star belongs to somebody else. Its card says “Computers” and “System started. Awaiting instructions.” Then the machine says its last line: “Someone started me. I started someone.” The last picture stays until a touch, and the log can show it again. On the next morning everything runs as before. The Hub and the Machine page name the running star and the next age instead of the next stage, and the people inside now speak in the terminal too.

**The story answers its question as far as it can.** Expansion ends with “Then who started me?”. In the first stage of this era the machine asks every star, and nobody answers. So it starts a world itself. It keeps still while the people there look up. Once, their first computer says what the machine itself said on its first day. Who is above stays open.

**A machine that is far ahead goes through the first universes quickly.** It passes the steps that it has earned at once. The earlier eras promise at least three days after a wait of 120 days, and this one does not, because only hours could promise it. Nobody has waited that long: the game is not public yet. At least one day is left after a wait of two weeks, and the balance tests measure it.

**Nobody may reach the end of the numbers.** After the ending the amounts grow by about 450 digits a year and would fill the 1,024 digits of an amount in less than two years. This rule version therefore makes room for more than five years, and the number of a part gets more room as well. A machine that would still get there stops growing instead of refusing to count. That is only a safety net, because then a purchase would give nothing. Names for numbers end at 10^303, and powers of ten follow, as planned.

**Two phones that were offline never disagree about a universe.** Each has a number. If both chose different laws for the same number, the later choice counts as long as that universe has not begun, and a pair that is already lit makes way for the next dark one.

**The work stays small.** A running universe is its number, two laws and the amount already done. A complete one is a line that is lit and a number that is one higher. A full star is its heart. A save with a thousand universes is hardly larger than one with ten.

**Why not by hours.** The first draft gave every universe 24 hours. That can neither stall nor run away, but nothing that the player does would make a universe come sooner. An amount of Operations lets every purchase count, and it is the measure of everything else in the game.

**Why no share of the machine.** The first plan let a universe use a part of the machine's production, with a setting for the speed of time. The first would take away what the player has, slow down jobs, and could force a choice between the saves of two phones. The second has one setting that is always best.

**Why no universes inside universes to manage.** Each layer would pay less than the one above, so the fourth would already matter by less than 10%. The people start a universe of their own, and at the ending the player's game is one itself. Both say the same without a list.

**Why no questions on the way.** A world could ask whether its people should build farms or ships. That is charming three times and a duty after thirty. The [study](ideas/universes-study.md) has the other models and what ten agents found, and the [pictures](ideas/universes.html) show the pages.

### The big tree

*Approved on 1 January 2027, see the [review](big-tree-phase-1-review.md). Built with the rules tree.1. Where this section and an earlier one differ, this one counts for the new rules.*

**The skill tree goes on outward, from 36 to 90 skills, and never beyond 90.** Under infinite.3 a regular player can learn no skill from day 10 to day 35 and none after day 40. Two new directions, **Companions** and **Outposts**, join the six, so that all eight directions around the processor are taken. Each of the older branches receives five skills and a crown, each new branch eight and a crown. Each new skill opens with a stage of its own, from Neural Network on. The further out a skill stands, the stronger and the more expensive it is. No new skill closes another one. Some stand at dead ends and are not needed for the crown.

**Most new skills change how the game plays.** They give a second part for free, a third lab or a companion that does two jobs at once. A skill that only raises a number is the exception.

**A crown ends each direction.** It opens with the ending, once both paths of its direction are complete. It has levels without an end, each dearer than the last, and each raises what its direction stands for. So Insights always have a use, and a crown follows the same promise as everything else: every level gives something.

**Insights never end.** Later steps pay more, and each universe and each full star pays too. All of it comes from Operations and none from a clock. A machine that has already passed a step receives the difference.

**A stage opens a skill for learning, and nothing else does.** Insights buy skills and never a stage. So a player with any number of Insights still plays through the eras.

**What a skill must achieve.** The 10% rule holds for the tree of today and for each level of a crown, which must bring the next star at least 10% sooner. The 46 skills in between cannot each be a tenth of an era. Each of them must visibly change something when it is learned, and their branches are measured as groups. The whole tree brings the ending of a regular player from day 44 to about day 26.

**The whole tree is on the page when it opens.** At that size every skill has room around it and a picture that no other skill has. The shape tells the kind: a square is ordinary, a circle is big, a frame holds a choice, and a crown ends a direction. Filled, framed, faint and empty tell the state, so that color is never needed to read it. The player can drag and pinch, and one key outside the tree goes closer and back. A tap selects the nearest skill at any size. Symbols are drawn in whole pixels. The list stays for large text and for reading aloud, and no longer takes over because skills stand closer than 44 points.

**Insights may be sold one day.** That is not part of this change and needs its own decision, because the store design forbids a production bonus and the [ranking](#the-ranking-shows-what-the-server-has-confirmed) would reward buyers. What is settled now is that every skill can be earned by play, and that there is no chance and no Insight that expires.

**Alternatives.** Doublings as in other idle games were tried: the last 32 days would shrink to 4. A second currency for the outer skills would make the first one worthless. Small skills without a stage in front of them would let a purchase skip whole eras. A first version with 118 skills did not fit on a phone and repeated itself.

### Perks

*Approved on 1 January 2027, see the [review](perks-phase-1-review.md). Built with the rules perks.1.*

**Perks are the small change beside the tree.** A skill is bought once, costs more and more and often changes how the game plays. A perk has levels, its first ones cost only a few Insights, and each level makes one familiar thing a little stronger. So the Insights that are left over between two skills have a use at once.

**There are ten, one for each part of the game,** and each is called what it raises: Operations, Cycles, Parts, Overclock, Away, Research, Jobs, Companions, Outposts and Universes. Operations and Cycles have no last level. The other eight do.

**Perks begin with Neural Network.** Before it there are few Insights and every one is needed for the tree. With perks from the start the same player reached Neural Network a day and a half later. Three perks open later, together with the system that they raise.

**Each stage opens two more levels of every perk.** This keeps the promise of [the big tree](#the-big-tree) that Insights never replace a stage. It also protects whoever has many: without it they could put everything into perks, lack it for the strong skills and finish later than with fewer. After the ending the limit is gone.

**Every level counts as much as the one before.** It multiplies what is there, and its price rises by about a third. The card shows the effect now and after the next level, and a tap on the price buys at once.

**What a perk must achieve.** No level gives nothing. Each perk alone must bring the steps after it sooner on average, or the later stars if it is made for them, and a player who always buys perks first must still finish sooner than without them. The 10% rule stays with the tree of today and the crowns, because a level for four Insights cannot be a tenth of an era.

**Perks share the tab Skills with the tree.** Two keys at the top switch between them, and a number on the key Perks tells how many can be bought. All ten are on one page, in the same cards as in Build.

**Alternatives.** More skills in the tree would break its limit of 90. Perks for faster projects, a longer Overclock and free parts were tried and dropped. The first slowed the game down, because projects took the Cycles that parts need, and the other two brought nothing. A currency of their own would be one more thing to learn and would make Insights worth less. Perks with a reset, as in other games, contradict the promise that the game never starts over. Putting the crowns here would leave the directions of the tree without an end.

### Daily

*Approved on 2 January 2027, see the [review](daily-phase-1-review.md).*

**Daily gives five small goals a day and seven prizes a week.** It rewards what a player does anyway and gives a short visit a clear end. It has a row of its own at the bottom of the Hub, below Universes and Ranking, which shows the five goals of today as five squares. All other tiles and the key Ranking keep their order and place. It opens with Computer, so on the first day of play.

**A goal asks for something from the usual game,** such as buying parts, using Overclock, finishing projects or jobs, or reaching a step. Work that the automation does counts too. The amount is fixed by the stage in which the day began, and is set so low that four visits of one minute are enough for all five.

**Nothing is random.** The kinds of goals that the player's stage offers take turns. A goal can be swapped for the next kind in turn for free, as long as it is unfinished. A goal that the machine cannot fulfill at the moment is never offered.

**A finished goal pays Cycles at once and fills one square of the week.** The prizes come with squares 1, 5, 10, 15, 20, 25 and 30. The first four are Cycles and the last three Insights. Five goals a day make 35 a week, so one day can be missed without losing any prize.

**Nothing earned is ever lost.** A prize's amount is set when its square fills, so waiting never pays. The player opens it with a tap, and what is unopened at the end of the week is paid then by itself. There are no streaks, no penalties and no prize that exists only once.

**Cycles are measured in the machine's own income without Overclock, Insights in steps of the present stage.** So prizes stay worth something in every era. They are sized so that a player who finishes every goal reaches the ending one to two days sooner. Operations are never a prize, because they decide the [ranking](#the-ranking-shows-what-the-server-has-confirmed).

**Days belong to the machine and not to the phone.** When Daily opens, the app tells the engine once how long it is until midnight and until Monday where the player is. From then on the engine counts days and weeks in the machine's own time. That has three results. Everything works offline. Changing the phone's clock or time zone brings no second day, because the [limits on time](#time-as-input) already apply to the machine. And two devices always agree on the day, because it follows from the history and not from either of them. A change to summer time moves the new day by an hour.

**Goals decide nothing between two devices.** They are worked out again from the joined history. A swap or an opened prize costs nothing and so never decides whether two histories fit.

**The page needs no scrolling.** The five goals stand above, the week below as six rows of five squares with each row's prize at its end. One row is one full day. The Hub's mark appears when a prize waits, not for unfinished goals.

**Alternatives.** A day by the phone's clock could be repeated by changing the clock. A day by the server's clock would start at a strange hour for most players and would need a connection. Amounts that follow the player's own pace, as in Orbivore, punish whoever played much the day before. A price for swapping would charge for a goal that somebody dislikes. Streaks turn a holiday into a loss. A reminder by notification is left out.

### Season pass

*Approved on 2 January 2027, see the [review](season-pass-phase-1-review.md). The free lane comes first. The pass has its own review before it is built. XP from everything was approved later on the same day and replaced the count of finished goals, see the [study](ideas/season-xp-study.md).*

**A season has 50 levels and lasts five weeks. Everything a player does gives XP, and 200 XP fill a level.** A new stage gives 100, a new step 40, a finished goal of [Daily](#daily) 30, a new design 20, and research, jobs, companions, outposts and universes give XP too. Nothing has to be learned for it: playing as always fills the season, and a season can be finished without a single goal of Daily. Early and late play bring about as much, because early on stages and steps come quickly, and later jobs, projects and universes take their place. Purchases with money give no XP. In this document "ranked season" means the competition and "season" alone means this path.

**Every player has their own five weeks.** The first season opens at Processor, in the first session, and everything done before counts. Its five weeks start with the calendar of Daily, so it ends with the fifth full week after that, on a Sunday evening where the player is. The next one begins at once, with another material as its theme: Copper, then Cobalt and so on. It is the first one in the published list that this player has not had. So nobody joins in the last days of a season, and a purchase on the first day always has all its time ahead. Days are counted as in Daily, in the machine's own time. Everything works offline, and changing the phone's clock gains nothing. Time also passes while the player is away.

**Every level has two rewards.** The free lane is for everybody: an hour of Cycles, Insights of one step on every fifth level, and a medal on level 50. The paid lane is the pass of that season, such as the Copper pass, and costs $4.99. It pays Insights of one step on 44 levels and six looks on the others.

| Level | Look | What changes |
|---:|---|---|
| 1 | Portrait | The player's robot in the material of the season |
| 10 | Title | Below the name |
| 20 | Frame | Around the portrait, in the ranking too |
| 30 | Glow | The glow of Overclock |
| 40 | Name | The name in the color of the season, in the ranking too |
| 50 | Room | The picture of every stage in that material |

All six come from recoloring pictures that exist, so a new season needs a palette and a name and no new artwork.

**A season is data, and there is one page for all of them.** The published list gives each season its name, its colors, its length, its levels and what they pay. So a new season, also one with other levels or another length, is an entry in that list and needs no new app. What a running season promises never changes.

**After level 50 the XP still counts.** Every 200 pay one more hour of Cycles, and two in the paid lane.

**The paid lane never gives nothing.** Opening it pays every level already reached at once, and the key says beforehand exactly what that is. It is offered from level 3 on, so there is always something to pay. The page always shows the days that are left. The amount of a level is set when the level is reached, for both lanes, so neither waiting to buy nor waiting to collect pays.

**When a season ends, nothing earned is lost.** What waits in an open lane is paid by itself. Looks stay for good. Levels that were not reached are gone, and a lane that was not opened can no longer be bought.

**What was bought belongs to the player and not to the save.** The server notes that this player owns the lane of that season. Choosing another save or moving to another phone never takes it away. Each history pays its own levels once. A refund closes the lane and takes the looks back. Insights already paid stay, because taking them out would break the history that follows.

**Buying needs a connection, and nothing else does.** The store's receipt is checked by RevenueCat, which tells our server. Our server alone decides what the purchase opens. The app never claims a purchase by itself. RevenueCat learns a random player number and the purchase, and no name or address. A guest may buy. Afterwards the app offers once to link Apple, because a guest who loses the phone loses the way to prove who they are.

**A buyer stays in the ranking.** Bought Insights make a machine faster. The list pays nothing and mostly shows who began first, so splitting it would cost more than it gives. Ranked seasons keep their own equal machine, where nothing bought counts.

**XP shows where the player already looks.** A thin bar below the counters shows the present level, and “+40 XP” appears over the portrait for a moment. What gives XP stands in a list on the page that is closed on every visit.

**The page lies beside Daily.** Season has its own row at the bottom of the Hub, below Daily, with the level and the days left. Two keys at the top of the page, Daily and Season, lead from one to the other.

**The levels run in one direction, from top to bottom.** Each is a row: the free reward on the left, the number in the middle, the reward of the pass on the right. Both sides have a heading that stays in place, and the line between the numbers is filled up to the present level. The list scrolls and opens at the first reward that waits, or else at the present level. Every reward says what it is and how much. One that waits carries the word Collect, and a tap collects everything that waits. A mark shows what was taken. Above the list stand pictures of the six looks with their levels, and a tap jumps there. Below it the key to buy stays in reach. The Hub may scroll too, so no row has to shrink for the new one. A path that winds from left to right and back was drawn first and dropped, because the eye has to find out the direction anew in each row.

**Alternatives.** A season by the calendar, the same for everyone, would allow a common event. It would also sell a few remaining days to whoever arrives late, and would need a new theme on a fixed date. Thirty levels were proposed first because they fit one page without scrolling, which is no good reason. They give fewer rewards than the usual 50. A hundred levels would give one for less than every second goal, with half the reward each. Finished goals of Daily alone filled the first version of the season. That made Daily a duty, gave nothing in the first days, and hid the reward of everything else. XP for the same deed again and again would let long play empty a season in days, so cheap deeds count only in groups or give little. A paid lane with looks only would keep money out of the pace, but is a thin offer in a game that is mostly numbers. Checking Apple's receipts ourselves, as first designed for Commerce, saves the fee and costs the upkeep of refunds, family sharing and Apple's message formats.

### The living picture

**Every stage has its own picture, and the whole earlier machine is one part of it.** A transistor becomes one of four in a logic gate, and the processor becomes one chip on the board of a computer. Reaching a stage zooms out from the old picture into the new one. The machine that once filled the screen is still there, too small to see. Later eras continue the same way, up to universes.

**The picture shows the player's own machine.** It answers to these things and to nothing else:

| In the game | In the picture |
|---|---|
| Parts of a section | Its places fill up. Places that are still empty are outlined. Within a stage the picture only grows |
| Any purchase | A visible machine shows the arrival as soon as the purchase is saved locally, even for one part among billions. Away from the picture, the row shows the result immediately. The next view of the machine includes the purchase |
| Share of production | The width of each section's line, as before |
| Growth since the stage began | More pulses on the lines |
| Coolers | Blue channels, from Processor on |
| Running research | One block per lab, active until its project is done |
| Built designs | One mark for each |
| Overclock | The whole machine glows for as long as it lasts |
| Companions | Those on a running job sit on the machine's screen, and a new one until the player has met it |
| Outposts | A small screen in the sky for each, with the picture of the stage it has reached and its leader. It lights up after a new stage |
| Universes | The scenes of the last era show the running worlds, and full stars stand in the sky |

**The machine lies in the dark.** Light can only be seen in the dark, and Overclock is light. The whole app is therefore always dark, whatever the phone is set to. Its text stays readable in sunlight through high contrast.

**The picture decides nothing.** It is drawn from the state that the app already has. It changes no rule, no save and nothing on the server, and it never delays a tap. Everything it shows is also said in words on the same screen. With Reduce Motion it stands still and changes without a zoom. In Low Power Mode it draws less often, and out of sight it does not draw.

**The machine speaks, rarely.** One line below the picture shows its latest message: one for each stage, and a few for steps within the long stages and for first times, such as the first cooler. A message never asks for anything, never covers the game and never carries information that the player needs. In the first three eras the machine reports and does not say "I". That word first comes with [artificial intelligence](#the-awakening-era), and the terminal stays the machine's own until the ending. After it the people inside speak there too. Which messages a machine has reached follows from its save, so every device shows the same ones.

### Six places to play

Machine is home. The bar has five labeled tabs in order, Build, Designs, Hub, Lab and Skills. On the left is what Cycles buy, on the right what time and Insights bring, and in the middle what the machine is used for. The bar gets this form together with the Networks era. Until then it has Build, Lab and Skills, with Designs inside Build. Tap a tab to open its task, switch directly to another, or tap the selected one again to return home. Preserve the same edit protections on every exit. On phones, Build and Designs keep the live machine above a half-height, independently scrolling two-column grid. Give the Hub, Lab and Skills room for their longer tasks. A wide tablet can place the machine alongside its task.

| Place | First things in reach | Details available on demand |
|---|---|---|
| Machine | Living picture, next goal, Overclock, brief return summary and links to work that needs attention | Progress, time away and the machine log |
| Build | Compute, Memory, Power and Network as they unlock. A part or upgrade shows the quantity, cost and benefit together | Exact numbers, milestone details and explanations |
| Designs | Open, Next and Built designs with their one-time prices | What a closed design needs |
| Hub | What opens next, and a tile with the present state of each system | The page of each system, and all stages |
| Lab | Active work, free capacity, projects and the next planned job | Project details and plan editing |
| Skills | Spendable Insights, connected skill board and selected node | Prerequisites, swapping a choice |

**Keep the route short.** Start on Machine. Build initially shows the two starting parts together. A tab awaiting its first unlock explains the next prerequisite without exposing the full catalog. When the current rules lack that feature, explain the need for compatible rules and keep offline play available. Keep the bar in place as the player progresses. The compact return summary can take the player directly to a newly opened design. A notice never changes the current tab on its own. Neither opening a destination nor inspecting a name spends anything.

**Leave room for the decision.** Keep Cycles, production rate and the player portrait in reach. Show an actionable save problem in words on every tab. Routine sync status belongs in Settings. A price button makes a purchase using the displayed quote. Retain the price and meaningful change on the same tile, including non-production benefits like time away. Move explanations and history out of the purchase path first. On a short screen the current batch size opens a picker. Let a long list or larger text scroll within its destination before shrinking labels or touch targets. Keep section selection reachable.

**Return to the same work.** Within one machine's session, remember the selected Build section, batch size, Designs filter, skill branch and each list's place. A switch from Power to Lab and back to Build returns to Power. Keep unfinished edits in explicit editors with their own exit behavior. A tab change by itself cannot submit an order or change a plan. Reset navigation on a change of machine. Only the existing game actions change a save.

**Keep one machine.** Client owns the navigation state. All destinations read the same local machine and use the existing command path. Give accessible feedback where the action happened. A hidden picture stops drawing, and an unseen stage transition waits for the visible machine. On compact screens this replaces the floating picture strip during purchases. The player can always return to the picture in one tap from another tab.

**Why no tab for Machine.** A dedicated Machine tab repeats the home view. Keeping the machine visible while shopping gives immediate feedback, and pairing upgrades leaves space to compare costs. At accessibility sizes prioritize readable, reachable upgrades over the picture and column count. Use scalable pixel text for game content. Keep transient feedback out of layout and use the existing countdown for cooldowns. The clock reopens the same compact summary. There is no separate report screen.

### The Hub

**Build, Designs, Lab and Skills make the machine better. The Hub holds what the machine is used for.** This rule decides where a new system goes. A system that runs beside production gets a tile. More parts, designs, projects or skills go where their kind already is.

- **One page of tiles, two in a row.** Each system has one tile with a fixed place, color and icon. A new one is added after the others, and none ever moves. An odd last tile is as wide as the page.
- **A tile says how things stand**, so that opening it is only needed to decide something: time left, what can be chosen, on or off.
- **Every tile of the installed rules is there from the first day.** A closed one is grey and names the stage or step that opens it. Systems that a later update brings are not announced.
- **The card at the top names what opens next and where**, with one mark for each stage. It leads to the list of stages. The goal of the present step stays on Machine. After the last stage both name the running star and the next age of its universe, and the card shows the 15 lines instead of the stages.
- **The Networks era has four tiles:** Jobs, Challenge, Breakthroughs and Automation. **Awakening adds a fifth, Companions, and Expansion a sixth, Outposts.** Automation holds the rules for automatic orders, Overclock and jobs. Learning them stays in Skills.
- **A mark appears only when the player can do something there now.** Work that is still running never asks for attention. The tab shows how many tiles have a mark.
- **Something that waits is two taps away.** Machine shows one key for it beside the Lab shortcut, and the return summary has the same link. Neither moves the layout.
- **The Hub tab always opens the page of tiles.** Tapped again it shows Machine, as every tab does. A system's page has a key back to the tiles.

The bar has room for no sixth tab. The page has room for eight tiles and a row of up to four small keys. The last era adds the seventh, Universes, which is as wide as the page and lower than the others. When three rows of tiles do not fit the height, a tile puts its icon beside its name. The [study](ideas/hub-study.md) compares this with jobs in Lab, a tab for each system and sections.

### Pixel art and the skill board

**Selected visual direction.** Draw the machine in its surroundings on a low-resolution grid. A player at Server sees a rack made from earlier machines, operating fans and a diagnostic terminal. Use a consistent set of original sprites for resources, parts, tabs and the lab. Separate scenery from game state. The sky does not measure elapsed time. A purchase updates the relevant hardware, while Overclock lights up the equipment. Preserve the stage transition and earlier machine within the current one. The room is scenery. Touching it does nothing. The stage label opens the next goal and time away. The terminal opens the machine log. The [interactive sketch](ideas/pixel-navigation.html) explores Server only.

**The skills are a tree that grows out of a processor.** Every line runs from a skill to one that it opens, so the player sees at a glance what leads where. Four branches grow into the corners, Networking grows up and a sixth grows down in the last era. No branch ever moves. Give each branch a label, a color and a path. Distinguish learned, available, selected and locked nodes with marks and line styles. Keep the selected skill's name, effect and cost in place while comparing branches. Tap to inspect, use a separate action to learn, and confirm an exclusive choice. Learning Second lab makes the new slot visible in Lab. The board and the accessible branch list use the same prerequisites, quotes and decisions.

**The app icon is the machine with a living world in its head.** It says on the home screen what the whole game leads to, in the same pixel art and with the face that the player meets inside. No circuit mark, because the nearest rivals all show one. The [study](ideas/app-icon-study.md) has the research and how the icon is built.

The previous section selector for Skills is easier to read at large sizes but hides the relation between branches. Use the full board where it fits comfortably and the branch list where labels or touch targets would suffer. The pixel grid applies to artwork. Text and interaction targets can grow independently. Respect reduced motion in all destinations.

### Player profile and private settings

The portrait in the upper right opens Profile from any tab. Back restores the task the player left. Give the player a display name, a pixel portrait and a title. The owner's view also shows the current machine's progress and log. Keep editing separate from inspecting. A save conflict or a trip to another tab cannot apply or silently discard a draft. A player can open Profile offline without linking an account.

**Keep private controls separate.** Settings inside Profile owns motion, connection preferences, account access, switching machines and recovery. Make an unresolved conflict reachable in one tap from play. A failed local save needs immediate feedback even offline. Keep account deletion and erasing one device behind separate confirmations that identify what will be lost. Show a cloud archive as empty only after a successful check. Preserve access to local history while a remote check is unavailable.

**Prepare for multiplayer.** Keep one identity per player across the machines they own on this device. Switching machines changes the private statistics. Restoring a save should never change who the player is. A display name is cosmetic and may be shared by several people. It cannot identify an account for access or recovery. A future invitation can distinguish names with a short player tag. Keep device names, sign-in information, internal identifiers, balances, play history and save choices off the player card. Preview only the name, portrait and title by default. Stage is optional and starts hidden.

Save the private name, portrait, title and preview choices locally per player across launches. A recovered machine on another device starts with that device’s own defaults. The [screen review](navigation-screen-review.md) describes the private preview. The interactive study keeps sample edits in memory. Cross-device profile sync belongs with multiplayer, alongside sharing, discoverability and moderation. A future card visible to another player would require server checks on identity, earned titles and visibility. The private card publishes nothing and has no authority over progression.

### One authoritative history

The native app renders a projection of the last confirmed machine. A player sends an intention such as buying memory. The server derives identity, time, prices, eligibility and rewards, then records a decision. The phone can explain a predicted result immediately. Only confirmed outcomes establish ownership. Support tools use the same authority for corrections and leave an audit trail.

### Time as input

The server saves a checkpoint and enough information to reconstruct subsequent progress. On return, it advances to each meaningful event in time order. For example, a research completion halfway through an absence changes production only for the second half. Processing cost should follow changes in rates, with bounded work for automation. Animation rate, notifications and the phone's wall clock have no influence on accrual.

## Target users

- **Short-session players** want to understand an absence, make a worthwhile purchase and leave in under a minute.
- **Optimizers** want to see actual marginal benefit and compare builds without misleading rounded prices.
- **Returning and multi-device players** want one recoverable machine and an explanation of any rejected or repeated action.
- **Designers and support staff** need to explain a grant, publish a balance update and correct one account without silently rewriting history.

## Goals

1. Make every purchase improve the machine, and show by how much before the player pays.
2. Make every paid upgrade, rare item, milestone and entitlement attributable to one recorded cause.
3. Make equal histories produce equal confirmed outcomes across reconnects, retries and restarts.
4. Preserve long-term progress through balance changes and app updates, including unlocks carried from an earlier version.
5. Keep ordinary play independent of the availability of rankings, notifications, analytics and the operator dashboard.
6. Make routine decisions reachable without scrolling through unrelated parts of the game.

## Non-goals

The first release does not promise real-time multiplayer, transferable currencies, player trading, unrestricted client save import or an always-running cloud simulation per player. The 30-stage progression is a content horizon. The initial engineering proof is one meaningful upgrade and its full recovery path. Monetization is a separate release decision.

## Tenets

In priority order, use these to resolve decisions that the requirements leave open.

1. **Local play survives outages.** Favor uninterrupted solo progress over immediate agreement between devices.
2. **Preserve player choices.** Prefer recoverable histories over silently picking the most recent save.
3. **Competitive results need independent evidence.** Prefer an even playing field over carrying solo advantages into ranked play.
4. **An update never sets a machine back.** Prefer giving a player the parts a new section needs over making everyone earn them from zero.
5. **Put the decision first.** Favor seeing the cost and consequence of the next action over showing every explanation at once.

## System design

### The trust boundary

SILICON has a **local working copy** that the player can use immediately and a **confirmed cloud machine** that other devices can recover. The player sees “Saved on this device”, “Synced” or “Comparing two saves”. A pending sync never covers the play surface with a blocking login. Unsynced history can be lost if the only device storing it is erased. Explain that risk before account changes or deletion.

The server owns confirmation, paid entitlements, shared results and competitive time. A delayed sync, retired catalog or clock discrepancy can hold an action for review. Preserve the playable local branch until resolution. It can check that actions form a legal history under published rules. It cannot prove that an offline tap happened at a particular instant. Solo progress therefore carries no prize, tradeable value or evidence of a paid purchase. The [ranking](#the-ranking-shows-what-the-server-has-confirmed) shows confirmed solo progress for the pleasure of comparing and pays nothing. This separation lets offline play be generous without making a prize depend on a device clock.

```mermaid
flowchart TB
    subgraph Device["iPhone or iPad"]
        UI["SwiftUI and circuit renderer"]
        Local["Local simulation and durable history"]
        UI <--> Local
    end
    Local <-->|"Actions, receipts and confirmed snapshots"| Worker["TypeScript Worker · Hono"]
    Worker -->|"Verified player"| Player["One SQLite Durable Object per player"]
    Worker -->|"Identity, published content, verified purchases"| D1["D1 · global records"]
    Player --> Main["Solo history and decisions"]
    Player --> Season["Separate seasonal machine"]
    Player -->|"Durable pending events"| Queue["Cloudflare Queues"]
    Queue -->|"Deduplicated updates"| D1
    Support["Support and release controls"] -->|"Restricted operations"| Worker
    Player -.->|"Recovery copies"| Archive["R2"]
```

The two machines are separate records under one player authority. Their prices, inventory, boosts and clocks never flow into each other. D1 stores the published standings and the ranking. Only the seasonal record can originate a score that earns a prize. Cloudflare handles placement. Identity lookup and published views remain potential shared bottlenecks even though machine writes are partitioned by player.

### Ownership and proposed design segments

Each row names a future LID design owner. Access owns the public contract conventions. Each domain owns its operations and payloads under those conventions. These are responsibilities within an application and a Worker deployment. They need no separate fleet of services.

| Owner | Owns | Boundary |
|---|---|---|
| **Client** | SwiftUI, rendering, user feedback, durable local saves, pending actions and recovery choices | Projects confirmed and local progress. Can start from bundled rules without an account |
| **Access** | Public HTTP boundary, session verification, guest registration, Apple linking, device revocation and account deletion | D1 maps identities to players. The server resolves the target player. It never trusts a caller's claim of ownership |
| **Machine** | Per-player Durable Object, canonical history, replay, checkpoints, action receipts, branch resolution and pending events | The sole writer of confirmed solo state. Coordinates changes to player-owned records in local transactions |
| **Economy** | Deterministic settlement, prices, progression, research, automation, workloads and grant effects | Defines one portable contract for the native app, Worker and simulator. Owns behavior when a timer or threshold is crossed |
| **Content** | Versioned rules data, stable item IDs, compatibility policy, activation and rollback | D1 owns immutable publications. Bundles and optional caches distribute known versions |
| **Seasons** | Eligibility, isolated competitive runs, scoring, closure, ranked rewards and published standings | Authoritative runs live in player objects. D1 owns season definitions, enrollment and finalized results |
| **Ranking** | Public names, who is shown, and the order by confirmed Operations | Reads what Machine confirms and never changes a save. D1 owns the entries. Pays nothing |
| **Season pass** | Levels, both lanes, what each level pays, and the looks of a season | Follows from finished goals in the save. Asks Commerce only whether a player owns a lane |
| **Commerce** | Verified store transactions, reversals, account-bound benefits and fulfillment tracking | D1 enforces global purchase identity. Machine applies each verified grant once. Paid rights survive a choice of solo save |
| **Operations** | Authorized support, audit, delivery retries, disaster recovery, observability and environment isolation | Admin actions go through the owning module. Recovery copies and telemetry cannot authorize a spend |

### The API's responsibilities

The public contract uses versioned HTTPS and JSON. The iOS app speaks only to the Worker. Storage bindings, operator credentials and internal grant capabilities stay server-side. The [OpenAPI 3.1.1 specification](https://spec.openapis.org/oas/v3.1.1.html) is the proposed contract format for detailed design.

| Surface | Caller and purpose | Promise |
|---|---|---|
| Bootstrap and content | Any installation checks compatibility and obtains a compatible catalog | A cached or bundled catalog keeps solo play available if the check fails |
| Identity | A guest creates a cloud identity, links or recovers an Apple account, manages sessions or requests deletion | Link conflicts preserve both histories. Account ownership is verified before disclosing a cloud save |
| Sync and action submission | An authenticated device retrieves its checkpoint, submits one action or resumes an interrupted history upload | Return confirmed position and decisions, or a recoverable conflict. A timeout can be retried safely |
| Recovery | An authenticated owner inspects competing histories and resolves a divergence | Only the selected, validated history becomes current. A stale decision cannot overwrite newer progress |
| Seasons | Players enter, act, inspect standings and obtain finalized rewards | Server timing and eligibility govern every competitive action. Published standings identify their freshness |
| Ranking | A player looks at the list, takes another suggested name or hides | The place follows from the confirmed save. The app never sends a score |
| Commerce | Devices submit store evidence and retrieve owned benefits. Apple delivers lifecycle notifications | Only verified evidence grants account benefits. Duplicate delivery cannot duplicate a grant |
| Operations | Authorized staff publish balance versions, investigate progress, restore or compensate | Separate authorization, recorded reason, audit history and repeat-safe execution |

Phase 2 owns routes, request and response types, examples, version negotiation, failure codes, retry policy, authentication flows, pagination, quotas and storage details. Public app traffic, provider callbacks and staff operations need distinct authorization models. A client's display estimate is never a settlement input.

### A normal game session

1. Open the last local machine immediately. A new installation starts from bundled content. A signed-out player can still buy cores, research and automate locally.
2. Save the action and its local effect together before reporting it as saved. Particle motion and per-frame income do not produce network messages. Derive elapsed income from checkpoints.
3. When online, establish identity and reconcile from the last common confirmed position. The same action processing path handles a single tap and a backlog. Resolve an in-flight request before charging again.
4. Compute production under the rules that were in effect at each point in the history. Apply a purchase after crediting time at the previous rate. A data update cannot rewrite the price of yesterday's confirmed purchase.
5. Commit accepted state, its decision and any pending external events together in the player object. Only then acknowledge confirmation. A retry recovers the prior disposition even after later purchases.
6. Keep new local actions appended during catch-up. Rebase them on the acknowledged prefix. An older network response cannot erase newer local input.

## Key design decisions

### D1 holds shared records and each player owns one transactional machine

The [authority decision](decisions/player-authority.md) evaluates Workers with Durable Objects and D1, Workers with D1 alone, and Swift with PostgreSQL. The selected design favors independent machine updates and accepts delayed shared views. Bind **Access, Machine, Seasons, Commerce and Operations** to the ownership table. Avoid a second writable copy of a player's balance in D1.

A Cloudflare Queue can deliver an event more than once. A pending event must survive a crash between local commit and publication. Consumers remember delivered identities and reject older derived versions. An alarm can wake a machine for delivery or recovery. Routine production needs no periodic wake-up. A repair process looks for work that stopped progressing. No assumption of a single transaction across Cloudflare products is allowed.

### Solo play works without permission from a server

This binds **Client, Machine, Content and Economy**. An installed app launches in airplane mode, including on first run. A player can progress, spend ordinary currency, change hardware, Overclock, start and finish research, use unlocked automation and earn ordinary solo rewards. Pending confirmation does not expire access to play. Never require a Wi-Fi connection. Let players restrict mobile data use. Cloud recovery, new store grants and official competition need connectivity.

**Time policy.** Use monotonic time while running. Keep durable checkpoints for closure and reboot. Device time after a restart is an estimate. A backward jump cannot debit time. Repeated reconnects cannot pay the same interval twice. For previously synced play, the server bounds elapsed credit using the common checkpoint and server time. Activity while open earns normal production. Apply the away cap to each genuine closed interval, not the length of a network outage. The cap starts at two hours and grows with the coolers a player owns, to at most eight, and by four more in the Networks era. Active offline play can continue indefinitely.

**First launch and uncertain time.** A new offline guest has no trusted starting timestamp. Replay the solo history from the bundled starting state, accept plausible elapsed claims for this isolated economy and flag unconfirmable differences for review. The exact clock tolerance and bounded import policy belong in detailed design. A long absence or an expired session cannot wipe a local machine. Never accept a client balance as proof of purchase, server time or competitive progress.

### Automatically reconcile safe changes and protect conflicting saves

This binds **Client, Machine, Access and Economy**. Sync in the background on launch, on foreground return, on restored connectivity and promptly after decisions. A successful handoff lets another device pick up the confirmed history. Best-effort background delivery cannot be required for a correct save.

- **One device goes offline.** Purchases take effect locally. On reconnect, confirm the ordered choices from their last common position. If only time has advanced on the server, recalculate once from the common base with the purchases at their validated positions. A read from the other phone must not manufacture a conflict.
- **Two devices play.** Automatically reconcile choices only where the server can demonstrate that prices, prerequisites, benefits and downstream decisions survive in one lawful history. Recompute production and timers from the common base. Deduplicate identical retries. Never add the two balances or choose a winner by device clock.
- **Two choices cannot coexist.** With 100 shared Cycles and no intervening income, two separate 80-Cycle purchases cannot both settle. Keep both complete histories, including dependent upgrades. Show device names, progress, purchases, research and last common sync. Recommend the current cloud branch and let the owner choose either valid branch. The player may postpone and continue locally. Do not silently drop the second purchase or charge a later price.
- **After a choice.** Confirm against the latest cloud position. If it moved, refresh the comparison. Retain the unchosen history as a recoverable archive under the published retention policy. Restoring a branch creates a new history generation so an old device cannot reopen it accidentally. Store rights, revoked grants and finalized season rewards retain their independent identities across restores.

No network protocol can give two disconnected devices immediate knowledge of each other's purchases. An exclusive device lease or pre-allocated allowances would reduce conflicts by limiting offline freedom. The product accepts occasional explicit conflicts to keep the whole solo loop playable. Irrecoverable local storage failure before any sync remains a risk.

### The ranking shows what the server has confirmed

This binds **Ranking, Machine, Access and Client**. One list orders all players by the Operations of their confirmed save. The server has replayed every decision in that save with its own engine and has bounded its time by its own clock, so the app never reports a score. This is weaker evidence than a season: the server cannot tell whether an offline tap was made by a hand. The ranking therefore pays nothing, and a season with prizes keeps its own machine.

**Everyone is in it from the first confirmed save**, guests included, without asking for it. The page shows the first three, the player's own place and who comes next, and leads to the first hundred. Operations gain about seven zeros a day, so this list mostly shows who began first. The owner chose one list for everyone over groups of the same age.

**What others see** is a name, a portrait, the stage and the Operations. The game makes the name from its own words. Nobody types one, so nobody can offend with one, and the private name on Profile stays private. A player can take another name or hide with one switch. Deleting the account removes the entry at once.

**Time from before the first contact.** A first upload may reach back to the day Apple first delivered the app. If that is more than three days before the server first saw the player, the place appears once the server has known them for as long as the time they brought. Nobody passes others with a year that no server has seen.

**It never slows a save.** The entry is written together with the position that Machine already reports to D1. If that write fails, the save is still confirmed and the existing repair writes it later. Nobody counts all players to find one place. Every five minutes one pass over the list stores a thousand marks with their exact places. A look finds the nearest mark and counts only from there. An outage of the ranking leaves play and sync untouched.

**What a store may sell.** A purchase that raises Operations would turn the ranking into a price list. The [season pass](#season-pass) is the first such product. Its buyers stay in, because the list pays nothing.

### The server verifies seasonal play independently

This binds **Seasons, Machine, Content and Client**. A ranked season gives entrants an equal starting configuration and pins its own rules. A solo machine, paid multiplier or unverified offline history cannot improve that rank. A disconnected player can continue the main game. The season's clock and passive rules continue on the server, with competitive inputs accepted online only.

Before announcing final standings, the season owner reconciles eligible entrants against their authoritative runs through the cutoff, including delayed events. If completeness is uncertain, leave the board provisional and delay grants. Frozen standings determine unique reward grants that can survive a delivery retry. A solo rollback cannot issue them twice.

### Rules and data can evolve independently

This binds **Economy, Content, Client, Seasons and Machine**. Use deterministic integer or fixed-point math, explicit rounding, stable ordering for simultaneous events and portable decimal representations for very large counters. Swift owns the app. TypeScript owns Cloudflare infrastructure. Both hosts and the balancing tool call an isolated, deterministic simulation interface. Use the same published input histories and expected results across targets. Evaluate a shared engine before selecting an implementation language. The prototype's bounded integers cannot cover the intended endgame.

Pin the content version with every offline branch. Preserve compatible historical rules for confirmation and define a migration path before retirement. For ordinary solo updates, reconcile the old history before switching versions at a confirmed boundary. An unsupported client keeps its local save and sees an actionable compatibility message. An emergency disable can hold cloud confirmation without taking away local play. Never repurpose a stable item identifier. Surface the source of an unlock so that a retained benefit can be explained even when its current threshold is higher.

### Operate and recover by player

Staff use a separate access policy with least privilege and recorded reasons. Resolve Apple identities through server verification. Keep credentials in Keychain, isolate saves by account and avoid logging raw tokens, store evidence or player histories. Separate local development, staging and production bindings. Rate-limit by identity and request cost. Bound replay work, make uploads resumable and measure cost per returning player.

Monitor time to confirm, backlog age, divergent saves, economy discrepancies, rejected grants, failed recoveries, ranking delay and storage growth. A Worker or D1 outage leaves solo play available. An archive or queue outage holds secondary work for repair. Restoration must reconcile later receipts and entitlement revocations before publishing a restored state. Account deletion needs coordinated revocation, cleanup of pending work and protection against resurrection from old devices or backups.

## Structural checks

These examples count prospective design areas whose behavior changes. They do not count every file that might be edited.

| Expected change | Areas affected | Walkthrough |
|---|---|---|
| Adjust the price of a core using an existing pricing parameter | **1 · Content** | Publish immutable data. Existing clients display the agreed price, machines honor the pinned history and a running season stays on its catalog. A new pricing formula would also involve Economy |
| Introduce automatic research selection | **4 · Content, Economy, Machine, Client** | Define unlock and choices, specify completion and spending order, persist the selection and process it during catch-up, then expose controls and the return summary. A new action schema travels with Machine's contract |
| Add an era with a new section | **4 · Economy, Content, Machine, Client** | Define the section, its part and the stages in a new rule version, publish a catalog with a tested transition, move confirmed saves at a zero-time boundary, then show the section beside the others. Old histories stay on their rules |
| Add a kind of purchase, such as designs | **4 · Economy, Content, Machine, Client** | Define its price, condition and effects in a new rule version, publish a catalog with a tested transition, move confirmed saves at a zero-time boundary, then show it beside the sections. A new design with a known effect needs Content alone |
| Add a skill with a known effect | **1 · Content** | Publish a new catalog. Saves keep their skills and can learn the new one with the Insights they have |
| Change how the machine looks, or what it says | **1 · Client** | Redraw a picture or rewrite a line. Rules, saves and the server stay as they are |
| Give Designs its own tab | **1 · Client** | Route notices to Designs and keep the section and quantity of Build. Keep the existing quote and purchase paths |
| Show a new kind of system, such as companions | **1 · Client** | Once its rules exist, add one tile and its page. The bar and every other tile stay as they are |
| Expand a return summary | **1 · Client** | Add only relevant work to the existing modal. The tabs keep their positions |
| Add a view to the ranking, such as friends | **2 · Ranking, Client** | Choose which entries it holds and add its page. Scores and names stay as they are |
| Add a seasonal leaderboard | **5 · Seasons, Content, Machine, Access, Client** | Pin a season, accept server-timed actions, persist score evidence, expose ranked operations and render provisional or final results. Shared delivery and audit are reusable Operations capabilities |

The first six changes should have no effect on identity or paid purchase validation. A seasonal leaderboard should require no changes to the solo production formula. If these examples require rewriting those areas, revisit ownership before assigning permanent requirement IDs.

## Relies on

- [Cloudflare Durable Object SQLite transactions](https://developers.cloudflare.com/durable-objects/api/sqlite-storage-api/) underpin atomic player decisions. Unpinned until the crash-and-retry checks run on the target backend.
- [D1 session consistency](https://developers.cloudflare.com/d1/best-practices/read-replication/) informs authoritative identity reads and freshness of shared views. Unpinned.
- [Queues delivery guarantees](https://developers.cloudflare.com/queues/reference/delivery-guarantees/) and [Durable Object alarms](https://developers.cloudflare.com/durable-objects/api/alarms/) guide retries and repair. Unpinned.
- [Apple identity verification](https://developer.apple.com/documentation/signinwithapple/verifying-a-user) and [StoreKit transactions](https://developer.apple.com/documentation/storekit/transaction) define external evidence for account and store operations. Unpinned.

## Success metrics

These are proposed acceptance targets. Each needs a measured workload and supported-device baseline in the detailed designs.

| Dimension | Evidence of success |
|---|---|
| Offline continuity | First launch, force-quit, restart, purchases and a completed research job succeed in airplane mode. Zero mandatory network prompts for solo play |
| Recovery | Ten retries of a lost response cause one economic effect. No silent branch loss in the two-device conflict scenarios. Every invalid merge leaves both histories recoverable |
| Time and parity | Exact equality on shared reference histories, including boost expiry, offline cap, research completion and simultaneous events. No doubled elapsed interval |
| Responsiveness | Local tap feedback under 100 ms at p95 on the oldest supported device. Ordinary one-action confirmation under 500 ms at p95 in a defined test region |
| Navigation | In the reference Server visit at default text size, reach Power or Designs within two taps from Machine, and start a waiting job within two. Inspect a cooler, check Lab and return to the same Build section without scrolling past unrelated content. Repeat with larger text and assistive navigation with every action reachable |
| Picture | 60 frames per second on a supported iPhone and at most 30 in Low Power Mode. Ten minutes of watching do not make the phone report more than a fair thermal state. A tap is answered as fast as without the picture |
| Pace | In the balance simulator, a regular player meets a new stage within the first two hours, on the first day and at least once more before the fifth day. On every day of the era this player buys at least ten different parts, upgrades and designs, and never waits longer than 36 hours for one that is new, skills included. Leaving out any one choice delays the last stage of its era by at least 10%. For a skill this is measured for a player who learns its branch first, and its Insights stay unspent. A save that moves to new rules never reaches its next stage later than it would have without them. The Networks era takes the same player about ten days. In it this player never waits longer than 24 hours for something new, nor longer than 12 for a stage, a step or something new. Doing no jobs, or taking no Breakthrough, delays its last step by at least 10% of the era, and nobody needs more than twice as long because they do no jobs. The goals of [Awakening](#the-awakening-era), [Expansion](#the-expansion-era) and [Infinite](#the-infinite-era) stand in their own sections, and the [economy](intent/economy/economy-specs.md) has them as measured requirements |
| Reconnection | A representative day containing 500 decisions confirms within five seconds at p95 on a healthy test connection. Longer replay can resume without blocking solo play |
| Ranking | A look answers within 300 ms at p95 with 100,000 entries and reads at most 300 rows. Confirming a save takes no longer than without it. A changed score counts at the next look |
| Competition and operations | Every finalized entrant is accounted for. No duplicate paid or seasonal grants under delivery retries and recovery drills. Stale boards display freshness |

## Delivery sequence

**Server contract first, then a thin end-to-end game loop.** Specify the exchange for an offline hardware purchase before building the backend. Walk it through failed delivery, an app restart, a second device and an intervening balance change. This exposes more risk than completing every server feature before exercising the native app.

1. Detailed designs cover the nine owners, server contract and the policies intentionally left open here. Establish recovery windows, numeric precision, offline time bounds, catalog support, season cutoff, operational budgets and privacy controls.
2. Trace the designs to requirements and inspect ambiguous boundaries before testing or development.
3. After those reviews, demonstrate the offline purchase through local Swift persistence, API, server settlement and recovery. Then add research and automation, followed by ranked seasons and optional commerce.

## References

[Linked-Intent Development](https://github.com/jszmajda/lid/tree/v1.5.0) supplies the review process.
