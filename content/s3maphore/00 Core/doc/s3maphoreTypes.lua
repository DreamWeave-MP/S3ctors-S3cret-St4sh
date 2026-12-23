---@meta

tes3 = tes3

---@class ReadOnlyTable: table A table, but, one which may not be written to or have its metatable changed
---@class StrictReadOnlyTable: table A table, but, one which may not be written to or have its metatable changed. This version will throw if one indexes the table with a key which doesn't exist.
---@class UpdatingSettingTable: table<any, any> A table which is constructed with an explicit association with a player storage section. Values inside this table automatically update according to changes in the storage group.

---@class S3maphoreCoreSettings: UpdatingSettingTable
---@field BannerEnabled boolean
---@field BattleEnabled boolean
---@field DebugEnable boolean
---@field ExploreEnabled boolean
---@field ForceFinishTrack boolean
---@field ForcePlaylistChangeOnFriendlyExteriorTransition boolean
---@field ForcePlaylistChangeOnHostileExteriorTransition boolean
---@field ForcePlaylistChangeOnOverworldTransition boolean
---@field FadeOutDuration number
---@field MusicEnabled boolean
---@field PlayerTargetedCombatOnly boolean
---@field ScanAdjacentExteriorCells boolean
---@field StingersEnabled boolean
---@field CombatHealthThreshold number
---@field CombatLevelGap integer

---@class InterruptModes: StrictReadOnlyTable
---@field Me 0
---@field Other 1
---@field Never 2
---@field Override 3

---@class TimeMap: StrictReadOnlyTable
---@field [0] 'night'
---@field [1] 'morning'
---@field [2] 'afternoon'
---@field [3] 'evening'

---@class StateChangedFlags: StrictReadOnlyTable
---@field TOD 1
---@field MOVEMENT 2
---@field SPELL_SCHOOL 4
---@field STANCE 8
---@field GLOBAL 64
---@field KILLS 256
---@field NEARBY 128
---@field SPEAKER 32
---@field WORLD_MUSIC 512

---@class StateChangeReasons: StrictReadOnlyTable
---@field Died 'DIED'
---@field Disabled 'DSBL'
---@field NoPlaylist 'NPLS'
---@field PlaylistChanged 'PLCH'
---@field Silence 'SLNC'
---@field SpecialTrackPlaying 'SPTR'
---@field TrackChanged 'TRCH'

---@class S3maphorePlaylistEditorWorking
---@field kind string
---@field source string?
---@field properties table<string, any>
---@field condition table?

---@class S3maphorePlaylistEditorSession
---@field id string? The open playlist.
---@field working S3maphorePlaylistEditorWorking? The copy being edited; nil when the playlist is read-only.
---@field saved S3maphorePlaylistEditorWorking? What the working copy was opened as; nil for a playlist never saved.
---@field readOnly string? Why the open playlist cannot be edited.
---@field invalid table<string, string> Problems by field, for text that cannot be stored as typed.
---@field open fun(id: string)
---@field idProblem fun(id: string): string?
---@field create fun(id: string, category: 'Explore'|'Battle'|'Special'|'Stinger', condition?: S3maphoreConditionNode, description?: string, trigger?: string): string?
---@field details S3maphorePlaylistEditorDetails
---@field song fun(path: string): S3maphoreDetails
---@field songDiffers fun(path: string): boolean
---@field restoreSong fun(path: string)
---@field dirty fun(): boolean
---@field setInvalid fun(field: string, problem?: string)
---@field clearInvalid fun()
---@field problem fun(): string?
---@field save fun(): boolean, string?
---@field copySong fun(path: string, id: string): string? Adds a song to a playlist and saves that one.
---@field canRevert fun(): boolean
---@field revertDeletes fun(): boolean
---@field revert fun(): string?
---@field discard fun()
---@field refresh fun()
---@field conditionDiffers fun(): boolean
---@field restoreCondition fun()
---@field lockedCategory fun(): string?
---@field condition fun(): S3maphoreConditionNode
---@field setCondition fun(root: S3maphoreConditionNode)
---@field export fun(isSongbook?: boolean): string?, string?
---@field paste fun(text: string): string? Opens a playlist from what `export` gave someone. Returns why it cannot.
---@field parseSeconds fun(text: string): number?, string?

---The names and credits being edited along with a playlist.
---@class S3maphorePlaylistEditorDetails
---@field playlist S3maphoreDetails
---@field songs table<string, S3maphoreDetails> By track path.

---@class S3maphorePlaylistEditorDetailFieldsOptions
---@field context S3maphorePlaylistEditorContext
---@field details S3maphoreDetails
---@field fields string[]
---@field needsTitle boolean?

---@class S3maphorePlaylistCatalog
---@field adopt fun(playlist: S3maphorePlaylist): S3maphorePlaylistEditorWorking What a playlist file says, as a playlist of the player's own.
---@field canCreate fun(id: string): boolean
---@field canEdit fun(id: string): boolean
---@field category fun(priority: number): string
---@field commit fun(id: string, entry: S3maphorePlaylistEditorWorking)
---@field copy fun(value: any): any
---@field delete fun(id: string)
---@field delta fun(id: string, draft: S3maphorePlaylistEditorWorking): S3maphorePlaylistEditorWorking?
---@field documentDiagnostic fun(): string?
---@field draft fun(id: string): S3maphorePlaylistEditorWorking
---@field entry fun(id: string): S3maphorePlaylistEditorWorking?
---@field equals fun(a: any, b: any): boolean
---@field info fun(id: string): table?
---@field kind fun(playlist: { priority: number, trigger: string? }): S3maphorePlaylistKind
---@field revision fun(): integer A number that is another one after every change to the playlists.
---@field sections fun(): table<string, S3maphorePlaylistRow[]>
---@field source fun(id: string): { condition: S3maphoreStoredCondition, owner: string, playlist: S3maphorePlaylist }?

---@class S3maphorePlaylistRow
---@field id string
---@field isNew boolean Whether no playlist file defines it.
---@field status string What the list says beside its name, by the message's name. Empty for nothing.

---@class S3maphoreConditionNode
---@field kind 'and'|'or'|'not'|'rule'|'state'|'own' `own` is what the playlist's file decides with its own Lua.
---@field children S3maphoreConditionNode[]? The conditions of an `and` or `or`.
---@field child S3maphoreConditionNode? What a `not` negates.
---@field id string? The rule or state.
---@field args any[]? What a rule is called with.
---@field op string? How a state is compared.
---@field value string|number|boolean? What a state is compared with.

---@class S3maphoreConditionSpec
---@field kind 'rule'|'state'
---@field id string
---@field question 'Where'|'When'|'Fighting'|'Talking'|'You'|'Modders' What it is listed under.
---@field arguments string[]
---@field valueType 'boolean'|'number'|'string'?
---@field choices string[]? Everything a state can be.
---@field closed boolean? Nothing can be typed that is not on the list of options.
---@field exact boolean? Its ranges are mostly one value.
---@field here 'place'|'region'|'weather'|'grid'|'marker'|'object'? What it takes from where the player is.
---@field defaults table<string, number>? What a new rule has for its numbers, by the kind of argument.
---@field options string? The kind of thing it is filled in with, for `Choices`.
---@field percent boolean? A share of 1, shown as a percentage.
---@field titled boolean? Its values are names, stored in lower case.

---@alias S3maphoreNames string[]|table<string, true>

---A range for each name. A plain number is the only one that matches.
---@alias S3maphoreRanges table<string, number|NumericPresenceMapData>

---How a playlist file says when a playlist plays: `condition = When.all { When.isInCombat(false) }`.
---One for each rule, and one for each state. A state is compared with `==`, or with what is given
---first: `When.normalizedHealth('<', 0.5)`.
---@class S3maphoreWhen
---@field all fun(conditions: S3maphoreConditionNode[]): S3maphoreConditionNode Matches when each of them does.
---@field any fun(conditions: S3maphoreConditionNode[]): S3maphoreConditionNode Matches when one of them does.
---@field isNot fun(condition: S3maphoreConditionNode): S3maphoreConditionNode
---@field cellNameMatch fun(patterns: CellMatchPatterns): S3maphoreConditionNode
---@field cellNameExact fun(names: S3maphoreNames): S3maphoreConditionNode
---@field region fun(regions: S3maphoreNames): S3maphoreConditionNode
---@field localMerchantType fun(services: ServiceType[]|table<ServiceType, true>): S3maphoreConditionNode
---@field exteriorGrid fun(squares: S3maphoreCellGrid[]): S3maphoreConditionNode
---@field musicMarker fun(names: S3maphoreNames): S3maphoreConditionNode
---@field nearObject fun(objects: S3maphoreNames, distance: number): S3maphoreConditionNode Also takes one of the `Tilesets`.
---@field nearObjectMatch fun(patterns: CellMatchPatterns, distance: number): S3maphoreConditionNode
---@field tilesetShare fun(objects: S3maphoreNames, share: number): S3maphoreConditionNode Takes one of the `Tilesets`, and a share of 1.
---@field peopleNearby fun(people: integer, distance: number): S3maphoreConditionNode
---@field timeOfDay fun(minHour: integer, maxHour: integer): S3maphoreConditionNode
---@field weatherType fun(weathers: S3maphoreNames): S3maphoreConditionNode
---@field journal fun(quests: S3maphoreRanges): S3maphoreConditionNode
---@field globalVariable fun(variables: S3maphoreRanges): S3maphoreConditionNode
---@field killCount fun(counts: S3maphoreRanges): S3maphoreConditionNode
---@field combatTargetType fun(kinds: TargetType[]|CombatTargetTypeMatches): S3maphoreConditionNode
---@field combatTargetMatch fun(patterns: string[]): S3maphoreConditionNode
---@field combatTargetExact fun(names: S3maphoreNames): S3maphoreConditionNode
---@field combatTargetClass fun(classes: S3maphoreNames): S3maphoreConditionNode
---@field combatTargetFaction fun(factions: S3maphoreRanges): S3maphoreConditionNode
---@field combatTargetLevelDifference fun(levels: LevelDifferenceMap): S3maphoreConditionNode
---@field combatTargetTagged fun(tags: string[]): S3maphoreConditionNode
---@field dynamicStatThreshold fun(stats: StatThresholdMap): S3maphoreConditionNode
---@field fightingVampires fun(): S3maphoreConditionNode
---@field isTalking fun(isTalking: boolean?): S3maphoreConditionNode
---@field talkingTo fun(people: S3maphoreNames): S3maphoreConditionNode By record ID.
---@field talkingToFaction fun(factions: S3maphoreNames): S3maphoreConditionNode
---@field talkingToClass fun(classes: S3maphoreNames): S3maphoreConditionNode
---@field talkingToRace fun(races: S3maphoreNames): S3maphoreConditionNode
---@field objectExact fun(objects: S3maphoreNames): S3maphoreConditionNode Also takes one of the `Tilesets`.
---@field typeCount fun(count: { type: string, min: number?, max: number? }): S3maphoreConditionNode
---@field staticContentFile fun(files: S3maphoreNames): S3maphoreConditionNode
---@field cellHasTag fun(tags: string[]): S3maphoreConditionNode
---@field cellContainsTagged fun(tags: string[]): S3maphoreConditionNode
---@field contentTag fun(tags: string[]): S3maphoreConditionNode
---@field cellIsExterior fun(is?: boolean): S3maphoreConditionNode
---@field cellIsWilderness fun(is?: boolean): S3maphoreConditionNode
---@field cellHasHostileActors fun(is?: boolean): S3maphoreConditionNode
---@field areaHasHostileActors fun(is?: boolean): S3maphoreConditionNode
---@field atMarkerCenter fun(is?: boolean): S3maphoreConditionNode
---@field cellHasWater fun(is?: boolean): S3maphoreConditionNode
---@field nearWorldMusic fun(is?: boolean): S3maphoreConditionNode
---@field isInCombat fun(is?: boolean): S3maphoreConditionNode
---@field isExploring fun(is?: boolean): S3maphoreConditionNode
---@field playlistTimeOfDay fun(period: TimeOfDay): S3maphoreConditionNode
---@field movementMode fun(mode: S3maphoreMovementMode): S3maphoreConditionNode
---@field selectedSpellSchool fun(school: string): S3maphoreConditionNode
---@field normalizedHealth fun(comparison: string|number, share?: number): S3maphoreConditionNode
---@field normalizedMagicka fun(comparison: string|number, share?: number): S3maphoreConditionNode
---@field normalizedFatigue fun(comparison: string|number, share?: number): S3maphoreConditionNode
---@field objectCount fun(comparison: string|number, count?: number): S3maphoreConditionNode
---@field cellWaterLevel fun(comparison: string|number, level?: number): S3maphoreConditionNode

---@class S3maphoreStoredCondition
---@field version integer
---@field root S3maphoreConditionNode

---@class S3maphoreChoice
---@field value string
---@field label string
---@field detail string? What tells it from another with the same label.

---An argument of a rule that is one number.
---@class S3maphoreNumberArgument
---@field label string The message its field is called by.
---@field parse fun(text: string): number?, string?
---@field shown fun(value: number): number What its field says for a stored value.
---@field spoken fun(value: number): string|number What a summary is filled in with.

---Whether the player is near one of some objects, and what is needed to not ask that too often.
---@class S3maphoreNearQuestion
---@field recordIds string[]
---@field distance number
---@field isNear boolean
---@field told boolean The answer playlists were last picked by.
---@field revision integer Of the placements it was asked for.
---@field xs number[] Where the objects are.
---@field ys number[]
---@field zs number[]
---@field count integer How many objects there are.
---@field x number Where the player was.
---@field y number
---@field z number
---@field slack number How far from there the player can go before the answer can change.

---Whether there are enough people within a distance.
---@class S3maphoreCrowdQuestion
---@field people integer
---@field distance number
---@field leave number
---@field count integer
---@field isCrowd boolean
---@field told boolean The answer playlists were last picked by.

---@class S3maphoreRecordMatches
---@field asked integer How many texts were looked for.
---@field count integer How many there are, which can be more than are listed.
---@field missing string[] The texts that are in no ID.
---@field recordIds string[]

---@class S3maphoreConditionColumn
---@field key string
---@field label string
---@field options string?
---@field parse fun(text: string): any, string?
---@field width number

---@class S3maphoreConditionField
---@field key string
---@field kind 'choice'|'list'|'rows'|'text'
---@field label string
---@field value any
---@field blank (fun(): table)? A new row, for a field of rows.
---@field choices any[]?
---@field closed boolean?
---@field columns S3maphoreConditionColumn[]? What each row is made of.
---@field here 'place'|'region'|'weather'|'grid'|'marker'|'object'?
---@field check (fun(items: string[]): string?)? What is wrong with a list, which can be stored all the same.
---@field labels table<any, string>? What to call each choice, where that is not its value.
---@field options string?
---@field rebuilds boolean? Its value decides which other fields there are.
---@field width number?
---@field emptyHint string? What an empty list means for the condition.
---@field parse (fun(text: string): any, string?)?
---@field store fun(node: S3maphoreConditionNode, value: any)

---@class S3maphoreConditionRow
---@field kind 'condition'|'add'
---@field path integer[] The condition, with any NOT around it.
---@field innerPath integer[] The condition inside those NOTs.
---@field depth integer
---@field node S3maphoreConditionNode?
---@field negated boolean?
---@field summary string?

---@class S3maphorePlaylistEditorPane
---@field element openmw.ui.Element
---@field rebuild fun()
---@field destroy fun()

---@class S3maphorePlaylistEditorPage
---@field build fun(ui: H3UI.Scope, size: openmw.util.Vector2): openmw.ui.LayoutOrElement[]
---@field cancel fun(): boolean Closes what is open on the page. False when nothing is.
---@field copying (fun(): string?, string?)? The song that waits for a playlist to be copied to, and its name.
---@field follow fun()? Shows which song plays now.
---@field intent (fun(intent: 'use'|'remove'): boolean)? Does what the button is for. False when there is nothing to do it to.
---@field reset fun() Forgets where the player was, for another playlist.
---@field start fun()? Opens the page on what there is to do first.
---@field stopCopying fun()?

---@class S3maphorePlaylistEditorStripState
---@field names integer? The revision of the metadata.
---@field desired S3maphorePlaylist?
---@field enabled boolean?
---@field listening boolean?
---@field playlistId string?
---@field quiet integer?
---@field track string?

---@class S3maphorePlaylistEditorStrip
---@field Height number
---@field build fun(ui: H3UI.Scope, size: openmw.util.Vector2): openmw.ui.Layout
---@field close fun()
---@field update fun(): boolean Shows what changed. True when that was more than a countdown.

---@class S3maphorePlaylistEditorNewPage
---@field build fun(ui: H3UI.Scope, size: openmw.util.Vector2): openmw.ui.LayoutOrElement[]
---@field reset fun()

---@class S3maphorePlaylistEditorList
---@field build fun(ui: H3UI.Scope, size: openmw.util.Vector2): openmw.ui.LayoutOrElement[]
---@field displayName fun(id: string): string
---@field first fun(): string? The first playlist of the category on show.
---@field markSelected fun() Marks the playlist that is open.
---@field reveal fun(id: string) Shows the category a playlist is in.

---@class S3maphorePlaylistEditorTrackRow
---@field element openmw.ui.Element
---@field layout openmw.ui.Layout
---@field scope H3UI.Scope

---@class S3maphorePlaylistEditorContext
---@field session S3maphorePlaylistEditorSession
---@field browse fun(id?: string) Opens the first playlist of a category, unless there is work to lose.
---@field changed fun() The working copy changed; the header may have something new to say.
---@field leavePage fun() Leaves the page that covers the playlist's own.
---@field leaving fun(action: fun()) Does something that leaves the open playlist, once its unsaved changes are dealt with.
---@field rebuild fun() Draws the page and the header again.
---@field rebuildHeader fun()
---@field rebuildList fun()
---@field refocus fun(layout: openmw.ui.Layout) Moves keyboard focus, when the player is using it.
---@field select fun(id: string)
---@field show fun(id: string) Opens a playlist from another view.
---@field startNew fun()
---@field startPaste fun()

---@class S3maphorePlaylistEditorHere
---@field buildBody fun(ui: H3UI.Scope, size: openmw.util.Vector2): openmw.ui.LayoutOrElement[]
---@field buildHeader fun(ui: H3UI.Scope, size: openmw.util.Vector2): openmw.ui.LayoutOrElement[]
---@field buildList fun(ui: H3UI.Scope, size: openmw.util.Vector2): openmw.ui.LayoutOrElement[]
---@field reset fun()

---A place the player is in, and the rule that is true there.
---@class S3maphorePlaceAnswer
---@field kind 'spot'|'place'|'town'|'marker'|'region'
---@field label string
---@field name string
---@field rule S3maphoreConditionNode? Nil for a spot that is yet to be made.
---@field spot string? The ID of the player's own spot.

---Music to pick for a place: the playlist to borrow from, or a folder with its songs.
---@class S3maphoreMusicChoice
---@field label string
---@field folder string?
---@field lender string?
---@field tracks string[]?

---@class S3maphorePlaylistEditorAddon
---@field grouped boolean?
---@field key string|table
---@field sets S3maphorePlaylistSet[]
---@field title string

---@class S3maphorePlaylistEditorAddons
---@field buildBody fun(ui: H3UI.Scope, size: openmw.util.Vector2): openmw.ui.LayoutOrElement[]
---@field buildHeader fun(ui: H3UI.Scope, size: openmw.util.Vector2): openmw.ui.LayoutOrElement[]
---@field buildList fun(ui: H3UI.Scope, size: openmw.util.Vector2): openmw.ui.LayoutOrElement[]
---@field reveal fun(setId: string) Opens a set, or the group it is in.

---@class S3maphorePlaylistEditorSettings
---@field buildBody fun(ui: H3UI.Scope, size: openmw.util.Vector2): openmw.ui.LayoutOrElement[]
---@field buildHeader fun(ui: H3UI.Scope, size: openmw.util.Vector2): openmw.ui.LayoutOrElement[]
---@field buildList fun(ui: H3UI.Scope, size: openmw.util.Vector2): openmw.ui.LayoutOrElement[]
---@field cancel fun(): boolean Stops waiting for a key. False when it was not.
---@field follow fun() Called every frame.
---@field isPickingKey fun(): boolean Whether the next key or button, or the one pressed just now, is to be bound.
---@field onFocus fun(layout?: openmw.ui.Layout) Follows the control that has focus.
---@field onPress fun(device: H3UI.InputBindingDevice, button: integer): boolean Takes the key or button it waits for.
---@field reset fun()

---@class S3maphorePlaylistEditorSelectorOptions
---@field events table<string, openmw.async.Callback>?
---@field items string[]
---@field name string
---@field onSelect fun(index: integer)
---@field selected integer
---@field width? number The room there is for it. A value too long for that goes over two lines.

---@class S3maphorePlaylistEditorListenOptions
---@field enabled boolean
---@field listening boolean Whether it is what is listened to already.
---@field onActivate fun()

---@class S3maphorePlaylistEditorSwitchOptions
---@field label string
---@field name string
---@field onChange fun(value: boolean)
---@field value boolean

---@class S3maphorePlaylistEditorCopyTextOptions
---@field name string
---@field text string
---@field size openmw.util.Vector2
---@field position? openmw.util.Vector2
---@field multiline? boolean

---@class S3maphorePlaylistEditorLineOptions
---@field centered boolean?
---@field children openmw.ui.LayoutOrElement[]
---@field height number? For children that are taller than a line.
---@field name string
---@field width number

---@class S3maphorePlaylistEditorSheet
---@field build fun(options: S3maphorePlaylistEditorSheetOptions): openmw.ui.Layout
---@field bottom fun(): number How far down the next thing goes.
---@field close fun() Ends the card opened last.
---@field line fun(name: string, children: openmw.ui.LayoutOrElement[], centered?: boolean, height?: number): openmw.ui.Layout
---@field open fun(indent?: number, lineGap?: number) Starts a card around what comes next.
---@field paragraph fun(name: string, text: string, tone?: string) Text over as many lines as it needs.
---@field copyText fun(name: string, text: string) A line of text to select and copy.
---@field width fun(): number The width a line has inside the cards that are open.

---@class S3maphorePlaylistEditorOpenCard
---@field gap number What the lines around it go back to when it closes, as with `left` and `width`.
---@field left number
---@field top number
---@field width number

---@class S3maphorePlaylistEditorSheetOptions
---@field name string
---@field offset number
---@field onScroll fun(offset: number)

---@class S3maphorePriorityTier
---@field label string
---@field name string Its name in PlaylistPriority.
---@field value number

---@class S3maphorePriorityScale
---@field shift fun(priority: number, by: number): number?
---@field split fun(priority: number): S3maphorePriorityTier, number
---@field tiers fun(category?: string): S3maphorePriorityTier[]

---@class S3maphorePlaylistEditorActionOptions
---@field enabled boolean?
---@field label string
---@field labels string[]? Every label it can have. It is as wide as the longest needs.
---@field name string
---@field onActivate fun()
---@field tone string?

---@class S3maphorePlaylistEditorTextFieldOptions
---@field centered boolean? Whether the reason is centered in its width.
---@field height number? A line, if left out.
---@field multiline boolean?
---@field name string
---@field onChange fun(text: string): string? Returns why the text cannot be used.
---@field problem string? The reason to start with.
---@field problemWidth number
---@field value string
---@field width number

---@class S3maphorePlaylistEditorDialogAction
---@field label string
---@field name string
---@field onActivate fun()?
---@field tone string?

---@class S3maphorePlaylistEditorDialogOptions
---@field actions S3maphorePlaylistEditorDialogAction[]
---@field body string[] One entry a line.
---@field title string

---@class MusicManager
---@field Rules PlaylistRules
---@field STATE StateChangeReasons
---@field TIME_MAP TimeMap
---@field INTERRUPT InterruptModes
---@field STATE_FLAGS StateChangedFlags
---@field chosenPlaylist S3maphorePlaylist? The playlist that won, which decides what may interrupt it.
---@field currentPlaylist S3maphorePlaylist? The playlist the track is from: the one that won, or one it borrows from.
---@field currentTrack string?
---@field deckFor fun(priority: number, trigger?: string): S3maphorePlaylist[] A trigger is for the stingers, whatever the priority.
---@field stingerPlaylists S3maphorePlaylist[]
---@field deckFor fun(priority: number): S3maphorePlaylist[]
---@field clearNowPlaying fun()
---@field forgetPlayback fun()
---@field isSilent fun(): boolean
---@field desiredPlaylist S3maphorePlaylist? What the playlists are to play next, or go on playing.
---@field finishedPlaylists table<S3maphorePlaylist, boolean> Playlists that played their one track and are off until the next load.
---@field forceSkip boolean
---@field getNowPlaying fun(): S3maphoreNowPlaying
---@field setNowPlaying fun(eventData: S3maphorePlaybackChangeEventData)
---@field requestSkip fun()
---@field playlistMetadata S3maphoreMusicMetadataRegistry
---@field playlistTracksOrder table<string, string[]>
---@field registrationOrder integer
---@field registeredPlaylists table<string, S3maphorePlaylist>
---@field getDeathTrack fun(): string
---@field resetDeathTrack fun()
---@field setDeathTrack fun(path: string)

---@class SilenceData: UpdatingSettingTable
---@field GlobalSilenceToggle boolean
---@field GlobalSilenceChance number
---@field ExploreSilenceMin integer
---@field ExploreSilenceMax integer
---@field BattleSilenceMin integer
---@field BattleSilenceMax integer
---@field time number
---@field lastTime number
---@field silenceActive fun(): boolean
---@field updateSilenceParams fun(self, newPlaylist: S3maphorePlaylist)

---@class PlaylistState
---@field cellHasWater boolean
---@field nearWorldMusic boolean Whether an object that plays music is in hearing range.
---@field cellIsExterior boolean
---@field cellIsWilderness boolean Outdoors, where the place has no name of its own.
---@field cellName string
---@field cellId string
---@field cellWaterLevel number?
---@field objectsByRecord table<string, integer>
---@field objectsByType table<string, integer>
---@field objectsByContentFile table<string, integer>
---@field staticObjectContentFiles string[]
---@field cellHasHostileActors boolean
---@field areaHasHostileActors boolean
---@field killCounts table<string, number>
---@field globalVariables table<string, number> What the global variables of MWScript are. Nil until the variable was read, which asking for it starts, and when there is none of that name.
---@field objectCount number
---@field combatTargets openmw.LObject[]
---@field currentGrid ExteriorGrid?
---@field isExploring boolean
---@field isInCombat boolean
---@field nearestRegion string?
---@field playlistTimeOfDay TimeOfDay
---@field normalizedHealth number
---@field normalizedMagicka number
---@field normalizedFatigue number
---@field movementMode S3maphoreMovementMode
---@field weather string
---@field selectedSpellSchool string?
---@field musicPlace string? The Name of the music marker the player is near, in lower case.
---@field musicPlaceSince number? The simulation time at which they came near it.
---@field atMarkerCenter boolean Whether they are in the inner half of one of its markers.
---@field isTalking boolean Whether a conversation is open.
---@field speaker S3maphoreSpeaker? Who it is with.

---Whoever the player is talking to. Every ID is in lower case.
---@class S3maphoreSpeaker
---@field class string? Nil for a creature.
---@field factions table<string, true>
---@field race string? Nil for a creature.
---@field recordId string

---What a theme can be for.
---@class S3maphoreSpeakerKind
---@field find fun(id: string): any The record of an ID in lower case, or nil.
---@field rule string The rule that asks for it.

---@class CellMatchPatterns
---@field disallowed string[]?
---@field allowed string[]

---@class CombatTargetChangedData
---@field actor openmw.LObject? Don't think this should ever be nil, but the `actor` field represents whomever has entered or exited combat
---@field targets openmw.LObject[] List of targets whom this actor is in combat with. If the array is empty, the target has left combat for one or another reason.

---@alias CombatTargetTypeMatches table<TargetType, true>

---@alias TimeOfDay
---| 'night'
---| 'morning'
---| 'afternoon'
---| 'evening'

--- Alias for defining S3maphore rules for object record ids allowing or disallowing playlist selection
---@alias IDPresenceMap table<string, boolean>

--- Describes either the relative or absolute level difference between the player and a given target.
--- Both fields are technically optional, but one of the two must exist.
--- Negative level differences indicate the player is a higher level than the target,
--- whereas a positive one indicates the target is a higher level than the player
---@class LevelDifferenceMap
---@field absolute NumericPresenceMapData?
---@field relative NumericPresenceMapData?

---@alias NumericPresenceMap table<string, NumericPresenceMapData>

---@class NumericPresenceMapData
---@field min number? if omitted, uses 0.0
---@field max number? If omitted, then math.huge is used

--- Data type used to bridge one playlist into another, or to extend
---@class PlaylistFallback
---@field playlistChance number? optional float between 1 and 0 indicating the chance for a fallback playlist to be selected. If not present, the chance is always 50%
---@field playlists string[]? array of fallback playlists from which to select tracks. No default values and not required.
---@field tracks string[]? relative tracks to append under the music/ VFS directory

---@class PlaylistSilenceParams
---@field min integer? minimum possible duration for this silence track; defaults to 0
---@field max integer? maximum possible duration for this silence track; defaults to 30
---@field chance number? probability that this playlist will use silence between tracks; defaults to 1

---@class QueuedEvent
---@field name string? the name of the event to send. If nil, no event will be sent.
---@field data any the data to send with the event

--- Player cell name/id mapped to the memory address of the table being looked up. Only used in the most expensive rulesets
---@alias S3maphoreCacheKey string

--- Special class for handling exterior grids.
--- Used for special circumstances in which playlists should only run in *particular* exterior cells
---@class S3maphoreCellGrid
---@field x integer
---@field y integer

---@class S3maphoreLoadProgress
---@field currentFile string last file under Playlists/ the loader started reading
---@field playlistCount integer playlists registered so far

---@class S3maphorePlaybackParamsTable
---@field fadeOut number

--- Lookup table for storing the results of location-based matches
---@alias S3maphoreMatchCache table<string, boolean>

---@alias S3maphoreMovementMode
---| 'standing'
---| 'walking'
---| 'running'
---| 'sneaking'
---| 'swimming'
---| 'flying'

--- Bitsum of state flags indicating what changed, sent directly as the data argument
--- of the `S3maphoreStateChanged` event. Test individual flags with
--- `util.bitAnd(flags, MusicManager.STATE_FLAGS.TOD) ~= 0`.
---@alias S3maphoreStateChangedFlag integer

---@class S3maphorePlaylist
---@field id string name of the playlist
---@field priority number priority of the playlist, lower value means higher priority
---@field tracks string[]? list of tracks in the playlist. The `music/` prefix may be left out. If not provided, tracks will be loaded from the music/ subdirectory with the same name as the playlist ID.
---@field randomize boolean? if true, tracks will be played in random order. Defaults to false.
---@field active boolean? if true, the playlist is active and will be played. Defaults to true
---@field cycleTracks boolean? if true, the playlist will cycle through tracks. Defaults to true
---@field playOneTrack boolean? if true, the playlist will play only one track and then deactivate. Defaults to false
---@field silent boolean? if true, no music plays for as long as the playlist wins, and it needs no tracks. Defaults to false
---@field spots S3maphoreMusicSpot[]? Spots made in the game that its condition asks for.
---@field atMarker boolean? Whether it only plays at music markers, so that no song has to end first. Do not provide in the playlist definition, it is worked out from the condition.
---@field registrationOrder number? the order in which the playlist was registered, used for sorting playlists by priority. Do not provide in the playlist definition, it will be assigned automatically.
---@field interruptMode InterruptMode? whether a given playlist may be interrupted by another. It is optional while authoring; registration assigns a default or rejects the playlist. `INTERRUPT.Override` always overrides the current playlist when selected, including a current playlist using `INTERRUPT.Never` or when Finish Previous Track is enabled.
---@field condition S3maphoreConditionNode? When the playlist plays, made with `When`. The playlist window can read and change it. A playlist has this or an `isValidCallback`.
---@field isValidCallback ValidPlaylistCallback? The function used to determine whether or not a playlist should execute on this particular frame. The playlist window can only keep, extend or replace it.
---@field fallback PlaylistFallback?
---@field fadeOut number? Optional duration supplied by a playlist which indicates how long the fadeout between tracks should be. If not present then the global fadeOut setting is used.
---@field silenceBetweenTracks PlaylistSilenceParams?
---@field exclusions S3maphorePlaylistExclusions?
---@field trigger string? What sets it off. A playlist with one is a stinger: it plays one song each time, and never by itself.
---@field stinger S3maphoreStingerOptions? Only for one with a `trigger`.

---@alias S3maphoreStingerTrigger
---| 'discovery'
---| 'levelUp'
---| 'questStarted'
---| 'questCompleted'
---| 'combatWon'
---| 'bounty'
---| 'promotion'

---@alias S3maphoreStingerMode
---| 'overlay'
---| 'replace'

---@class S3maphoreStingerOptions
---@field mode S3maphoreStingerMode? Over the music, or instead of it. Defaults to 'overlay'.
---@field cooldown number? Seconds before the same trigger can set off another stinger. Defaults to 10.

---@class S3maphoreStingerControls
---@field replace fun(eventData: S3maphorePlaybackChangeEventData) Plays a song at once, whatever was about to play.

---@class S3maphoreStingersSave
---@field places table<string, true>? The places the player has found.

---What the global script is asked for the names of: the player, and the IDs of cells they were in.
---@class S3maphoreVisitedCellsRequest
---@field [1] openmw.GObject
---@field [2] string[]

---@alias S3maphorePlaylistTier
---| 'Special'
---| 'Battle'
---| 'Explore'

---What playlists compete within: a tier, or the stingers.
---@alias S3maphorePlaylistKind S3maphorePlaylistTier|'Stinger'

---@class S3maphorePlaylistExclusions
---@field playlists string[]? list of subdirectories to ignore when constructing a playlist. the `music/` prefix is inferred, so this field works the same way as playlist IDs.
---@field tracks string[]? explicit list of tracks to ignore when constructing a playlist. the `music/` prefix is inferred, so this field works the same way as playlist IDs.

---A song that played by itself.
---@class S3maphorePlayedSong
---@field playlistId string
---@field trackName string

---What the player chose to listen to, which would not play by itself.
---@class S3maphoreListening
---@field index integer Which of the tracks plays.
---@field playlistId string? The playlist they are from.
---@field tracks string[]

---What the core lets the player's buttons do.
---@class S3maphorePlayerControls
---@field interrupt fun() Whatever was about to play does not.
---@field replay fun(song: S3maphorePlayedSong)
---@field resume fun() The playlists pick what plays again.
---@field stream fun(track: string) Plays a song at once.

---@class S3maphoreNowPlaying
---@field playlistId string?
---@field reason S3maphoreStateChangeReason?
---@field trackName string? VFS path of the track that was last started.

---@class S3maphorePlaybackChangeEventData
---@field fadeOut number?
---@field cellId string? Cell in which a normal track change was requested.
---@field playbackEpoch integer? Playback generation for rejecting stale deferred track changes.
---@field playlistId string
---@field reason S3maphoreStateChangeReason
---@field sourcePlaylistId string? The playlist the track is from, which is another one when `playlistId` borrowed it.
---@field trackName string VFS path of the track being played

---@class S3maphorePlayback
---@field rules PlaylistRules
---@field state PlaylistState

---@class CombatState
---@field actorIsInCombat fun(actorId: string): boolean Whether S3maphore currently tracks the given actor as a combat target.
---@field batchPoll fun(dt: number) Batch per-frame combat target polling across nearby actors.
---@field getCombatTargets fun(): ReadOnlyTable Live read-only array of current combat targets.
---@field isInCombat fun(): boolean Whether the player is in combat, independent of music settings. Raw combat-target check; does not consider BattleEnabled.
---@field onHit fun(): boolean Handle a hit event; returns whether combat state changed as a result.
---@field onTargetsChanged fun(actor: openmw.LObject, targets: openmw.LObject[]) Handle target list changes.
---@field recomputeState fun() Recompute the internal combat state and update PlaylistState accordingly.
---@field resetPollCycle fun() Reset actor polling to start from the beginning (call on cell transitions).

---@alias ServicesOffered table<ServiceType, boolean>

---@alias ServiceType
---| 'Apparatus'
---| 'Armor'
---| 'Barter'
---| 'Books'
---| 'Clothing'
---| 'Enchanting'
---| 'Ingredients'
---| 'Lights'
---| 'Misc'
---| 'MagicItems'
---| 'Repair'
---| 'RepairItem'
---| 'Spellmaking'
---| 'Spells'
---| 'Training'
---| 'Travel'
---| 'Picks'
---| 'Potions'
---| 'Probes'
---| 'Weapon'

---@class StatThresholdMap
---@field health NumericPresenceMapData?
---@field magicka NumericPresenceMapData?
---@field fatigue NumericPresenceMapData?

---@alias TargetType
---| 'npc'
---| 'humanoid'
---| 'undead'
---| 'daedra'
---| 'creatures'

---@alias ValidPlaylistCallback fun(playback: S3maphorePlayback): boolean? a function that returns true if the playlist is valid for the current context.

---@alias VampireType
---| 'quarra'
---| 'aundae'
---| 'berne'

---@alias VampireTypes VampireType[]

---@class CellObjectPresence
---@field byRecord table<string, number>
---@field byType table<string, number>
---@field byContentFile table<string, number>
---@field staticContentFiles string[]
---@field placements S3maphorePlacement[] The objects of watched records.

---Where an object of a watched record is.
---@class S3maphorePlacement
---@field id string
---@field recordId string
---@field scale number
---@field x number
---@field y number
---@field z number

---An activator that is a music marker.
---@class S3maphoreMusicMarker
---@field place string The ID of the place it is a part of.
---@field radius number At a scale of 1.
---@field recordId string

---Everywhere there is a marker of the same Name.
---@class S3maphoreMusicPlace
---@field id string Its name in lower case.
---@field name string
---@field recordId string The first marker of it, for a problem to name.

---@class S3maphoreMusicMarkers
---@field markers S3maphoreMusicMarker[]
---@field places S3maphoreMusicPlace[]|table<string, S3maphoreMusicPlace> In order, and by ID.
---@field strays S3maphoreMusicPlace[] What looks like a marker, but has the ID of something else.
---@field templates string[] The markers to make others from, which have no Name.

---A music marker in one of the cells that were looked through.
---@class S3maphorePlacedMarker
---@field isOwn boolean? Whether it is a spot of the player's own.
---@field isSpot boolean? Whether it is a spot made in the game, and no marker.
---@field place string
---@field radius number
---@field x number
---@field y number
---@field z number

---A place someone gave music to while standing in it.
---@class S3maphoreMusicSpot
---@field id string In lower case. Conditions ask for it as for the name of a music marker.
---@field name string
---@field radius number
---@field space string The ID of the cell indoors, or of the world outdoors.
---@field x number
---@field y number
---@field z number

---A music marker that S3maphore ships.
---@class S3maphoreMarkerSize
---@field id string
---@field radius number At its usual scale.

---What the player asks the global script for: the player, the cell they came from, the generation of
---the request, and every record to look for the objects of when those changed.
---@class S3maphorePresenceRequest
---@field [1] openmw.GObject
---@field [2] string?
---@field [3] integer
---@field [4] string[]?

---What a player asks the global script about global variables.
---@class S3maphoreGlobalVariableRequest
---@field player openmw.GObject
---@field listNames boolean? Whether to say which variables there are.
---@field watch string[]? What to look at besides what was asked for before, in lower case.

---What the global script says about global variables.
---@class S3maphoreGlobalVariableNews
---@field missing string[]? What was asked for and there is none of.
---@field names string[]? Every variable there is.
---@field values table<string, number>? The ones that changed.

---What a player asked for.
---@class S3maphoreGlobalVariableWatch
---@field known table<string, number|false> What the player was told. False for no such variable.
---@field names string[]
---@field player openmw.GObject

---@class S3maphoreStateWatcher
---@field update fun(dt: number): S3maphoreStateChangedFlag? Its flag when something changed.

---Playlists that do not come from a file in Playlists/.
---@class S3maphorePlaylistSource
---@field name string What is said to be loading.
---@field playlists fun(): S3maphoreSourcedPlaylist[]

---A folder inside of a music folder that plays under a condition of its own.
---@class S3maphoreFolderLayer
---@field name string In lower case.
---@field condition S3maphoreConditionNode Asked besides the condition of the music folder.

---@class S3maphoreFolderPlaylistOptions
---@field id string
---@field folder string Below music/.
---@field condition S3maphoreConditionNode When any of its songs may play.
---@field priority number Of the songs right in the folder. Each layer takes a number below it.
---@field battlePriority number Of the songs in `combat`.
---@field layers S3maphoreFolderLayer[]? The first that applies wins. Day and night when left out.

---@class S3maphoreMusicFolder
---@field name string In lower case.
---@field path string With a slash at the end.
---@field tracks string[] Every song in it, and in the folders in it.
---Music for a region: a folder of songs, or the songs of a playlist.
---@class S3maphoreScore
---@field folder string? Below music/.
---@field name string What its playlist is called. The same music has the same name.
---@field origin string The sound record or folder it comes from.
---@field tracks string[]?

---The regions that have the same scores.
---@class S3maphoreScoreGroup
---@field id string
---@field origin string
---@field regionIds string[]
---@field scores S3maphoreScore[]

---What a score can be the name of, by that name as NameMatch.fold has it.
---@class S3maphoreMusicNames
---@field folders table<string, string>
---@field playlists table<string, S3maphorePlaylist>

---@class S3maphoreCellScores: S3maphorePlaylistSource
---@field onNotFound fun(names: string[])

---What the player asks the global script for: which of these names are no place.
---@class S3maphoreCellNamesRequest
---@field names string[] In lower case.
---@field player openmw.GObject

---@class S3maphoreSourcedPlaylist
---@field origin string Where it comes from, for a problem to name.
---@field owner string What edits of it are saved under, which must not change between two starts.
---@field playlist S3maphorePlaylist

---One thing a songbook says in a list.
---@class S3maphoreSongbookValue
---@field line integer
---@field quoted boolean? In quotes, so it is taken as it is.
---@field text string

---A line of a songbook and what is under it.
---@class S3maphoreSongbookEntry
---@field entries S3maphoreSongbookEntry[]
---@field indent integer? The spaces before it. Nil when it is part of another line.
---@field inline boolean? The same words as the item it is in, read as a key and a value.
---@field isItem boolean? On a list, after a dash.
---@field key string?
---@field line integer
---@field list S3maphoreSongbookValue[]? What it says in [square brackets].
---@field quoted boolean?
---@field text string? What is after the colon, or the item itself.
---@field written string? A list in brackets as it stands there.

---@class S3maphoreSongbookRange
---@field isPercent boolean?
---@field max number?
---@field maxOpen boolean? The most is not part of it.
---@field min number?
---@field minOpen boolean? The least is not part of it.

---What there is to choose from, by the ways it can be written.
---@class S3maphoreSongbookOptions
---@field byLabel table<string, string[]>
---@field byValue table<string, string[]>
---@field exact table<string, string[]>
---@field labels string[]
---@field values string[]

---A playlist while it is read from a songbook.
---@class S3maphoreSongbookPlaylist
---@field details S3maphoreDetails
---@field fallback PlaylistFallback
---@field line integer Where it starts.
---@field playlist S3maphorePlaylist
---@field silence PlaylistSilenceParams
---@field songs table<string, S3maphoreDetails> What is said of its songs, by track path.

---Takes note of a mistake. Returns nothing, for a reader to return that.
---@alias S3maphoreSongbookReport fun(line: integer, reason: string): nil

---@alias S3maphoreSongbookField fun(entry: S3maphoreSongbookEntry, sheet: S3maphoreSongbookPlaylist, report: S3maphoreSongbookReport): boolean?
---What the objects of a record play, as the player script found it: a playlist, or songs of its own.
---@class S3maphoreWorldSourceChoice
---@field isSpeaker boolean Whether how large the object is says how far it is heard.
---@field playlistId string?
---@field tracks string[]?

---The same for the global script, with the songs there are right now.
---@class S3maphoreWorldSource
---@field isSpeaker boolean
---@field randomize boolean
---@field tracks string[] Empty while its playlist is off.

---@class S3maphoreWorldListener
---@field isListening boolean Whether the score is quiet.
---@field player openmw.GObject

---@class S3maphoreWorldMusicFailure
---@field recordId string
---@field track string The song that was tried last.

---An object that plays music.
---@class S3maphoreWorldMusician
---@field failures integer How many songs in a row did not start.
---@field index integer? The song that was started last.
---@field isActor boolean
---@field isHeard boolean Whether anyone is in hearing range.
---@field object openmw.GObject
---@field rank number The lowest play.
---@field recordId string
---@field scale number
---@field scan integer The last time the cells were looked through that it was in one.
---@field sounded boolean? Whether the song was heard since it was started.
---@field track string? What it plays.
---@field wait number Seconds until the next song.

---@class ExteriorCellData
---@field ids string[]
---@field presence CellObjectPresence
---@field hasHostileActors boolean

---@class CellPresence
---@field byRecord table<string, number>
---@field byType table<string, number>
---@field byContentFile table<string, number>
---@field staticContentFiles string[]
---@field placements S3maphorePlacement[] The objects of watched records, in every cell that is looked through.
---@field currentExteriorCellObjects CellObjectPresence? Object projection for the current exterior cell
---@field nearestRegion string?
---@field cellHasHostileActors boolean
---@field areaHasHostileActors boolean
---@field cellId string?
---@field generation integer?

---@class S3maphoreMusicMetadataBase
---@field title string Human-readable title
---@field artist string?
---@field album string?
---@field year integer?
---@field genre string?
---@field description string?
---@field source string?
---@field composer string?
---@field license string?

---@alias S3maphoreMetadataKind 'playlists'|'tracks'

---What the player can edit of a playlist's or track's metadata.
---@class S3maphoreDetails
---@field album string?
---@field artist string?
---@field composer string?
---@field description string?
---@field genre string?
---@field license string?
---@field source string?
---@field title string?
---@field year integer?

---What the player changed, by lowercase playlist ID or track path, and then by field. False is a field
---that was cleared.
---@class S3maphoreMetadataSave
---@field playlists table<string, table<string, string|number|false>>
---@field tracks table<string, table<string, string|number|false>>
---@field version integer

---@class S3maphoreTrackMetadata: S3maphoreMusicMetadataBase

---@class S3maphorePlaylistMetadata: S3maphoreMusicMetadataBase

---A mod or folder that music comes from.
---@class S3maphorePlaylistSetSource
---@field name string
---@field link? string Where to find it, as a whole web address.

---A set of playlists that is switched on or off as one, described by the `set` of a metadata file.
---@class S3maphorePlaylistSet
---@field id string
---@field title string
---@field description? string What it plays and where, in a sentence.
---@field enabled? boolean Whether it is on until the player says otherwise. True if left out.
---@field group? string The heading it is listed under, with other sets of the same group.
---@field needs? S3maphorePlaylistSetSource[] What its music can come from. One of them is enough.
---@field replaces? string[] The IDs of sets it plays instead of when both are on.

---@class S3maphorePlaylistSetsSave
---@field switches table<string, boolean> what the player chose, by set ID

---@class S3maphoreLoadProblem
---@field detail? string the error, on one line
---@field file string
---@field reason string what is wrong, for a player to read

---@class S3maphoreKeySlot
---@field default? openmw.input.KeyCode the key that is bound on first install
---@field device 'keyboard'|'controller' what it takes; a mouse button counts as a key
---@field id string the ID of the binding in OpenMW's own list

---@class S3maphoreKeyTrigger
---@field help string the message that says more about it
---@field key string the trigger
---@field name string the message it is called by
---@field slots S3maphoreKeySlot[]

---@class S3maphoreSetting
---@field default boolean|number
---@field isShare boolean? Whether it is stored from 0 to 1 and shown as a percentage.
---@field isWhole boolean? Whether it must be a whole number.
---@field key string
---@field longest string? The setting it must not go over.
---@field max number? The most that can be entered. Nothing can be below 0.
---@field needs string? The setting that has to be on for it to matter.
---@field shortest string? The setting it must not go under.
---@field step number? How far one press moves a number, as it is shown.

---@class S3maphoreSettingGroup
---@field name string The message it is called by.
---@field section string The storage section its settings are in.
---@field settings S3maphoreSetting[]

---@class S3maphoreMusicMetadataRegistry
---@field getDetails fun(kind: S3maphoreMetadataKind, id: string, original?: boolean): S3maphoreDetails A copy to edit, with the player's changes unless `original` is set.
---@field isEdited fun(kind: S3maphoreMetadataKind, id: string): boolean Whether the player changed it.
---@field readDetails fun(raw: any): S3maphoreDetails What can be edited of what a metadata file says.
---@field load fun(data: any) Takes in what a saved game kept.
---@field revision fun(): integer A number that is another one after every change.
---@field save fun(): S3maphoreMetadataSave
---@field setDetails fun(kind: S3maphoreMetadataKind, id: string, details: S3maphoreDetails) Changes it for this saved game.
---@field getPlaylistSet fun(playlistId: string): string?
---@field getSet fun(setId: string): S3maphorePlaylistSet?
---@field iterSets fun(): fun(state: table<string, S3maphorePlaylistSet>, key: string?): string, S3maphorePlaylistSet
---@field getPlaylistDisplayName fun(id: string): string
---@field getTrackDisplayName fun(path: string): string
---@field getPlaylistMetadata fun(id: string): S3maphorePlaylistMetadata?
---@field getTrackMetadata fun(trackPath: string): S3maphoreTrackMetadata?
---@field loadYamlFile fun(path: string, text?: string) The text is what it says, if that is only a part of the file.
---@field iterPlaylists fun(): fun(state: table<string, S3maphorePlaylistMetadata>, key: string?): string, S3maphorePlaylistMetadata
---@field iterTracks fun(): fun(state: table<string, S3maphoreTrackMetadata>, key: string?): string, S3maphoreTrackMetadata

---@class openmw.interfaces
---@field S3maphore? openmw.interfaces.S3maphore

---@alias TrackChangedHandler fun(eventData: S3maphorePlaybackChangeEventData): boolean?

---S3maphore music manager interface.
---
---Registered in Player context. Available from any context after the player script has initialized.
---
---Example usage:
---
---```lua
---local I = require('openmw.interfaces')
---
---- Skip the current track
---I.S3maphore.skipTrack()
---
---- Query current combat state
---local inCombat = I.S3maphore.state.isInCombat
---
---- Check what the player is fighting
---local undead = I.S3maphore.rules.combatTargetType { undead = true }
---
---- Register a custom playlist with region rules
---I.S3maphore.registerPlaylist {
---    id = 'MyRegionMusic',
---    priority = 900,
---    tracks = { 'my/ashlands.mp3', 'my/bittercoast.mp3' },
---    isValidCallback = function(playback)
---        return playback.rules.region { ['ashlands region'] = true }
---    end,
---}
---
---- Listen for track changes
---I.S3maphore.addTrackChangedHandler(function(eventData)
---    print(('Now playing: %s from %s'):format(eventData.trackName, eventData.playlistId))
---end)
---```
---@class openmw.interfaces.S3maphore
---@field skipTrack fun() Skip the currently playing track. The state machine naturally picks the next track or playlist.
---@field playSpecialTrack fun(trackPath: string, reason: S3maphoreStateChangeReason?) Play a one-off track, overriding normal playback until the track ends.
---@field playStinger fun(trigger: string): boolean Set off a trigger. Returns whether a stinger plays: there may be none for it here and now, or it may be too soon.
---@field overrideMusicEnabled fun(enabled: boolean?) Toggle music playback. Without an argument, inverts the current state.
---@field getEnabled fun(): boolean Whether music playback is currently enabled.
---@field setPlaylistActive fun(id: string, state: boolean) Enable or disable a registered playlist by ID for the current runtime session.
---@field getCurrentTrack fun(): string? VFS path of the currently playing track, or nil if nothing is playing.
---@field getCurrentTrackInfo fun(): S3maphorePlaylistMetadata?, S3maphoreTrackMetadata? Display metadata for the current playlist and track. Returns nil, nil if nothing is playing.
---@field getCurrentPlaylist fun(): ReadOnlyTable? Read-only snapshot of the currently active playlist, or nil.
---@field getRegisteredPlaylists fun(): ReadOnlyTable Read-only map of all registered playlists (id → playlist).
---@field listPlaylistFiles fun(): ReadOnlyTable Read-only array of recognized playlist file paths under the Playlists/ VFS directory.
---@field listPlaylistsByPriority fun(): string Formatted string of registered playlists sorted by priority (lowest first), intended for `luap` console inspection.
---@field getState fun(): ReadOnlyTable Read-only snapshot of the current PlaylistState. Prefer the `state` field for live read-only access.
---@field silenceTime fun(): number Current silence duration from the active playlist's silenceBetweenTracks params.
---@field registerPlaylist fun(playlist: S3maphorePlaylist) Register a playlist, auto-assigning tracks from folders, setting track order, and persisting activation state.
---@field addTrackChangedHandler fun(handler: TrackChangedHandler) Register a callback invoked on every track change.
---@field getDeathTrack fun(): string The current death track VFS path. Defaults to `music/special/mw_death.mp3`.
---@field setDeathTrack fun(path: string) Set the death track VFS path. Silently no-ops if the file does not exist.
---@field resetDeathTrack fun() Restore the death track to the default `music/special/mw_death.mp3`.
---@field playlistTimeOfDay fun(): TimeOfDay Current time-of-day bucket (night/morning/afternoon/evening), determined by the game clock.
---@field playlistMetadata S3maphoreMusicMetadataRegistry Metadata registry for playlist display names, track info, and YAML loading.
---@field const { STATE: StateChangeReasons, TIME_MAP: TimeMap, INTERRUPT: InterruptModes, STATE_FLAGS: StateChangedFlags } Constant enums for playback reasons, time-of-day buckets, interrupt modes, and state-change flag bitmasks.
---@field state PlaylistState Live read-only proxy over the current S3maphore runtime state. All fields forward to the real PlaylistState; writes throw.
---@field rules PlaylistRules All playlist rule functions for environment queries. Uses the same cached lookups as playlist isValidCallbacks.
---@field actorIsInCombat fun(actorId: string): boolean Whether S3maphore currently tracks the given actor as a combat target.
---@field getCombatTargets fun(): ReadOnlyTable Live read-only array of current combat targets.
---@field isInCombat fun(): boolean Whether the player is in combat, independent of music settings. See also `state.isInCombat` (settings-adjusted).
