using Mutagen.Bethesda;
using Mutagen.Bethesda.Plugins;
using Mutagen.Bethesda.Plugins.Records;
using Mutagen.Bethesda.Skyrim;

if (args.Length > 0 && args[0] == "--types")
{
    foreach (var type in typeof(Quest).Assembly.GetTypes().Where(t => args.Skip(1).Contains(t.Name)))
    {
        Console.WriteLine("TYPE " + type.FullName);
        if (type.IsEnum) Console.WriteLine(string.Join(",", Enum.GetNames(type)));
        foreach (var prop in type.GetProperties()) Console.WriteLine($"  {prop.PropertyType} {prop.Name}");
        foreach (var nested in type.GetNestedTypes()) if (nested.IsEnum) Console.WriteLine("  ENUM " + nested.Name + ": " + string.Join(",",Enum.GetNames(nested)));
    }
    return;
}
if (args.Length != 2) throw new ArgumentException("Usage: PluginBuilder <project-root> <Skyrim.esm>");
var root = Path.GetFullPath(args[0]);
var pluginPath = Path.Combine(root, "Dollform.esp");
var previousHash = Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(File.ReadAllBytes(pluginPath)));
var mod = SkyrimMod.CreateFromBinary(ModPath.FromPath(pluginPath), SkyrimRelease.SkyrimSE);
var vanilla = SkyrimMod.CreateFromBinary(ModPath.FromPath(args[1]), SkyrimRelease.SkyrimSE);
var tol = vanilla.Npcs.First(x => x.EditorID == "Tolfdir");
FormKey Local(uint id) => new(mod.ModKey, id);
var questKey = Local(0x900);
mod.Quests.Remove(questKey);
for (uint id = 0x911; id <= 0x915; id++) mod.Globals.Remove(Local(id));
for (uint id = 0x921; id <= 0x925; id++) mod.Globals.Remove(Local(id));
for (uint id = 0x940; id < 0x94A; id++) mod.DialogBranches.Remove(Local(id));
for (uint id = 0x960; id < 0x96A; id++) mod.DialogTopics.Remove(Local(id));
var adapter = new QuestAdapter { Version = 5, ObjectFormat = 2, FileName = "" };
adapter.Scripts.Add(new ScriptEntry { Name = "cfl_BodymorphLedger", Flags = ScriptEntry.Flag.Local });
var aliasScript = new QuestFragmentAlias { Version = 5, ObjectFormat = 2 };
aliasScript.Property.Alias = 0;
aliasScript.Property.Object.SetTo(questKey);
aliasScript.Scripts.Add(new ScriptEntry { Name = "cfl_BodymorphPlayerAlias", Flags = ScriptEntry.Flag.Local });
adapter.Aliases.Add(aliasScript);
var quest = new Quest(questKey, SkyrimRelease.SkyrimSE)
{
    EditorID = "cfl_BodymorphTrainingQuest", Name = "Studies in Living Alteration",
    Flags = Quest.Flag.StartGameEnabled, Priority = 50, QuestFormVersion = 65,
    VirtualMachineAdapter = adapter,
};
var playerAlias = new QuestAlias { ID = 0, Name = "Player", Type = QuestAlias.TypeEnum.Reference,
    Flags = QuestAlias.Flag.AllowReserved };
playerAlias.ForcedReference.SetTo(FormKey.Factory("000014:Skyrim.esm"));
quest.Aliases.Add(playerAlias);
var mentor = new QuestAlias { ID = 1, Name = "Tolfdir", Type = QuestAlias.TypeEnum.Reference,
    Flags = QuestAlias.Flag.Optional | QuestAlias.Flag.AllowReserved };
mentor.UniqueActor.SetTo(tol.FormKey);
quest.Aliases.Add(mentor);
var stage = new QuestStage { Index = 0, Flags = QuestStage.Flag.StartUpStage };
stage.LogEntries.Add(new QuestLogEntry { Entry = "Each of Tolfdir's lessons costs 100 gold. I must select the form under Magic > Powers and use the shout button to transform. Only practice in that form counts. At 10 points I can return to Tolfdir." });
quest.Stages.Add(stage);
var discovery = new QuestObjective { Index = 5, DisplayText = "Ask Tolfdir at the College of Winterhold about living Alteration" };
discovery.Targets.Add(new QuestObjectiveTarget { AliasID = 1 });
quest.Objectives.Add(discovery);
mod.Quests.Add(quest);
string[] forms = ["Dollform", "Horseform", "Cowform", "Rabbitform", "Trollform"];
string[] tasks = [
    "buy or sell for gold and close barter (+2, 20s cooldown)",
    "travel on foot or sprint",
    "eat or drink (+2 every 30s), produce milk or avoid combat",
    "sprint or sneak forward (about 10s per point)",
    "stay in combat (1 point per 10s, melee adds more)"
];
string[] lessons = [
    "Take the doll's shape before you shop. Buy or sell something, then leave the merchant's counter with more or less gold than you brought.",
    "Take Horseform and run. For extra credit, travel with at least half your carry weight. When prompted, sell any item and leave the merchant with more gold than you brought.",
    "Take Cowform. A meal or drink counts once every thirty seconds. Producing milk also counts. If none comes, stay out of combat for up to thirty-six seconds and time itself will count.",
    "The rabbit survives by movement, not armor. Sneak past danger, sprint, or slip away from a fight. Nurturing soul gems is another way to understand its nature.",
    "Troll flesh is formidable, but strength without control is a danger to its owner. Take the shape into battle and learn to direct its power. Beware fire."
];
string[] recognition = [
    "You have found composure beneath the gaze of others. The doll's shape answers you more readily now.",
    "You have learned to work with the stride and the burden. The courser's strength is becoming your own.",
    "You have learned to listen to the altered body's needs. That care is the beginning of mastery, not an embarrassment to it.",
    "Good. You have learned when to move and when to trust the shape. Keep your wits about you; speed does not make you invulnerable.",
    "Your strength is guided now, rather than merely unleashed. Keep practicing, and never mistake regeneration for immunity to flame."
];
for (int form = 1; form <= 5; form++)
{
    var ready = new GlobalFloat(Local((uint)(0x910 + form)), SkyrimRelease.SkyrimSE)
    { EditorID = $"cfl_BodymorphTrainingReady{form}", Data = 0 };
    mod.Globals.Add(ready);
        var progress = new GlobalShort(Local((uint)(0x920 + form)), SkyrimRelease.SkyrimSE)
    { EditorID = $"cfl_BodymorphLessonProgress{form}", Data = 0 };
    mod.Globals.Add(progress);
    quest.TextDisplayGlobals.Add(progress.ToLink<IGlobalGetter>());
    quest.Objectives.Add(new QuestObjective { Index = (ushort)(form * 10), DisplayText = $"Cast {forms[form - 1]} from Powers, then {tasks[form - 1]} (<Global={progress.EditorID}>/10)" });
    var objective = new QuestObjective { Index = (ushort)(form * 10 + 1), DisplayText = $"Return to Tolfdir about {forms[form - 1]}" };
    objective.Targets.Add(new QuestObjectiveTarget { AliasID = 1 });
    quest.Objectives.Add(objective);
    for (int finish = 0; finish <= 1; finish++)
    {
        uint offset = (uint)((form - 1) * 2 + finish);
        string prompt = finish == 0 ? $"Teach me {forms[form - 1]}. (100 gold)" : $"I have completed my {forms[form - 1]} practice.";
        var branch = new DialogBranch(Local(0x940 + offset), SkyrimRelease.SkyrimSE)
        { EditorID = $"cfl_BodymorphLessonBranch{offset}", Flags = DialogBranch.Flag.TopLevel, Category = DialogBranch.CategoryType.Player };
        branch.Quest.SetTo(questKey);
        var topic = new DialogTopic(Local(0x960 + offset), SkyrimRelease.SkyrimSE)
        { EditorID = $"cfl_BodymorphLessonTopic{offset}", Name = prompt,
          Category = DialogTopic.CategoryEnum.Topic, Subtype = DialogTopic.SubtypeEnum.Custom,
          SubtypeName = new RecordType("CUST"), Priority = 60 };
        topic.Quest.SetTo(questKey);
        topic.Branch.SetTo(branch.FormKey);
        branch.StartingTopic.SetTo(topic.FormKey);
        var vmad = new DialogResponsesAdapter { Version = 5, ObjectFormat = 2,
            ScriptFragments = new ScriptFragments { FileName = "cfl_BodymorphTrainerInfo",
                OnBegin = new ScriptFragment { ScriptName = "cfl_BodymorphTrainerInfo", FragmentName = "Fragment_0", ExtraBindDataVersion = 1 } } };
        var script = new ScriptEntry { Name = "cfl_BodymorphTrainerInfo", Flags = ScriptEntry.Flag.Local };
        script.Properties.Add(new ScriptIntProperty { Name = "FormId", Data = form, Flags = ScriptProperty.Flag.Edited });
        script.Properties.Add(new ScriptBoolProperty { Name = "CompleteLesson", Data = finish == 1, Flags = ScriptProperty.Flag.Edited });
        vmad.Scripts.Add(script);
        var info = new DialogResponses(Local(0x980 + offset), SkyrimRelease.SkyrimSE)
        { EditorID = $"cfl_BodymorphLessonInfo{offset}", VirtualMachineAdapter = vmad,
          Flags = new DialogResponseFlags { Flags = DialogResponses.Flag.ForceSubtitle | DialogResponses.Flag.NoLipFile } };
        info.Speaker.SetTo(tol.FormKey);
        info.Responses.Add(new DialogResponse { ResponseNumber = 1,
            Text = finish == 0 ? lessons[form - 1] : recognition[form - 1] });
        if (finish == 0) info.Responses.Add(new DialogResponse { ResponseNumber = 2,
            Text = $"Select {forms[form - 1]} under Powers and use your shout button to transform. Practice in that shape. Come back when your journal shows ten points." });
        if (finish == 0)
        {
            var goldCheck = new GetItemCountConditionData { RunOnType = Condition.RunOnType.Reference,
                ItemOrList = new FormLinkOrIndex<IItemOrListGetter>(null!, FormKey.Factory("00000F:Skyrim.esm")) };
            goldCheck.Reference.SetTo(FormKey.Factory("000014:Skyrim.esm"));
            info.Conditions.Add(new ConditionFloat { CompareOperator = CompareOperator.GreaterThanOrEqualTo, ComparisonValue = 100, Data = goldCheck });
        }
        info.Conditions.Add(new ConditionFloat { CompareOperator = CompareOperator.EqualTo, ComparisonValue = 1,
            Data = new GetIsIDConditionData { Object = new FormLinkOrIndex<IReferenceableObjectGetter>(null!, tol.FormKey) } });
        info.Conditions.Add(new ConditionFloat { CompareOperator = CompareOperator.EqualTo, ComparisonValue = finish == 0 ? 0 : 1,
            Data = new GetGlobalValueConditionData { Global = new FormLinkOrIndex<IGlobalGetter>(null!, ready.FormKey) } });
        topic.Responses.Add(info);
        mod.DialogTopics.Add(topic);
        mod.DialogBranches.Add(branch);
    }
}
// Dedicated local records. Never reuse a third-party spell or edit a vanilla effect.
var prior = mod.Spells.Select(x => x.FormKey).Concat(mod.MagicEffects.Select(x => x.FormKey)).ToHashSet();
foreach (var key in prior.Where(k => k.ID >= 0xA00 && k.ID < 0xA80))
{
    var ed = mod.Spells.FirstOrDefault(s => s.FormKey == key)?.EditorID ?? mod.MagicEffects.First(m => m.FormKey == key).EditorID;
    if (ed?.StartsWith("cfl_BM_") != true) throw new InvalidDataException($"Unexpected record in reserved range {key}");
    mod.Spells.Remove(key); mod.MagicEffects.Remove(key);
}
// The ten player powers share Skyrim's power button. Script-cast spells need no equip slot.
var voice = vanilla.Spells.Single(x => x.EditorID == "PowerKhajiitNightEye").EquipmentType.FormKey;
if (voice != new FormKey(vanilla.ModKey, 0x25BEE)) throw new InvalidDataException("Unexpected Voice equip slot.");
string[] basicTips = [
    "More armor, Speech and 5% better prices. Move slower.",
    "Move faster and gain stamina. Magicka recovers slower.",
    "Gain health and carrying capacity but move slower.",
    "Faster and quieter. Half fall damage. Less health.",
    "More health and melee damage. +50% intimidation. Weak to fire."
];
foreach (var formName in forms)
{
    var power = mod.Spells.Single(x => x.EditorID == "cfl_Spell" + formName);
    if (power.Type != SpellType.LesserPower) throw new InvalidDataException($"Unexpected spell type for {formName}");
    power.EquipmentType.SetTo(voice);
    power.Description = basicTips[Array.IndexOf(forms, formName)] + " Lasts 7 minutes.";
}
Spell MakeSpell(uint id, string label, string desc, bool power = false, TargetType target = TargetType.Self)
{
    var spell = new Spell(Local(id), SkyrimRelease.SkyrimSE)
    {
        EditorID = $"cfl_BM_Spell{id:X}", Name = label, Description = desc, Type = power ? SpellType.LesserPower : SpellType.Spell,
        Flags = SpellDataFlag.ManualCostCalc | SpellDataFlag.NoAbsorbOrReflect,
        TargetType = target, CastType = CastType.FireAndForget, BaseCost = 0
    };
    if (power) spell.EquipmentType.SetTo(voice);
    mod.Spells.Add(spell);
    return spell;
}
MagicEffect MakeEffect(uint id, string label, ActorValue av, MagicEffectArchetype.TypeEnum kind, TargetType target = TargetType.Self)
{
    var fx = new MagicEffect(Local(id), SkyrimRelease.SkyrimSE)
    {
        EditorID = $"cfl_BM_FX{id:X}", Name = label, MagicSkill = ActorValue.None,
        ResistValue = ActorValue.None, SecondActorValue = ActorValue.None,
        Flags = MagicEffect.Flag.NoArea | MagicEffect.Flag.Recover | MagicEffect.Flag.NoHitEvent,
        CastType = CastType.FireAndForget, TargetType = target,
        Archetype = new MagicEffectArchetype { Type = kind, ActorValue = av }
    };
    mod.MagicEffects.Add(fx);
    return fx;
}
void Attach(Spell spell, MagicEffect fx, float amount, int seconds)
{
    var eff = new Effect { Data = new EffectData { Duration = seconds, Magnitude = amount } };
    eff.BaseEffect.SetTo(fx.FormKey);
    spell.Effects.Add(eff);
}
string[] names = ["Captivate","Second Wind","Nourishing Reserves","Evasive Leap","Primal Roar"];
string[] tips = [
    "Distract nearby enemies and gain Speech for a short time.",
    "Recover stamina and briefly improve carrying capacity and stamina regeneration.",
    "Spend one dairy reserve to recover health and stamina. Earn reserves through Cowform practice.",
    "Recover stamina and briefly improve movement speed and Sneak.",
    "Frighten weaker enemies nearby and briefly gain melee damage."
];
for (int id = 1; id <= 5; id++)
{
    var trigger = MakeSpell(0xA00u+(uint)id, names[id-1], tips[id-1], true);
    var effect = MakeEffect(0xA10u+(uint)id, names[id-1], ActorValue.None, MagicEffectArchetype.TypeEnum.Script);
    effect.Flags |= MagicEffect.Flag.NoMagnitude | MagicEffect.Flag.HideInUI;
    var vm = new VirtualMachineAdapter { Version = 5, ObjectFormat = 2 };
    var entry = new ScriptEntry { Name="cfl_BodymorphSignatureEffect", Flags=ScriptEntry.Flag.Local };
    entry.Properties.Add(new ScriptIntProperty { Name="FormId", Data=id, Flags=ScriptProperty.Flag.Edited });
    vm.Scripts.Add(entry);
    effect.VirtualMachineAdapter = vm;
    Attach(trigger,effect,0,1);
    // A different MGEF, not a pending flag on the player, identifies a practice cast.
    var source = mod.MagicEffects.Single(x=>x.EditorID=="cfl_"+forms[id-1]+"SelfEffect");
    var practice = MakeEffect(0xA70u+(uint)id,forms[id-1]+" rehearsal",ActorValue.None,MagicEffectArchetype.TypeEnum.Script);
    practice.Flags |= MagicEffect.Flag.NoMagnitude;
    practice.VirtualMachineAdapter = source.VirtualMachineAdapter!.DeepCopy();
    practice.VirtualMachineAdapter.Scripts.Single().Properties.Add(new ScriptBoolProperty {Name="PracticeCast", Data=true, Flags=ScriptProperty.Flag.Edited});
    Attach(MakeSpell(0xA60u+(uint)id,forms[id-1]+" rehearsal","Thirty seconds to try the mastered form."),practice,0,30);
}
var mods = new (int Id, ActorValue Value, float Base, float Master)[] {
    (1,ActorValue.Speech,15,25), (2,ActorValue.CarryWeight,60,100), (2,ActorValue.StaminaRateMult,100,150),
    (4,ActorValue.SpeedMult,15,25), (4,ActorValue.Sneak,20,35), (5,ActorValue.MeleeDamage,12,20)
};
uint index=0;
foreach(var group in mods.GroupBy(x=>x.Id))
{
    var label=names[group.Key-1];
    var normal=MakeSpell(0xA20u+(uint)group.Key,label,tips[group.Key-1]);
    var master=MakeSpell(0xA30u+(uint)group.Key,label,tips[group.Key-1]);
    foreach(var bonus in group)
    {
        var fx=MakeEffect(0xA50u+index++,label,bonus.Value,MagicEffectArchetype.TypeEnum.ValueModifier);
        Attach(normal,fx,bonus.Base,12);
        Attach(master,fx,bonus.Master,16);
    }
}
var fear = MakeEffect(0xA41,"Primal Roar",ActorValue.Confidence,MagicEffectArchetype.TypeEnum.Demoralize,TargetType.Aimed);
fear.Flags |= MagicEffect.Flag.Hostile | MagicEffect.Flag.Detrimental;
Attach(MakeSpell(0xA40,"Primal Roar","Briefly frightens weaker opponents.",false,TargetType.Aimed),fear,100,5);

// Reuse the training quest. Existing objectives and lesson INFO IDs stay in place.
mod.Globals.Remove(Local(0x930));
var graduation = new GlobalFloat(Local(0x930), SkyrimRelease.SkyrimSE) {EditorID="cfl_BM_FinalReady",Data=0};
mod.Globals.Add(graduation);
quest.Objectives.Add(new QuestObjective { Index=55, DisplayText="Reach tier 4 in all five forms. Check Progression in the Bodymorph MCM." });
string[] trials = ["Complete three trades or persuasions", "Travel 12,000 units at 50%+ load, then sell any item and close barter with more gold",
    "Earn 15 points from food, drinks, milk or time out of combat", "Escape combat or sneak 12,000 units", "Spend 90 seconds in combat"];
for (int id=1; id<=5; id++)
    quest.Objectives.Add(new QuestObjective { Index=(ushort)(60+id), DisplayText=$"{forms[id-1]} mastery: {trials[id-1]}" });
var finalObjective = new QuestObjective { Index=70, DisplayText="Report your five masteries to Tolfdir" };
finalObjective.Targets.Add(new QuestObjectiveTarget {AliasID=1});
quest.Objectives.Add(finalObjective);
mod.DialogBranches.Remove(Local(0x94A)); mod.DialogTopics.Remove(Local(0x96A));
{
    var branch = new DialogBranch(Local(0x94A), SkyrimRelease.SkyrimSE) { EditorID="cfl_BM_FinalBranch", Flags=DialogBranch.Flag.TopLevel, Category=DialogBranch.CategoryType.Player };
    var topic = new DialogTopic(Local(0x96A), SkyrimRelease.SkyrimSE) { EditorID="cfl_BM_FinalTopic", Name="I have mastered all five living Alterations.", Category=DialogTopic.CategoryEnum.Topic, Subtype=DialogTopic.SubtypeEnum.Custom, SubtypeName=new RecordType("CUST"), Priority=65 };
    topic.Quest.SetTo(questKey); branch.Quest.SetTo(questKey); branch.StartingTopic.SetTo(topic.FormKey); topic.Branch.SetTo(branch.FormKey);
    var vm = new DialogResponsesAdapter {Version=5,ObjectFormat=2,ScriptFragments=new ScriptFragments{FileName="cfl_BodymorphTrainerInfo",OnBegin=new ScriptFragment{ScriptName="cfl_BodymorphTrainerInfo",FragmentName="Fragment_0",ExtraBindDataVersion=1}}};
    var script=new ScriptEntry{Name="cfl_BodymorphTrainerInfo",Flags=ScriptEntry.Flag.Local};
    script.Properties.Add(new ScriptIntProperty{Name="FormId",Data=6,Flags=ScriptProperty.Flag.Edited});
    vm.Scripts.Add(script);
    var info=new DialogResponses(Local(0x98A),SkyrimRelease.SkyrimSE){EditorID="cfl_BM_FinalInfo",VirtualMachineAdapter=vm,Flags=new DialogResponseFlags{Flags=DialogResponses.Flag.ForceSubtitle|DialogResponses.Flag.NoLipFile}};
    info.Speaker.SetTo(tol.FormKey);
    info.Responses.Add(new DialogResponse{ResponseNumber=1,Text="Five shapes, and you kept your own mind through them all. There is a lesson in that for the rest of us."});
    info.Responses.Add(new DialogResponse{ResponseNumber=2,Text="You have earned the title of Master of Living Alteration. Take a quiet breath between changes. You will find your strength returns sooner."});
    info.Conditions.Add(new ConditionFloat{CompareOperator=CompareOperator.EqualTo,ComparisonValue=1,Data=new GetIsIDConditionData{Object=new FormLinkOrIndex<IReferenceableObjectGetter>(null!,tol.FormKey)}});
    info.Conditions.Add(new ConditionFloat{CompareOperator=CompareOperator.EqualTo,ComparisonValue=1,Data=new GetGlobalValueConditionData{Global=new FormLinkOrIndex<IGlobalGetter>(null!,graduation.FormKey)}});
    topic.Responses.Add(info);mod.DialogBranches.Add(branch);mod.DialogTopics.Add(topic);
}
// Let the engine grant and retire each passive with its self effect. Rehearsals
// are separate effects and must never acquire these perks.
var passives = new[] {
    (Id:0xA80u, Form:"Rabbitform", Name:"Soft Landing", Point:APerkEntryPointEffect.EntryType.ModFallingDamage, Factor:0.50f),
    (Id:0xA81u, Form:"Trollform", Name:"Towering Presence", Point:APerkEntryPointEffect.EntryType.ModPlayerIntimidation, Factor:1.50f),
    (Id:0xA81u, Form:"Trollform", Name:"Towering Presence", Point:APerkEntryPointEffect.EntryType.ModIncomingStagger, Factor:0.75f),
    (Id:0xA82u, Form:"Dollform", Name:"Perfect Composure", Point:APerkEntryPointEffect.EntryType.ModBuyPrices, Factor:0.95f),
    (Id:0xA82u, Form:"Dollform", Name:"Perfect Composure", Point:APerkEntryPointEffect.EntryType.ModSellPrices, Factor:1.05f)
};
byte VanillaTabs(APerkEntryPointEffect.EntryType point) => vanilla.Perks
    .SelectMany(p=>p.Effects.OfType<APerkEntryPointEffect>())
    .First(e=>e.EntryPoint==point).PerkConditionTabCount;
foreach (var group in passives.GroupBy(s=>s.Id))
{
    var spec = group.First();
    var key = Local(spec.Id);
    var self = mod.MagicEffects.Single(m => m.EditorID == "cfl_"+spec.Form+"SelfEffect");
    if (!self.PerkToApply.IsNull && self.PerkToApply.FormKey != key)
        throw new InvalidDataException("Unexpected passive on "+spec.Form);
    if (mod.Perks.Any(p => p.FormKey==key && p.EditorID!="cfl_BM_"+spec.Form+"Passive"))
        throw new InvalidDataException("Reserved passive ID already used");
    mod.Perks.Remove(key);
    var perk = new Perk(key, SkyrimRelease.SkyrimSE) {
        EditorID="cfl_BM_"+spec.Form+"Passive", Name=spec.Name, Hidden=true,
        MajorFlags=Perk.MajorFlag.NonPlayable, NumRanks=1
    };
    foreach (var bonus in group)
    {
        var effect = new PerkEntryPointModifyValue {
            EntryPoint=bonus.Point, PerkConditionTabCount=VanillaTabs(bonus.Point),
            Modification=PerkEntryPointModifyValue.ModificationType.Multiply, Value=bonus.Factor
        };
        Console.WriteLine($"{spec.Form} {bonus.Point} x{bonus.Factor} ({effect.PerkConditionTabCount} vanilla condition tabs)");
        perk.Effects.Add(effect);
    }
    mod.Perks.Add(perk);
    self.PerkToApply.SetTo(key);
}
// Private RGB storage for returning the player's original tint via SetSkinColor.
var restoreKey = Local(0xA83);
if (mod.Colors.Any(c=>c.FormKey==restoreKey && c.EditorID!="cfl_BM_RestoreSkinRGB"))
    throw new InvalidDataException("Unexpected color at reserved restore ID");
mod.Colors.Remove(restoreKey);
mod.Colors.Add(new ColorRecord(restoreKey, SkyrimRelease.SkyrimSE) {
    EditorID="cfl_BM_RestoreSkinRGB", Playable=false, Color=System.Drawing.Color.White
});
mod.ModHeader.Stats.NextFormID = Math.Max(mod.ModHeader.Stats.NextFormID, 0xB00u);
var generated = Path.Combine(root, "build", "generated");
Directory.CreateDirectory(generated);
var output = Path.Combine(generated, "Dollform.esp");
mod.WriteToBinary(output);
var check = SkyrimMod.CreateFromBinary(ModPath.FromPath(output), SkyrimRelease.SkyrimSE);
if (check.Quests.Count(q => q.FormKey == questKey) != 1 || check.DialogTopics.Count(t => t.EditorID!.StartsWith("cfl_BodymorphLessonTopic")) != 10)
    throw new InvalidDataException("Generated quest/dialogue records failed read-back validation.");
if (check.ModHeader.MasterReferences.Any(m => m.Master.FileName != "Skyrim.esm"))
    throw new InvalidDataException("Unexpected new master dependency.");
foreach (var spec in passives)
{
    var key=Local(spec.Id);
    var perk=check.Perks.Single(p=>p.FormKey==key);
    var effect=perk.Effects.OfType<PerkEntryPointModifyValue>().Single(x=>x.EntryPoint==spec.Point);
    if (!perk.Hidden || perk.Playable || perk.NumRanks!=1 || effect.EntryPoint!=spec.Point ||
        perk.Effects.Count!=passives.Count(x=>x.Id==spec.Id) || effect.PerkConditionTabCount!=VanillaTabs(spec.Point) || effect.Value!=spec.Factor || effect.Modification!=PerkEntryPointModifyValue.ModificationType.Multiply ||
        check.MagicEffects.Single(m=>m.PerkToApply.FormKey==key).EditorID!="cfl_"+spec.Form+"SelfEffect")
        throw new InvalidDataException("Invalid passive for "+spec.Form);
}
if (check.Colors.Single(c=>c.FormKey==restoreKey && !c.Playable).EditorID!="cfl_BM_RestoreSkinRGB")
    throw new InvalidDataException("Missing private tint storage");
var readQuest = check.Quests.First(q => q.FormKey == questKey);
if (readQuest.Aliases.Count != 2 || readQuest.VirtualMachineAdapter?.Aliases.Count != 1 ||
    readQuest.VirtualMachineAdapter.Aliases[0].Property.Alias != 0 ||
    readQuest.VirtualMachineAdapter.Aliases[0].Property.Object.FormKey != questKey ||
    readQuest.Objectives.Count != 18 || !readQuest.Objectives.Any(o => o.Index == 55) ||
    readQuest.TextDisplayGlobals.Count != 5 || readQuest.Stages.Count != 1)
    throw new InvalidDataException("Training alias/objective binding failed validation.");
if(check.DialogTopics.Where(t => t.EditorID!.StartsWith("cfl_BodymorphLessonTopic")).Any(t => t.SubtypeName.ToString() != "CUST" || t.Responses.Count != 1))
    throw new InvalidDataException("Malformed dialogue subtype or response grouping.");
for (int form = 1; form <= 5; form++)
{
    var progressKey = Local((uint)(0x920 + form));
    if (!check.Globals.Any(g => g.FormKey == progressKey) ||
        !readQuest.TextDisplayGlobals.Any(g => g.FormKey == progressKey) ||
        !readQuest.Objectives.Single(o => o.Index == form * 10).DisplayText!.ToString().Equals(
            $"Cast {forms[form - 1]} from Powers, then {tasks[form - 1]} (<Global=cfl_BodymorphLessonProgress{form}>/10)"))
        throw new InvalidDataException($"Missing journal progress binding for form {form}.");
    foreach (int finish in new[] { 0, 1 })
    {
        var info = check.DialogTopics.Single(t => t.FormKey == Local((uint)(0x960 + (form - 1) * 2 + finish))).Responses.Single();
        var script = info.VirtualMachineAdapter!.Scripts.Single();
        if (info.Speaker.FormKey != tol.FormKey || script.Name != "cfl_BodymorphTrainerInfo" ||
            script.Properties.OfType<ScriptIntProperty>().Single(p => p.Name == "FormId").Data != form ||
            script.Properties.OfType<ScriptBoolProperty>().Single(p => p.Name == "CompleteLesson").Data != (finish == 1))
            throw new InvalidDataException($"Incorrect lesson fragment binding for form {form}.");
        if (finish == 0 && !info.Conditions.Any(c => c.Data is GetItemCountConditionData gold &&
                gold.RunOnType == Condition.RunOnType.Reference && gold.Reference.FormKey == FormKey.Factory("000014:Skyrim.esm")))
            throw new InvalidDataException($"Missing player affordability condition for form {form}.");
    }
}
foreach (var key in prior)
    if (!check.Spells.Any(x=>x.FormKey==key) && !check.MagicEffects.Any(x=>x.FormKey==key)) throw new InvalidDataException($"Lost record {key}");
for (int i=1;i<=5;i++)
{
    var rehearsal=check.Spells.Single(x=>x.FormKey==Local(0xA60u+(uint)i));
    var attached=check.MagicEffects.Single(x=>x.FormKey==rehearsal.Effects.Single().BaseEffect.FormKey).VirtualMachineAdapter!.Scripts.Single();
    if (rehearsal.Effects.Single().Data!.Duration!=30 || attached.Name!="cfl_"+forms[i-1]+"Effect" || !attached.Properties.OfType<ScriptBoolProperty>().Single(x=>x.Name=="PracticeCast").Data ||
        check.MagicEffects.Single(x=>x.EditorID=="cfl_"+forms[i-1]+"SelfEffect").VirtualMachineAdapter!.Scripts.Single().Properties.Any(x=>x.Name=="PracticeCast"))
        throw new InvalidDataException("Practice effect isolation failed.");
    var sp=check.Spells.Single(x=>x.FormKey==Local(0xA00u+(uint)i));
    var fx=check.MagicEffects.Single(x=>x.FormKey==sp.Effects.Single().BaseEffect.FormKey);
    if (sp.EquipmentType.FormKey != voice || check.Spells.Single(x=>x.EditorID=="cfl_Spell"+forms[i-1]).EquipmentType.FormKey != voice)
        throw new InvalidDataException($"Bad power equip slot {i}");
    if (sp.Type!=SpellType.LesserPower || sp.TargetType!=TargetType.Self || fx.VirtualMachineAdapter!.Scripts.Single().Properties.OfType<ScriptIntProperty>().Single().Data!=i)
        throw new InvalidDataException($"Bad signature binding {i}");
}
foreach (var sp in check.Spells.Where(x=>x.FormKey.ID is >=0xA20 and <=0xA40))
    foreach (var e in sp.Effects)
        if(e.Data!.Duration is <1 or >16 || !check.MagicEffects.Single(x=>x.FormKey==e.BaseEffect.FormKey).Flags.HasFlag(MagicEffect.Flag.Recover)) throw new InvalidDataException("Unbounded effect");
if (check.DialogTopics.Single(t=>t.FormKey==Local(0x96A)).Responses.Single().Conditions.Count!=2) throw new InvalidDataException("Invalid final topic.");
File.Move(output, pluginPath, true);
var compatibilityPath = Path.Combine(root,"build","PluginCompatibility.json");
var allowed = new HashSet<string>(StringComparer.OrdinalIgnoreCase);
if(File.Exists(compatibilityPath)) {
    using var json=System.Text.Json.JsonDocument.Parse(File.ReadAllText(compatibilityPath));
    foreach(var value in json.RootElement.GetProperty("AllowedInstalledHashes").EnumerateArray())allowed.Add(value.GetString()!);
}
allowed.Add(previousHash);
allowed.Add(Convert.ToHexString(System.Security.Cryptography.SHA256.HashData(File.ReadAllBytes(pluginPath))));
File.WriteAllText(compatibilityPath,System.Text.Json.JsonSerializer.Serialize(new { AllowedInstalledHashes = allowed.Order().ToArray() },new System.Text.Json.JsonSerializerOptions { WriteIndented=true }));
using (var writer = new BinaryWriter(File.Create(Path.Combine(root,"SEQ","Dollform.seq"))))
{ writer.Write(0x0000081Eu); writer.Write(0x00000900u); }
Console.WriteLine("Validated training quest, player alias, 18 objectives, 11 topics, five temporary powers and bounded effects, and startup SEQ.");
