# Content · Requirements

Requirements for the [content design](content-design.md). “The release service” means the Worker code that stores, activates and serves game rules.

## Published rules

- [x] **CAT-PUB-001**: The release service shall never change the bytes of a stored catalog.
- [x] **CAT-PUB-002**: If a catalog ID is submitted again with different content, then the release service shall reject it.
- [x] **CAT-PUB-003**: If a submitted digest does not match the catalog's canonical content, then the release service shall reject it.
- [x] **CAT-PUB-004**: If a catalog contains repeated IDs, unordered thresholds, unknown effects, invalid numbers, zero durations or a cooldown shorter than its boost without upgrades, then the release service shall reject it.
- [x] **CAT-PUB-005**: If a catalog has no tested migration from every supported source catalog, then the release service shall refuse to activate it.
- [x] **CAT-PUB-006**: If no compatible app build and server engine are available for a catalog, then the release service shall refuse to activate it.
- [ ] **CAT-PUB-007**: The release service shall use each stable ID listed in the content design under Catalog lifecycle for the same part, upgrade, design, boost, project or stage in every catalog.
- [x] **CAT-PUB-008**: If a rule 2 catalog names an opening stage for a part, the cooler, an upgrade, a project or plans that is not among its stages, then the release service shall reject it.
- [x] **CAT-PUB-009**: If a stage of a rule 2 catalog has a price factor larger than its speed factor, then the release service shall reject it.
- [x] **CAT-PUB-010**: If a rule 2 catalog does not contain core, memory and supply exactly once each, then the release service shall reject it.
- [x] **CAT-PUB-011**: If a stage of a rule 2 catalog has a speed or price factor that is not a whole number of at least 1, then the release service shall reject it.
- [x] **CAT-PUB-012**: If a rule 2 catalog lowers the rate of a part, the seconds of a cooler, the away seconds or a boost factor of the catalog it would replace, then the release service shall refuse to activate it.
- [x] **CAT-PUB-013**: If a rule 2 catalog lacks a part, cooler, upgrade, project or stage of the rule 2 catalog it would replace, then the release service shall refuse to activate it.
- [x] **CAT-PUB-014**: If a rule 2 catalog opens power without a stage, or opens an upgrade or project that raises power at an earlier stage than power, then the release service shall reject it.
- [x] **CAT-PUB-015**: If one level of an upgrade or project of a rule 2 catalog could leave the rate that it raises unchanged after rounding, even at speed 1, then the release service shall reject the catalog.
- [ ] **CAT-PUB-016**: When checking a rule 3 catalog, the release service shall meet CAT-PUB-008 (known opening stages), CAT-PUB-009 (price factor), CAT-PUB-010 (three parts), CAT-PUB-011 (whole factors), CAT-PUB-014 (power opens first) and CAT-PUB-015 (visible bonus) as for a rule 2 catalog, for designs as well as upgrades and projects. It shall also reject a catalog in which one level of an entry that makes Overclock longer would add less than one second to the catalog's boost seconds.
- [ ] **CAT-PUB-017**: If a rule 3 catalog uses one ID for two of its parts, upgrades, designs and projects, then the release service shall reject it.
- [ ] **CAT-PUB-018**: If a rule 3 catalog has a price growth of 10 tenths or less, an upgrade with more than 1,000 levels, a name that is empty, longer than 40 characters or not printable, or milestones that do not rise, then the release service shall reject it.
- [ ] **CAT-PUB-019**: If a design needs a part that its stage has not opened, or more of a part than that part's limit, then the release service shall reject the catalog.
- [ ] **CAT-PUB-020**: If a design that grows would have a bonus of zero with exactly the parts it needs, then the release service shall reject the catalog.
- [ ] **CAT-PUB-021**: If one entry that lowers part prices or research time could reach 9,000 points or more with all its levels or steps, then the release service shall reject the catalog.
- [ ] **CAT-PUB-022**: If anything but a design raises levels in a rule 3 catalog, then the release service shall reject the catalog.
- [ ] **CAT-PUB-023**: If a rule 3 catalog lowers the rate of a part, the away seconds, the length of Overclock without upgrades or a boost factor of any rule 2 or rule 3 catalog whose saves would move to it, then the release service shall refuse to activate it.
- [ ] **CAT-PUB-024**: If a rule 3 catalog removes a milestone of any rule 3 catalog whose saves would move to it or moves one to a higher number, then the release service shall refuse to activate it.
- [ ] **CAT-PUB-025**: If a rule 3 catalog gives a design that grows fewer points, at any number owned, than any rule 3 catalog whose saves would move to it, then the release service shall refuse to activate it.
- [ ] **CAT-PUB-026**: If a rule 3 catalog lacks a part, upgrade, design, project or stage of any catalog whose saves would move to it, or the cooler of a rule 2 catalog as an upgrade, then the release service shall refuse to activate it.
- [ ] **CAT-PUB-027**: When a rule 3 catalog passes CAT-PUB-029 (same effect) and CAT-PUB-030 (discounts) and only changes bonuses that a save banks, prices, growths, limits, stage thresholds, names or the needs of designs, or only adds entries, the release service shall allow its activation.
- [ ] **CAT-PUB-028**: If a rule 3 catalog has a milestone above the limit of any part, then the release service shall reject it.
- [ ] **CAT-PUB-029**: If a rule 3 catalog gives an upgrade, design or project another effect, or lets a design grow with something else, start to grow or stop growing, compared with any catalog whose saves would move to it, then the release service shall refuse to activate it.
- [ ] **CAT-PUB-030**: If a rule 3 catalog gives less for each level of an upgrade or project that lowers part prices or research time than any rule 3 catalog whose saves would move to it, then the release service shall refuse to activate it.

## Activation

- [x] **CAT-ACT-001**: When a publication is confirmed under OPS-STAFF-004 (the staff confirmation step), the release service shall change the active catalog and policy revision in one operation.
- [x] **CAT-ACT-002**: If a publication names a policy revision that is no longer current, then the release service shall return 409 and leave the active catalog unchanged.
- [x] **CAT-ACT-003**: When a catalog is replaced, the release service shall keep it available for replaying existing histories.
- [x] **CAT-ACT-004**: When a catalog is rolled back, the release service shall create a new policy revision and leave migrated player states unchanged.
- [x] **CAT-ACT-005**: When a catalog is disabled, the release service shall stop new confirmations that use it while local solo play continues.
- [D] **CAT-ACT-006**: If a disabled catalog affects a season awaiting final results, then the release service shall hold that season's finalization.
- [x] **CAT-ACT-007**: While a catalog is being disabled, the release service shall report the change as pending until every already accepted replay that uses the catalog has committed or been held.
- [x] **CAT-ACT-008**: When an upload names a disabled catalog, the player object shall store and hold it until that catalog is enabled again or a compatible importer is available.
- [x] **CAT-ACT-009**: If a request disables the active catalog without activating another in the same operation, then the release service shall return 409 and change nothing.

## Distribution

- [x] **CAT-DIST-001**: When a client calls GET /v1/bootstrap, the release service shall return the server time, active catalog, catalogs that can migrate to it, minimum build, policy revision and feature availability from a primary read.
- [x] **CAT-DIST-002**: If the release service cannot establish a current policy, then it shall return 503 for bootstrap.
- [x] **CAT-DIST-003**: When a client requests a stored catalog by exact ID, the release service shall return it even after another catalog becomes active.
- [x] **CAT-DIST-004**: When a client supplies a matching ETag for a catalog, the release service shall return 304.
- [x] **CAT-DIST-005**: When a downloaded catalog fails its digest check, the app shall discard it and keep its previous catalog.
- [x] **CAT-DIST-006**: If an app build cannot use the active rules, then the release service shall identify the required build and the app shall keep its local save playable.
- [x] **CAT-DIST-007**: Every catalog bundled in the app shall have the same digest as the stored catalog with the same ID.
- [x] **CAT-DIST-008**: When a client calls GET /v1/bootstrap, the release service shall state the decision wait that is set for the environment.
- [x] **CAT-DIST-009**: If a registration for a new save names a catalog that has never been active, then the Worker shall return 409 unsupportedVersion with the active catalog's ID.

## Existing saves

- [x] **CAT-MIG-001**: When a solo state migrates to another catalog, the migration shall preserve balances, remainders, levels, tick, unlocks and their sources, active jobs, boosts, cooldowns and any open absence, apart from the bonuses that ECO-MOVE-005 and ECO-MOVE-006 raise (moving to a rule 3 catalog) and the changes that a rule 2 or rule 3 stage applied during the migration makes under ECO-STAGE-001 to ECO-STAGE-007 (what reaching a stage does).
- [x] **CAT-MIG-002**: While a device has pending events or an open upload, the app shall not request a catalog migration.
- [x] **CAT-MIG-003**: While a solo conflict is unresolved, the release service shall allow migration of the confirmed state.
- [x] **CAT-MIG-004**: When a solo state migrates, the migration shall turn off research repeat or the research plan until the player accepts the new prices.
- [x] **CAT-MIG-005**: When a new catalog lowers a level limit, the migration shall keep levels already owned and prevent purchases above the new limit.
- [x] **CAT-MIG-006**: When a new rule 1 or rule 2 catalog changes research bonuses, the migration shall keep bonuses already earned and promised by the current job.
- [x] **CAT-MIG-007**: When an old-catalog history arrives after migration, the player object shall evaluate it with its original catalog before comparing it.
- [x] **CAT-MIG-008**: The release service shall keep a catalog's replay support for at least 180 days after replacement and for as long as a known save, archive, active season or backup references it.
- [x] **CAT-MIG-009**: If a history names a catalog whose replay support is unavailable, then the player object shall hold that history without discarding it.
- [x] **CAT-MIG-010**: When bootstrap lists a save's catalog as able to migrate and the device has no unconfirmed history or open upload, the app shall request migration to the active catalog without asking the player.
- [x] **CAT-MIG-011**: When a migration between two rule 1 catalogs or between two rule 2 catalogs commits, the app shall show a short notice of the prices and limits that changed.
- [x] **CAT-MIG-012**: If a migration names a pair of catalogs without a tested migration, as after a rollback, then the player object shall return 409 unsupportedVersion and make no change.
- [x] **CAT-MIG-013**: When a solo state migrates between two rule 2 catalogs, the migration shall keep its speed, price level, upgrade points and Cycle balance, apart from the factors of stages that the new catalog makes it reach for the first time.
- [x] **CAT-MIG-014**: When a new rule 2 catalog changes a stage's factors, the engine shall apply the new factors only to a machine that reaches the stage later.
- [x] **CAT-MIG-015**: While a save has never been confirmed by the server, the app shall keep it on the catalog it started with.
- [ ] **CAT-MIG-016**: When a migration between two rule 3 catalogs commits, the app shall show a short notice, on every device that adopts the save, that names what is new and what the player owns that became stronger, names the next stage if it now needs more Operations, and says that nothing was taken away.
- [ ] **CAT-MIG-017**: When a solo state migrates between two rule 3 catalogs, the migration shall keep its speed, price level, owned designs and Cycle balance, apart from the factors of stages that the new catalog makes it reach for the first time.
- [ ] **CAT-MIG-018**: When a new rule 3 catalog changes a stage's factors, the engine shall apply the new factors only to a machine that reaches the stage later.
