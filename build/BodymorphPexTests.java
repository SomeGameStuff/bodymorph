import java.nio.file.*;
import java.lang.reflect.*;
import java.util.*;
import resaver.pex.*;

/** Executes selected compiled Papyrus functions against isolated native mocks.
 * This tests shipped bytecode, not Skyrim's scheduler, rendering or save loader. */
public class BodymorphPexTests {
    static Object field(Object o, String name) throws Exception {
        Field f=o.getClass().getDeclaredField(name); f.setAccessible(true); return f.get(o);
    }
    static String key(Object o) { return String.valueOf(o).toLowerCase(Locale.ROOT); }
    static double num(Object o) { return o instanceof Number n ? n.doubleValue() : 0; }
    static boolean bool(Object o) { return o != null && (!(o instanceof Boolean) || (Boolean)o) && (!(o instanceof Number) || num(o)!=0); }
    static String str(Object o) { if(o==null)return "None"; if(o instanceof Number && num(o)==(int)num(o))return ""+(int)num(o); return String.valueOf(o); }
    static int checks;
    static void check(boolean ok,String message) { checks++; if(!ok)throw new AssertionError(message); }
    static void near(double value,double expected,String message) { check(Math.abs(value-expected)<0.001,message+": "+value+" != "+expected); }
    static class Actor {
        double maxHealth=1000, damageRestored;
        boolean dead, hidden, hostile, teammate, child, nonHumanoid, inScene, defeated;
        double distance=100; Actor target;
        Object race;
        Map<String,Double> av=new HashMap<>(); Map<Object,Integer> items=new HashMap<>(); Set<Object> spells=new HashSet<>();
        double scale=1; Object hair="OriginalHair"; int gold=1000;
        double value(String name) { return av.getOrDefault(key(name),1000.0); }
    }
    static class Global { double value; Global(double v){value=v;} }
    record Power(int form) {}
    static class Instance {
        Pex pex; Map<String,Object> vars=new HashMap<>(),props=new HashMap<>();
        Map<String,String> types=new HashMap<>(); Map<String,Pex.Function> functions=new HashMap<>();
        Instance(Pex p) throws Exception {
            pex=p;
            for(Object raw:(List<?>)field(p,"VARIABLES")) {
                Pex.Variable v=(Pex.Variable)raw; types.put(key(v.NAME),v.TYPE.toString()); vars.put(key(v.NAME),literal(v.DATA));
            }
            for(Object raw:(List<?>)field(p,"STATES")) for(Pex.Function f:((Pex.State)raw).FUNCTIONS) functions.put(key(f.NAME),f);
        }
        Object property(String name) { return props.containsKey(key(name))?props.get(key(name)):vars.get("::"+key(name)+"_var"); }
    }
    static Object literal(VData v) {
        if(v instanceof VData.Int x)return x.getValue(); if(v instanceof VData.Flt x)return (double)x.getValue();
        if(v instanceof VData.Bool x)return x.getValue(); if(v instanceof VData.Str x)return x.getString().toString(); return null;
    }
    final Map<String,Instance> scripts=new HashMap<>(); final Actor player=new Actor();
    final Map<String,Object> storage=new HashMap<>(); final Map<String,List<Object>> lists=new HashMap<>();
    final Map<Object,String> descriptions=new HashMap<>(); boolean descriptionsPresent=true;
    final Map<String,Double> morphs=new HashMap<>(),sgo=new HashMap<>();
    final Map<String,Boolean> objectives=new HashMap<>(); boolean sgoPresent=true; double clock=100;
    final Map<Integer,Global> globals=new HashMap<>();
    final Instance menu,ledger; final Global active=new Global(0); int uiId; double lastTimer; double alterationXp; double baseAlteration=100; boolean rejectTeaching; boolean liveForm; boolean acceptResetDialog; int missingFormId=-1; final Set<String> removedTattoos=new HashSet<>(); int tattooSyncs;
    BodymorphPexTests(Path root) throws Exception {
        try(var files=Files.list(root)) { for(Path path:files.filter(p->p.toString().endsWith(".pex")).toList()) {
            Pex p=PexFile.readScript(path).SCRIPTS.get(0); scripts.put(key(p.NAME),new Instance(p));
        } }
        menu=scripts.get("cfl_dollformmcm"); ledger=scripts.get("cfl_bodymorphledger");
        menu.props.put("playerref",player); menu.props.put("cfl_bodymorphactiveform",active);
        menu.props.put("cfl_bodymorphmorphscale",new Global(1)); menu.props.put("cfl_bodymorphprogressionscale",new Global(1));
        for(int f=1;f<=5;f++) { String n=List.of("doll","horse","cow","rabbit","troll").get(f-1);
            menu.props.put("cfl_"+n+"formmarktier",new Global(0)); menu.props.put("cfl_"+n+"formuseseconds",new Global(0)); menu.props.put("cfl_spell"+n+"form",new Power(f));
        }
        for(var entry:menu.props.entrySet())menu.vars.put("::"+entry.getKey()+"_var",entry.getValue());
    }
    Object get(Instance self,Map<String,Object> locals,VData arg) {
        if(arg instanceof VData.ID id) { String n=key(id.getValue()); if(n.equals("self"))return self; return locals.containsKey(n)?locals.get(n):self.vars.get(n); }
        return literal(arg);
    }
    void put(Instance self,Map<String,Object> locals,VData dest,Object value) {
        String n=key(((VData.ID)dest).getValue()); if(n.equals("::nonevar"))return;
        if(self.vars.containsKey(n)||(n.startsWith("::")&&n.endsWith("_var")))self.vars.put(n,value); else locals.put(n,value);
    }
    Object run(String script,String method,Object...args) throws Exception { return call(scripts.get(key(script)),method,args); }
    Object call(Object receiver,String method,Object...args) throws Exception {
        if(!(receiver instanceof Instance self) || !self.functions.containsKey(key(method))) return nativeMethod(receiver,method,args);
        Pex.Function function=self.functions.get(key(method));
        Map<String,Object> locals=new HashMap<>(); Map<String,String> types=new HashMap<>(self.types);
        List<?> params=(List<?>)field(function,"PARAMS"),decls=(List<?>)field(function,"LOCALS");
        for(int i=0;i<params.size();i++) { Object p=params.get(i); String n=key(field(p,"name")); locals.put(n,args[i]); types.put(n,field(p,"TYPE").toString()); }
        for(Object p:decls) {String n=key(field(p,"name"));locals.put(n,null);types.put(n,field(p,"TYPE").toString());}
        @SuppressWarnings("unchecked") List<Pex.Function.Instruction> code=(List<Pex.Function.Instruction>)field(function,"INSTRUCTIONS");
        int pc=0,steps=0;
        while(pc<code.size()) {
            if(++steps>100000)throw new AssertionError("Instruction limit: "+method);
            var ins=code.get(pc); var a=ins.ARGS; String op=ins.OPCODE.toString(); int next=pc+1;
            Object v1=a.size()>1?get(self,locals,a.get(1)):null,v2=a.size()>2?get(self,locals,a.get(2)):null;
            switch(op) {
                case "NOP" -> {}
                case "ASSIGN" -> put(self,locals,a.get(0),v1);
                case "CAST" -> {String type=types.getOrDefault(key(((VData.ID)a.get(0)).getValue()),"").toLowerCase(); Object value=switch(type){case "int"->v1 instanceof Boolean b?(b?1:0):(int)num(v1);case "float"->num(v1);case "bool"->bool(v1);case "string"->str(v1);case "potion"->v1 instanceof Power?null:v1;case "spell"->v1 instanceof Meal?null:v1;default->v1;};put(self,locals,a.get(0),value);}
                case "IADD","FADD" -> put(self,locals,a.get(0),num(v1)+num(v2));
                case "ISUB","FSUB" -> put(self,locals,a.get(0),num(v1)-num(v2));
                case "IMUL","FMUL" -> put(self,locals,a.get(0),num(v1)*num(v2));
                case "IMOD" -> put(self,locals,a.get(0),(int)num(v1)%(int)num(v2));
                case "IDIV" -> put(self,locals,a.get(0),(int)(num(v1)/num(v2)));
                case "FDIV" -> put(self,locals,a.get(0),num(v1)/num(v2));
                case "INEG","FNEG" -> put(self,locals,a.get(0),-num(v1));
                case "NOT" -> put(self,locals,a.get(0),!bool(v1));
                case "CMP_EQ" -> put(self,locals,a.get(0),v1 instanceof Number && v2 instanceof Number?num(v1)==num(v2):Objects.equals(v1,v2));
                case "CMP_LT" -> put(self,locals,a.get(0),num(v1)<num(v2));
                case "CMP_LE" -> put(self,locals,a.get(0),num(v1)<=num(v2));
                case "CMP_GT" -> put(self,locals,a.get(0),num(v1)>num(v2));
                case "CMP_GE" -> put(self,locals,a.get(0),num(v1)>=num(v2));
                case "JMP" -> next=pc+(int)num(get(self,locals,a.get(0)));
                case "JMPT" -> {if(bool(get(self,locals,a.get(0))))next=pc+(int)num(v1);}
                case "JMPF" -> {if(!bool(get(self,locals,a.get(0))))next=pc+(int)num(v1);}
                case "STRCAT" -> put(self,locals,a.get(0),str(v1)+str(v2));
                case "CALLSTATIC","CALLMETHOD" -> {
                    String name=((VData.ID)a.get(op.equals("CALLSTATIC")?1:0)).getValue().toString();
                    Object target=op.equals("CALLSTATIC")?scripts.get(key(((VData.ID)a.get(0)).getValue())):get(self,locals,a.get(1));
                    Object[] actual=new Object[a.size()-4]; for(int i=4;i<a.size();i++)actual[i-4]=get(self,locals,a.get(i));
                    Object value=op.equals("CALLSTATIC") && target==null?nativeStatic(((VData.ID)a.get(0)).getValue().toString(),name,actual):call(target,name,actual);
                    put(self,locals,a.get(2),value);
                }
                case "PROPGET" -> {Object target=get(self,locals,a.get(1));String name=((VData.ID)a.get(0)).getValue().toString();Object value=target instanceof Instance i?i.property(name):target instanceof Map<?,?> m?m.get(key(name)):null;put(self,locals,a.get(2),value);}
                case "PROPSET" -> {Instance target=(Instance)get(self,locals,a.get(1));String n=key(((VData.ID)a.get(0)).getValue());Object v=get(self,locals,a.get(2));target.props.put(n,v);target.vars.put("::"+n+"_var",v);}
                case "ARR_CREATE" -> put(self,locals,a.get(0),new ArrayList<>(Collections.nCopies((int)num(v1),null)));
                case "ARR_FIND" -> {
                    List<?> values=(List<?>)get(self,locals,a.get(0));
                    int index=-1;
                    for(int i=(int)num(get(self,locals,a.get(3)));i<values.size();i++)
                        if(Objects.equals(values.get(i),v2)){index=i;break;}
                    put(self,locals,a.get(1),index);
                }
                case "ARR_LENGTH" -> put(self,locals,a.get(0),((List<?>)v1).size());
                case "ARR_GET" -> put(self,locals,a.get(0),((List<?>)v1).get((int)num(v2)));
                case "ARR_SET" -> { @SuppressWarnings("unchecked") List<Object> list=(List<Object>)get(self,locals,a.get(0)); list.set((int)num(v1),v2); }
                case "RETURN" -> {return get(self,locals,a.get(0));}
                default -> throw new UnsupportedOperationException(method+" "+ins);
            }
            pc=next;
        }
        return null;
    }
    String sk(Object[] a) {return key(a[1]);}
    Object nativeStatic(String script,String method,Object[] a) throws Exception {
        String s=key(script),m=key(method);
        if(s.equals("acheron"))return null;
        if(s.equals("game")&&m.equals("isplugininstalled")){
            if(key(a[0]).equals("bodymorphcowaccessories.esp"))return cowPack;
            if(key(a[0]).equals("bac.esp"))return fullBac;
        }
        if(s.equals("game")&&m.equals("isplugininstalled") && Set.of("iloveumamusume.esp","horsetailumamusume.esp","calyps-animal-ears.esp").contains(key(a[0])))return animalPacks;
        if(s.equals("game")&&m.equals("isplugininstalled"))return key(a[0]).equals("chooeyvieraearsedit.esp")?vieraInstalled:arousalInstalled;
        if(s.equals("miscutil")&&m.equals("scancellnpcs"))return nearby;
        if(s.equals("oarousedscript")&&m.equals("getoaroused"))return "ArousalAPI";
        if(s.equals("game")&&m.equals("getcurrentcrosshairref"))return crosshair;
        if(s.equals("game")&&m.equals("findrandomactorfromref"))return randomTarget;
        if(s.equals("game")&&m.equals("getformfromfile")&&(int)num(a[0])==0x814)return new Power(0x814);
        if(s.equals("game")&&m.equals("getformfromfile")&&(int)num(a[0])==0x3534&&key(a[1]).equals("hearthfires.esm"))return hearthMilk;
        if(s.equals("po3_sksefunctions")&&m.equals("getformmodname")&&a[0] instanceof Meal item)return item.source;
        if(s.equals("po3_sksefunctions")&&m.equals("getformeditorid")&&a[0] instanceof Meal item)return item.editor;
        if(s.equals("po3_sksefunctions")&&m.equals("getformmodname"))
            return uniform.contains(a[0]) && !bool(a[1])?"[Odd] MilkMaid.esp":"Skyrim.esm";
        if(injectPoll && s.equals("storageutil") && m.equals("setfloatvalue") && sk(a).endsWith("stat.healrate")){
            injectPoll=false;run(troll,"OnUpdate");
        }
        if(injectRecovery && s.equals("nioverride") && m.equals("clearbodymorphkeys")){
            injectRecovery=false;liveForm=false;run(troll,"OnEffectFinish",player,player);
            check(!bool(call(ledger,"Recover")),"cannot recover under an active writer");
        }
        if(s.equals("game")&&m.equals("getformfromfile")&&(int)num(a[0])==missingFormId)return null;
        if(s.equals("game")&&m.equals("getformfromfile")){
            int local=(int)num(a[0]);
            if(key(a[1]).equals("bodymorphcowaccessories.esp"))return cowPack?cowItem(local):null;
            if(local==0xD62 && key(a[1]).equals("iloveumamusume.esp"))return horseEars;
            if(key(a[1]).equals("horsetailumamusume.esp"))return switch(local){
                case 3->horseTail;case 5->longTail;case 0xD63->shortTail;default->null;
            };
            if(local==0x1D92 && key(a[1]).equals("calyps-animal-ears.esp"))return cowEars;
            if(local==0xDF6 && key(a[1]).equals("[caenarvon] cosplay pack.esp"))return fluffy;
            if(local==0xA83)return originalColorSlot;
            if((local==0x928 && key(a[1]).equals("theeyesofbeauty.esp")) ||
               (local==0x8CA && key(a[1]).equals("even more eyes.esp")) ||
               (local==0x84D && key(a[1]).equals("feraleyes.esp")))return new Eyes(local);
        }
        if(s.equals("game")&&m.equals("getform")){
            if((int)num(a[0])>=0x64B3F && (int)num(a[0])<=0x64B42)return new Meal(true,false,"Skyrim.esm","produce"+a[0]);
            if((int)num(a[0])==0xEB60D)return new Tone(0xDDDDDD);
            if((int)num(a[0])==0xF9669)return new Tone(0x638171);
        }
        if(s.equals("game")&&m.equals("getformfromfile")&&key(a[1]).equals("chooeyvieraearsedit.esp")){
            if(!vieraInstalled)throw new AssertionError("Viera lookup without plugin");
            return new Ears((int)num(a[0]));
        }
        if(s.equals("game")&&m.equals("getformfromfile") && (int)num(a[0])>=0xA00 && (int)num(a[0])<=0xA75)return new Power((int)num(a[0]));
        if(s.equals("jsonutil")){
            if(m.equals("save"))return true;
            var container=key(a[0]).endsWith("balance")?balance:preset;
            if(m.startsWith("get"))return container.getOrDefault(key(a[1]),a[2]);
            if(m.startsWith("set")){container.put(key(a[1]),a[2]);return a[2];}
        }
        if(s.equals("utility") && m.equals("randomint"))return 1;
        if(s.equals("game"))return switch(m){case "querystat"->0;case "getplayer"->player;case "getmodbyname"->sgoPresent?0:255;case "getformfromfile"->(int)num(a[0])==0x81E?menu:(int)num(a[0])==0x900?ledger:(int)num(a[0])==0x821?Map.of("data","SgoDB"):globals.computeIfAbsent((int)num(a[0]),id->new Global(0));case "getform"->(int)num(a[0])==15?"gold":Integer.valueOf((int)num(a[0]));case "advanceskill"->{alterationXp+=num(a[1]);yield null;}default->throw new UnsupportedOperationException(script+"."+method);};
        if(s.equals("storageutil")) {
            String k=sk(a);
            if(m.startsWith("get"))return storage.getOrDefault(k,a.length>2?a[2]:m.contains("string")?"":m.contains("form")?null:0);
            if(m.startsWith("set")){storage.put(k,a[2]);return a[2];}
            if(m.startsWith("unset"))return storage.remove(k)!=null;
            if(m.equals("adjustfloatvalue")){double v=num(storage.get(k))+num(a[2]);storage.put(k,v);return v;}
            List<Object> list=lists.computeIfAbsent(k,x->new ArrayList<>());
            return switch(m){case "formlistcount","stringlistcount"->list.size();case "formlistget","stringlistget"->list.get((int)num(a[2]));case "formlistclear","stringlistclear"->{int n=list.size();list.clear();yield n;}case "formlistadd","stringlistadd"->{if((a.length>3&&bool(a[3]))||!list.contains(a[2]))list.add(a[2]);yield list.indexOf(a[2]);}default->throw new UnsupportedOperationException(m);};
        }
        if(s.equals("papyrusutil"))return switch(m){case "clampfloat"->Math.max(num(a[1]),Math.min(num(a[2]),num(a[0])));case "clampint"->Math.max((int)num(a[1]),Math.min((int)num(a[2]),(int)num(a[0])));default->throw new UnsupportedOperationException(m);};
        if(s.equals("stringutil"))return switch(m){case "find"->key(a[0]).indexOf(key(a[1]));case "split"->new ArrayList<>(Arrays.asList(str(a[0]).split(java.util.regex.Pattern.quote(str(a[1])))));default->throw new UnsupportedOperationException(m);};
        if(s.equals("armor") && m.equals("getmaskforslot"))return 1<<((int)num(a[0])-30);
        if(s.equals("math"))return switch(m){case "logicaland"->(int)num(a[0]) & (int)num(a[1]);case "ceiling"->Math.ceil(num(a[0]));case "floor"->Math.floor(num(a[0]));case "sqrt"->Math.sqrt(num(a[0]));case "abs"->Math.abs(num(a[0]));default->throw new UnsupportedOperationException(m);};
        if(s.equals("skse"))return descriptionsPresent?1:-1;
        if(s.equals("descriptionframework")){descriptions.put(a[0],str(a[1]));return null;}
        if(s.equals("utility")) {if(m.equals("getcurrentrealtime"))return clock;if(m.equals("getcurrentgametime"))return gameTime;if(m.equals("waitmenumode"))clock+=num(a[0]);return null;}
        if(s.equals("debug")){
            if(m.equals("notification")) notifications.add(str(a[0]));
            return true;
        }
        if(s.equals("jcontainers") && m.equals("fileexistsatpath"))return coatFiles;
        if(s.equals("jvalue") && (m.equals("retain")||m.equals("release")))return a[0];
        if(s.equals("jmap")){
            if(m.equals("object")){partData.clear();return 301;}
            if(m.startsWith("set")){partData.put(key(a[1]),a[2]);return null;}
        }
        if(s.equals("slavetats")){
            if(m.equals("add_tattoo")){
                check(num(a[2])==-1 && !bool(a[3]) && bool(a[4]),"only free overlays");
                if(coatFailure)return true;
                String area=str(partData.get("area"));
                check(Objects.equals(partData.get("name"),"Temporary coat "+area),"unique managed coat name");
                check(furApplied.put(area,str(partData.get("texture")))==null,"remove old coat before replacing");
                return false;
            }
            if(m.equals("simple_remove_tattoo") && str(a[1]).equals("Cowform Fur"))furApplied.remove(str(a[2]).substring(15));
            if(m.equals("simple_add_tattoo")){
                addedTattoos.add(str(a[1])+"/"+str(a[2]));opacity.put(str(a[2]),num(a[6]));colors.put(str(a[2]),(int)num(a[3]));
            }
            if(m.equals("simple_remove_tattoo"))removedTattoos.add(str(a[1])+"/"+str(a[2]));
            if(m.equals("synchronize_tattoos"))tattooSyncs++;
            return true;
        }
        if(s.equals("po3_sksefunctions")&&m.equals("getskinrgb"))return List.of(skin>>16&255,skin>>8&255,skin&255);
        if(s.equals("po3_sksefunctions")&&m.equals("setskincolor")){skin=((Tone)a[1]).rgb;return null;}
        if(s.equals("po3_sksefunctions")){if(m.equals("sethaircolor"))player.hair=a[1];return null;}
        if(s.equals("nioverride")) {
            if(m.equals("setbodymorph"))morphs.put(key(a[1])+"|"+key(a[2]),num(a[3]));
            if(m.equals("clearbodymorphkeys"))morphs.keySet().removeIf(k->k.endsWith("|"+key(a[1])));
            return null;
        }
        throw new UnsupportedOperationException(script+"."+method);
    }
    record Meal(boolean food,boolean poison,String source,String editor) {
        Meal(boolean food,boolean poison){this(food,poison,"Skyrim.esm","TestFood");}
    }
    boolean mounted, swimming, running;
    Actor crosshair, randomTarget;
    int shoves;
    record Weapon(int type) {}
    final List<Integer> playback=new ArrayList<>();
    final Map<String,Double> opacity=new HashMap<>();
    final Map<String,Integer> colors=new HashMap<>();
    final Meal hearthMilk=new Meal(true,false,"HearthFires.esm","MAG_FoodMilk");
    double herdStamina;
    Object nativeMethod(Object receiver,String method,Object[] a) {
        String m=key(method);
        if(receiver instanceof Integer fx && m.equals("play")){playback.add(fx);return 1;}
        if(receiver instanceof Weapon weapon)return switch(m){
            case "getweapontype"->weapon.type();case "haskeywordstring"->false;case "getnumeffects"->0;
            default->throw new UnsupportedOperationException(m);
        };
        if(receiver instanceof Meal meal && m.equals("isfood"))return meal.food;
        if(receiver instanceof Meal meal && m.equals("ispoison"))return meal.poison;
        if(receiver instanceof Eyes && m.equals("gettype"))return 2;
        if(receiver instanceof Eyes && m.equals("getvalidraces"))return "EyeRaces";
        if(Objects.equals(receiver,"EyeRaces") && m.equals("hasform"))return compatible && a[0]==player.race;
        if(receiver instanceof Tone t)return switch(m){
            case "getred"->t.rgb>>16&255;case "getgreen"->t.rgb>>8&255;case "getblue"->t.rgb&255;
            case "setcolor"->{check(t==originalColorSlot,"never alter shared colors");t.rgb=(int)num(a[0]);yield null;}
            default->throw new UnsupportedOperationException(m);
        };
        if(receiver==player&&m.equals("getwornform")&&num(a[0])==1024&&tailSlot!=null)return tailSlot;
        if(receiver==player&&animalPacks){
            if(m.equals("getwornform") && num(a[0])==8192)return animalSlot;
            if(m.equals("equipitem") && (a[0]==horseTail||a[0]==shortTail||a[0]==longTail)){tailSlot=a[0];return null;}
            if(m.equals("unequipitem") && (a[0]==horseTail||a[0]==shortTail||a[0]==longTail)){tailSlot=null;return null;}
            if(m.equals("equipitem") && (a[0]==horseEars||a[0]==cowEars)){animalSlot=a[0];return null;}
            if(m.equals("unequipitem") && a[0]==animalSlot){animalSlot=null;return null;}
        }
        if(receiver==player&&m.equals("equipitem")&&a[0]==fluffy){tailSlot=fluffy;return null;}
        if(receiver==player&&m.equals("unequipitem")&&a[0]==fluffy){tailSlot=null;return null;}
        if(receiver instanceof Ears && m.equals("getvalidraces"))return "VieraRaces";
        if(Objects.equals(receiver,"VieraRaces") && m.equals("hasform"))return vieraRace && a[0]==player.race;
        if(Objects.equals(receiver,"ArousalAPI") && m.equals("modifyarousal")){
            check(a[0]==player,"attraction affects player only");
            return exposure+=num(a[1]);
        }
        if(receiver==player && cowPack && a.length>0 && a[0] instanceof Clothing part && part.local()>0){
            if(m.equals("isequipped"))return slots.containsValue(part);
            if(m.equals("equipitem")){check(!slots.containsKey(part.mask()),"never evict occupied slot");slots.put(part.mask(),part);return null;}
        }
        if(receiver==player && m.equals("getwornform") && useSlots)return slots.get((int)num(a[0]));
        if(receiver==player && m.equals("unequipitem") && useSlots){slots.values().remove(a[0]);return null;}
        if(receiver instanceof Global g) {if(m.equals("setvalue")){g.value=num(a[0]);return null;} return m.equals("getvalueint")?(int)g.value:g.value;}
        if(receiver instanceof Clothing c)return switch(m){case "getslotmask"->c.mask();case "haskeywordstring"->c.locked();default->throw new UnsupportedOperationException(m);};
        if(receiver instanceof Actor actor)return switch(m){
            case "getsex"->female?1:0;
            case "is3dloaded"->true;
            case "isequipped"->a[0]==tailSlot || a[0]==animalSlot;
            case "additem"->{if(a[0]==fluffy)tailAddCount++;actor.items.merge(a[0],(int)num(a[1]),Integer::sum);yield null;}
            case "getindexofheadpartbytype"->(int)num(a[0])==111 && ears!=null?7:(int)num(a[0])==2 && eyes!=null?3:-1;
            case "getnthheadpart"->{if((int)num(a[0])==3)yield eyes;if((int)num(a[0])!=7)throw new AssertionError("wrong head slot");yield ears;}
            case "changeheadpart"->{changingEyes=a[0] instanceof Eyes;if(changingEyes)eyes=(Eyes)a[0];else ears=(Ears)Objects.requireNonNull(a[0]);yield null;}
            case "regeneratehead"->{if(changingEyes)eyeUpdates++;else headUpdates++;changingEyes=false;yield null;}
            case "getrace"->actor.race; case "isdisabled"->false; case "ishostiletoactor"->actor.hostile;
            case "haslos"->!((Actor)a[0]).hidden;
            case "getdistance"->((Actor)a[0]).distance;
            case "isplayerteammate"->actor.teammate;case "ischild"->actor.child;
            case "getcombattarget"->actor.target;case "isinkillmove","isbleedingout"->false;
            case "getcurrentscene"->actor.inScene?"scene":null;
            case "haskeywordstring"->a[0].equals("AcheronDefeated")?actor.defeated:!actor.nonHumanoid && a[0].equals("ActorTypeNPC");
            case "pushactoraway"->{check(a[0]==crosshair,"push only aimed attacker");shoves++;yield true;}
            case "getwornform"->worn;case "equipitem"->{restored=a[0];yield null;}
            case "getequippedspell"->hands[(int)num(a[0])];
            case "getequippedweapon","getequippedshield"->null;
            case "getequippeditemtype"->heldType[(int)num(a[0])];
            case "unequipspell"->{int h=(int)num(a[1]);if(Objects.equals(hands[h],a[0]))hands[h]=null;yield null;}
            case "equipspell"->{hands[(int)num(a[1])]=a[0];yield null;}
            case "isdead"->actor.dead; case "isincombat"->combat;case "issprinting"->sprinting;case "isrunning"->running;case "isonmount"->mounted;case "isswimming"->swimming;case "issneaking"->sneaking;
            case "restoreactorvalue"->{
                if(key(a[0]).equals("stamina"))herdStamina+=num(a[1]);
                if(key(a[0]).equals("health")){
                    double healed=Math.min(num(a[1]),Math.max(0,actor.maxHealth-actor.value("health")));
                    actor.damageRestored+=healed;
                    actor.av.put("health",actor.value("health")+healed);
                }
                yield null;
            }
            case "getpositionx","getpositiony"->0.0;case "getparentcell","getworldspace","getcurrentlocation"->null;
            case "dispelspell"->{if(a[0] instanceof Power p)dispelled.add(p.form());yield true;}
            case "modactorvalue"->{
                actor.av.put(key(a[0]),actor.value(str(a[0]))+num(a[1]));
                if(key(a[0]).equals("health")){
                    actor.maxHealth+=num(a[1]);
                    if(actor.value("health")<=0)actor.dead=true; // Later healing cannot undo a lethal transition.
                }
                yield null;
            }
            case "getbaseactorvalue"->key(a[0]).equals("alteration")?baseAlteration:actor.value(str(a[0])); case "getactorvalue"->actor.value(str(a[0])); case "getscale"->actor.scale;case "setscale"->{actor.scale=num(a[0]);yield null;}
            case "getactorbase"->actor;case "gethaircolor"->actor.hair;case "hasmagiceffect"->liveForm;
            case "getitemcount"->a[0].equals("gold")?actor.gold:actor.items.getOrDefault(a[0],0);
            case "removeitem"->{if(a[0].equals("gold"))actor.gold-=(int)num(a[1]);else actor.items.merge(a[0],-(int)num(a[1]),Integer::sum);yield null;}
            case "removespell"->actor.spells.remove(a[0]);case "hasspell"->actor.spells.contains(a[0]);case "addspell"->{if(rejectTeaching)yield false;actor.spells.add(a[0]);yield true;}case "unequipitem"->null; default->throw new UnsupportedOperationException("Actor."+method);
        };
        if(receiver instanceof Power p && m.equals("getntheffectmagiceffect"))return p;
        if(receiver instanceof Power p && m.equals("cast")){castSpells.add(p.form());return null;}
        if(Objects.equals(receiver,"SgoDB")) {
            String k=a.length>2?key(a[1])+key(a[2]):"";
            if(m.equals("actormodsetvalue")){sgo.put(k,num(a[3]));return null;}
            if(m.equals("actormodunsetvalue")){sgo.remove(k);return null;}
        }
        if(receiver instanceof Instance) {
            if(m.startsWith("isobjective"))return objectives.getOrDefault("set"+m.substring(2)+":"+(int)num(a[0]),false);
            if(m.startsWith("setobjective")){
                int index=(int)num(a[0]);
                // Exercise the reload case where clearing completion also clears display.
                if(m.equals("setobjectivecompleted")&&!bool(a[1]))objectives.put("setobjectivedisplayed:"+index,false);
                objectives.put(m+":"+index,bool(a[1]));return null;
            }
            if(Set.of("registerforsingleupdategametime","registerformenu","registerforanimationevent","registerformodevent","unregisterformodevent","sendmodevent").contains(m))return true;
            if(m.equals("gettimeelapsed"))return clock; if(m.equals("registerforsingleupdate")){lastTimer=num(a[0]);return null;}
            if(m.startsWith("add")&&m.endsWith("option"))return ++uiId;
            if(m.equals("isrunning")||m.equals("updatecurrentinstanceglobal"))return true;
            if(m.equals("setactive"))return null;
            if(m.equals("showmessage"))return acceptResetDialog;
            if(m.equals("forcepagereset")||m.startsWith("setcursor"))return null;
        }
        throw new UnsupportedOperationException(str(receiver)+"."+method);
    }
    Map<String,Object> balance=new HashMap<>(), preset=new HashMap<>();
    List<Integer> castSpells=new ArrayList<>(),dispelled=new ArrayList<>();
    double gameTime=1.0;
    final List<String> notifications=new ArrayList<>();
    final Set<String> addedTattoos=new HashSet<>();
    boolean combat, sneaking, sprinting, injectPoll, injectRecovery;
    record Clothing(int mask, boolean locked, int local) {
        Clothing(int mask,boolean locked){this(mask,locked,0);}
    }
    boolean cowPack,fullBac,coatFiles,coatFailure;
    final Map<String,Object> partData=new HashMap<>();
    final Map<String,String> furApplied=new HashMap<>();
    Clothing cowItem(int local) {
        int slot=switch(local){
            case 0x830->45;case 0x831->44;case 0x832->37;case 0x833,0x834->53;
            default -> local<0x810 ? 40 : 42;
        };
        return new Clothing(1<<(slot-30),false,local);
    }
    record Ears(int localId) {}
    record Eyes(int id) {}
    static final class Tone {
        int rgb;
        Tone(int rgb) { this.rgb=rgb; }
    }
    final Tone originalColorSlot = new Tone(0xFFFFFF);
    final Eyes baselineEyes=new Eyes(0x850);
    Eyes eyes=baselineEyes;
    boolean female=true, compatible=true;
    int skin=0xB89375, eyeUpdates;
    final Clothing fluffy=new Clothing(1024,false);
    Object tailSlot, animalSlot;
    boolean animalPacks;
    final Clothing shortTail=new Clothing(1024,false,0xD63),longTail=new Clothing(1024,false,5);
    final Object[] hands=new Object[3];
    final int[] heldType=new int[2];
    final Clothing horseTail=new Clothing(1024,false), horseEars=new Clothing(8192,false), cowEars=new Clothing(8192,false);
    int tailAddCount;
    boolean changingEyes;
    Ears ears;
    boolean vieraInstalled=true,vieraRace=true;
    int headUpdates;
    final Map<Integer,Clothing> slots=new HashMap<>();
    final Set<Object> uniform=Collections.newSetFromMap(new IdentityHashMap<>());
    final List<Actor> nearby=new ArrayList<>();
    boolean useSlots, arousalInstalled=true;
    double exposure;
    Object worn, restored;
    String troll="cfl_TrollformEffect";
    void edgeCases() throws Exception {
        String runtime="cfl_BodymorphRuntime", journey="cfl_BodymorphJourney";
        for(int id=1; id<=5; id++){
            morphs.clear();
            run(runtime,"ApplyPreset",player,id,4,2.0,"Main","Visible",1.0);
            check(morphs.size()>6 && morphs.keySet().stream().allMatch(k->k.endsWith("|main")),"single morph key "+id);
            check(morphs.values().stream().allMatch(v->v>=-2 && v<=3),"combined clamp "+id);
            near(num(run(runtime,"GateTier",id,4)),1,"default gates limit idle form "+id);
            storage.put("bodymorph.activity."+id,90);
            near(num(run(runtime,"GateTier",id,4)),3,"challenge blocks passive mastery "+id);
            storage.put("bodymorph.trial."+id,run(journey,"Goal",id));
            near(num(run(runtime,"GateTier",id,4)),4,"completed mastery "+id);
        }
        morphs.clear();
        ((Global)menu.property("cfl_rabbitformmarktier")).value=1;
        ((Global)menu.property("cfl_rabbitformuseseconds")).value=400;
        storage.put("bodymorph.activity.4",29.4);
        check(str(call(menu,"NextTierStatus",4)).contains("1 activity"),"fractional gate rounds up");
        active.value=1;call(menu,"RunFormRecovery");near(active.value,0,"stale lock released");
        active.value=6;call(menu,"RunFormRecovery");near(active.value,6,"foreign lock retained");
        active.value=300001;sgoPresent=false;
        call(ledger,"Begin",player,3,1,420.0);
        run(runtime,"StartTraining",3);
        for(int i=1;i<=22;i++)run(runtime,"Tick",player,3,1,i*6.0,6.0);
        near(num(storage.get("bodymorph.training.3")),2,"peaceful fallback without provider");
        call(ledger,"Recover");
        Instance effect=scripts.get(key(troll));
        for(var e:menu.props.entrySet())effect.vars.put("::"+e.getKey()+"_var",e.getValue());
        effect.vars.put("::cfl_trollformhaircolor_var","TrollHair");
        for(String k:List.of("Restrictions","FX"))run(runtime,"SetSetting",5,k,0.0);
        injectRecovery=true;liveForm=true;
        run(troll,"OnEffectStart",player,player);
        check(!injectRecovery,"exercised startup interruption");
        near(active.value,0,"interrupt releases shared lock");check(!bool(call(ledger,"Pending")),"deferred cleanup finishes");
        near(player.scale,1,"interrupt restores scale");check(player.hair.equals("OriginalHair") && morphs.isEmpty(),"no appearance residue");
        active.value=500042;call(ledger,"Begin",player,5,42,420.0);
        effect.vars.put("_running",true);effect.vars.put("_ownsform",true);effect.vars.put("_usesjournal",true);
        effect.vars.put("_activetoken",42);effect.vars.put("_tier",4);effect.vars.put("_finishrequested",false);
        effect.vars.put("_finished",false);effect.vars.put("_healratemod",0.0);
        run(troll,"UpdateCombatRate",player);
        near(player.value("HealRate"),1005,"peaceful rate");combat=true;run(troll,"UpdateCombatRate",player);
        near(player.value("HealRate"),1002,"combat rate");
        lastTimer=0;injectPoll=true;run(troll,"QueueFireSuppression");
        check(!injectPoll && lastTimer>0 && lastTimer<1,"overlapping fire hit replaces consumed update");
        near(player.value("HealRate"),1000,"fire removes contribution");clock+=10.1;run(troll,"UpdateRegenSuppression",player);
        near(player.value("HealRate"),1002,"combat regeneration resumes after deadline");
        call(ledger,"Recover");near(player.value("HealRate"),1000,"recovery restores baseline");
    }
    void tests() throws Exception {
        check(bool(call(ledger,"Begin",player,1,1,420.0)),"first journal starts");
        check(bool(call(ledger,"SetStat",player,1,"Health",25.0)),"stat applied"); near(player.value("Health"),1025,"health contribution");
        player.av.merge("health",7.0,Double::sum);
        call(ledger,"SetStat",player,1,"Health",40.0); near(player.value("Health"),1047,"tier-up applies difference");
        call(ledger,"SetStat",player,1,"Health",0.0); near(player.value("Health"),1007,"external health remains");
        call(ledger,"Complete",1);check(bool(call(ledger,"Pending")),"journal cannot complete before visuals");
        call(ledger,"CleanupVisuals",1); call(ledger,"Complete",1);check(!bool(call(ledger,"Pending")),"journal completes");
        call(ledger,"SetStat",player,1,"Health",25.0);near(player.value("Health"),1007,"completed owner cannot reapply");
        call(ledger,"Begin",player,3,2,420.0);call(ledger,"SetStat",player,2,"Health",50.0);
        run("cfl_BodymorphRuntime","ClearStat",player,1,"Health",40.0,true);near(player.value("Health"),1057,"late old finish cannot subtract newer cast");
        morphs.put("waist|othermod",0.6);
        active.value=0;check(bool(call(ledger,"Recover")),"orphaned journal recovers");
        near(player.value("Health"),1007,"recovery reverses only journal delta");near(active.value,0,"recovery releases owner lock");check(morphs.containsKey("waist|othermod"),"recovery preserves other morph keys");
        check(!bool(call(ledger,"Recover")),"repeat recovery is idempotent");
        run("cfl_BodymorphRuntime","SetStat",player,0,"Magicka",-15.0,0.0,false);near(player.value("Magicka"),985,"legacy active effect can update");
        run("cfl_BodymorphRuntime","ClearStat",player,0,"Magicka",-15.0,false);near(player.value("Magicka"),1000,"legacy active effect restores");
        sgo.put("sgo4.actormod.gemsrate.othermod",0.2);
        run("cfl_BodymorphSGO","Apply",player,4,0,42);near(sgo.get("sgo4.actormod.gemsrate.bodymorphalterations.42"),0.25,"rabbit SGO bonus");
        run("cfl_BodymorphSGO","Apply",player,4,4,42);near(sgo.get("sgo4.actormod.gemsrate.bodymorphalterations.42"),0.65,"SGO tier-up replaces own modifier");
        run("cfl_BodymorphSGO","Remove",player,42);check(sgo.size()==1,"SGO cleanup preserves other providers");
        sgoPresent=false;run("cfl_BodymorphSGO","Apply",player,4,4,43);check(sgo.size()==1,"SGO absence is a no-op");sgoPresent=true;
        for(int form=1;form<=5;form++) {
            run("cfl_BodymorphRuntime","ApplyPreset",player,form,4,1.0,"Preview.Main","Preview.Visible",1.0);
            check(morphs.keySet().stream().anyMatch(k->k.endsWith("|preview.main")),"form "+form+" preview exists");
            run("cfl_BodymorphRuntime","SetSetting",form,"Bust",0.0);
            run("cfl_BodymorphRuntime","ApplyPreset",player,form,4,1.0,"Preview.Main","Preview.Visible",1.0);
            near(morphs.getOrDefault("breasts|preview.main",0.0),0,"bust region disabled for form "+form);
            run("cfl_BodymorphRuntime","ResetSettings",form);
        }
        run("cfl_BodymorphRuntime","InitializeTraining");
        check(objectives.get("setobjectivedisplayed:5"),"initial discovery points toward Tolfdir");
        check(!objectives.getOrDefault("setobjectivecompleted:5",false),"discovery starts incomplete");
        for(int f=1;f<=5;f++)near(globals.get(0x920+f).value,0,"new lesson counter begins at zero");
        run("cfl_BodymorphRuntime","StartTraining",0);run("cfl_BodymorphRuntime","StartTraining",6);
        near(player.gold,1000,"invalid forms cannot take gold");
        player.gold=99;run("cfl_BodymorphRuntime","StartTraining",1);
        near(player.gold,99,"insufficient gold does not charge");
        check(!player.spells.contains(new Power(1)),"insufficient gold does not teach");
        player.gold=1000;rejectTeaching=true;run("cfl_BodymorphRuntime","StartTraining",1);
        near(player.gold,1000,"failed teaching does not charge");rejectTeaching=false;
        run("cfl_BodymorphRuntime","SetSetting",1,"Enabled",0.0);
        run("cfl_BodymorphRuntime","StartTraining",1);near(player.gold,1000,"disabled form cannot take a lesson fee");
        run("cfl_BodymorphRuntime","ResetSettings",1);
        check(bool(call(ledger,"EnterLesson")),"lesson guard can be reserved");
        run("cfl_BodymorphRuntime","StartTraining",1);near(player.gold,1000,"busy lesson cannot charge");
        call(ledger,"LeaveLesson");
        storage.put("bodymorph.activity.1",50.0);
        active.value=100009;run("cfl_BodymorphRuntime","StartTraining",1);near(player.gold,900,"lesson charges once");
        run("cfl_BodymorphRuntime","StartTraining",1);near(player.gold,900,"repeat lesson does not charge again");
        check(player.spells.contains(new Power(1)),"lesson teaches practice power");
        run("cfl_BodymorphRuntime","UpdateTraining",1);
        near(num(storage.get("bodymorph.training.1")),1,"prior activity does not satisfy a new lesson");
        run("cfl_BodymorphRuntime","FinishTraining",1);near(alterationXp,0,"incomplete lesson has no reward");
        active.value=200009;run("cfl_BodymorphRuntime","RecordActivity",1,5.0);
        near(globals.get(0x921).value,0,"another form cannot advance Doll practice");
        active.value=100009;run("cfl_BodymorphRuntime","RecordActivity",1,4.5);
        near(globals.get(0x921).value,4,"journal shows whole completed practice points");
        globals.get(0x911).value=0;globals.get(0x921).value=0;objectives.clear();
        player.spells.remove(new Power(1));
        run("cfl_BodymorphRuntime","InitializeTraining");
        near(globals.get(0x911).value,3,"load repairs underway lesson dialogue state");
        near(globals.get(0x921).value,4,"load restores saved practice count");
        check(player.spells.contains(new Power(1)),"load repairs an underway practice power");
        check(objectives.get("setobjectivecompleted:5"),"accepted lesson completes discovery");
        run("cfl_BodymorphRuntime","RecordActivity",1,5.0);run("cfl_BodymorphRuntime","RecordActivity",1,0.5);
        near(globals.get(0x921).value,10,"journal reaches ten practice points");
        near(num(storage.get("bodymorph.training.1")),2,"activity readies lesson");
        run("cfl_BodymorphRuntime","FinishTraining",1);near(num(storage.get("bodymorph.training.1")),3,"mentor completes attunement");
        run("cfl_BodymorphRuntime","FinishTraining",1);near(player.gold,900,"repeat completion changes no gold");
        near(globals.get(0x911).value,2,"completed lesson hides completed dialogue");
        near(((Global)menu.property("cfl_dollformuseseconds")).value,120,"mentor award synchronizes progression for an active tier-zero cast");
        for(int form=2;form<=5;form++) {
            active.value=form*100000+99;
            run("cfl_BodymorphRuntime","StartTraining",form);near(globals.get(0x910+form).value,3,"practice hides duplicate purchase");
            run("cfl_BodymorphRuntime","RecordActivity",form,5.0);run("cfl_BodymorphRuntime","RecordActivity",form,5.0);
            near(globals.get(0x910+form).value,1,"ready lesson exposes return dialogue");
            run("cfl_BodymorphRuntime","FinishTraining",form);near(globals.get(0x910+form).value,2,"form "+form+" completes");
        }
        near(player.gold,500,"all five lessons cost exactly 500 gold");
        near(alterationXp,750,"five lessons award Alteration XP exactly once each");
        for(int f=1;f<=5;f++){
            globals.get(0x910+f).value=0;
            run("cfl_BodymorphRuntime","InitializeTraining");
            near(globals.get(0x910+f).value,2,"completed lesson remains closed after load");
            near(globals.get(0x920+f).value,10,"completed journal counter remains ten");
        }
        run("cfl_BodymorphRuntime","StartTraining",1);run("cfl_BodymorphRuntime","FinishTraining",1);
        near(player.gold,500,"completed lessons cannot charge again");near(alterationXp,750,"completed lessons cannot reward again");
        active.value=0; call(menu,"OnConfigInit");menu.props.put("currentpage","Appearance");menu.vars.put("_previewoption",100);menu.vars.put("_selectedform",4);
        Map<String,Double> beforeStats=new HashMap<>(player.av);
        call(menu,"FeatureOptionSelect",100);near(lastTimer,8,"preview schedules expiry");
        check(morphs.keySet().stream().anyMatch(k->k.endsWith("|bodymorph.preview.main")),"preview uses separate owned key");
        clock=109;call(menu,"OnUpdate");check(morphs.keySet().stream().noneMatch(k->k.contains("|bodymorph.preview.")),"preview clears on expiry");
        check(beforeStats.equals(player.av),"preview never modifies actor values");check(morphs.containsKey("waist|othermod"),"preview expiry preserves other morphs");
        String display="cfl_BodymorphDescriptions";
        check(run(display,"StatValue","DamageResist",60.0).equals("+60"),"positive armor has a plus sign");
        check(run(display,"StatValue","WeaponSpeedMult",-0.15).equals("-15% base"),"weapon speed uses correct display units");
        check(run(display,"StatLabel","DamageResist").equals("Armor"),"armor uses a player-facing label");
        check(run(display,"StatValue","HealRate",8.0).equals("+8% max health/s"),"health regen is a rate, not a flat bonus");
        for(int f=1;f<=5;f++)for(int t=0;t<=4;t++) {
            run(display,"Refresh",f,t,0);
            String text=descriptions.get(new Power(f));
            check(text.startsWith("Tier "+t+" (7 min)")&&!text.contains("/4"),"only current tier shown for form "+f);
            check(text.length()<=90 && text.lines().count()<=2,"short card for form "+f+" tier "+t);
        }
        run(display,"Refresh",1,4,0);
        check(descriptions.get(new Power(1)).contains("+108 Armor"),"tier-four Doll armor matches scaling");
        call(ledger,"Begin",player,5,700,420.0);
        call(ledger,"SetStat",player,700,"Health",250.0);
        call(ledger,"SetStat",player,700,"HealRate",8.0);
        run(display,"Refresh",5,0,700);
        check(descriptions.get(new Power(5)).contains("Weak to fire"),"short card keeps fire warning");
        call(ledger,"SetStat",player,700,"HealRate",0.0);
        run(display,"Refresh",5,0,700);
        check(!descriptions.get(new Power(5)).contains("+8% max health/s"),"suppressed regen is not advertised as active");
        call(ledger,"SetStat",player,700,"HealRate",8.0);
        run(display,"RefreshAll");
        check(descriptions.size()==5,"load refresh covers all forms");
        descriptionsPresent=false;descriptions.clear();run(display,"RefreshAll");
        check(descriptions.isEmpty(),"missing Description Framework is a safe no-op");
        // Reset on an existing save must be isolated from cast/recovery state.
        active.value=0;
        check(!bool(call(menu,"ResetFormProgression",4)),"pending journal blocks progression reset");
        check(bool(call(ledger,"Recover")),"pending cast can finish recovery before reset");
        List<String> formNames=List.of("doll","horse","cow","rabbit","troll");
        for(int f=1;f<=5;f++){
            ((Global)menu.property("cfl_"+formNames.get(f-1)+"formmarktier")).value=3;
            ((Global)menu.property("cfl_"+formNames.get(f-1)+"formuseseconds")).value=950;
            storage.put("bodymorph.activity."+f,80.0);
            storage.put("bodymorph.training."+f,3);
            storage.put("bodymorph.trainingstart."+f,70.0);
            player.spells.add(new Power(f));globals.get(0x910+f).value=2;globals.get(0x920+f).value=10;
        }
        run("cfl_BodymorphRuntime","SetSetting",4,"Bust",0.4);
        Map<String,Double> resetStats=new HashMap<>(player.av),resetSGO=new HashMap<>(sgo);
        int resetGold=player.gold;double resetXp=alterationXp;
        check(!bool(call(menu,"ResetFormProgression",-1)),"invalid reset range is rejected");
        check(!bool(call(menu,"ResetFormProgression",6)),"foreign form is rejected");
        active.value=100123;
        check(!bool(call(menu,"ResetFormProgression",0)),"active Bodymorph blocks reset");near(active.value,100123,"reset does not release active owner");
        active.value=6;check(!bool(call(menu,"ResetFormProgression",0)),"Feral ownership blocks reset");near(active.value,6,"Feral lock is preserved");
        active.value=0;liveForm=true;
        check(!bool(call(menu,"ResetFormProgression",4)),"live effect without a token blocks reset");liveForm=false;
        menu.vars.put("_recovering",true);
        check(!bool(call(menu,"ResetFormProgression",4)),"ongoing recovery blocks reset");menu.vars.put("_recovering",false);
        check(bool(call(ledger,"EnterLesson")),"reserve lesson during reset conflict test");
        check(!bool(call(menu,"ResetFormProgression",4)),"lesson transaction blocks reset");call(ledger,"LeaveLesson");
        missingFormId=0x924;
        check(!bool(call(menu,"ResetFormProgression",0)),"missing records abort all-form reset before any changes");missingFormId=-1;
        check(player.spells.size()==5,"rejected resets leave known powers alone");
        near(num(storage.get("bodymorph.activity.4")),80,"rejected resets preserve progress");
        menu.props.put("currentpage","Status");menu.vars.put("_resetselectedprogressoption",900);menu.vars.put("_resetallprogressoption",901);menu.vars.put("_selectedform",4);
        call(menu,"OnOptionSelect",900);check(player.spells.contains(new Power(4)),"stale reset option on another page is ignored");
        menu.props.put("currentpage","Progression");acceptResetDialog=false;
        call(menu,"FeatureOptionSelect",900);check(player.spells.contains(new Power(4)),"cancelled confirmation does not unlearn");
        near(((Global)menu.property("cfl_rabbitformmarktier")).value,3,"cancelled confirmation preserves tier");
        morphs.put("waist|bodymorph.preview.main",0.4);removedTattoos.clear();tattooSyncs=0;
        acceptResetDialog=true;call(menu,"FeatureOptionSelect",900);
        check(!player.spells.contains(new Power(4)),"selected reset unlearns the chosen power");
        near(((Global)menu.property("cfl_rabbitformmarktier")).value,0,"selected reset clears tier");
        near(((Global)menu.property("cfl_rabbitformuseseconds")).value,0,"selected reset clears use timer");
        near(globals.get(0x914).value,0,"selected reset reopens Tolfdir dialogue");near(globals.get(0x924).value,0,"selected reset clears journal counter");
        near(num(storage.get("bodymorph.training.4")),0,"selected reset clears completed lesson");near(num(storage.get("bodymorph.activity.4")),0,"selected reset clears activity");
        check(!storage.containsKey("bodymorph.trainingstart.4"),"selected reset removes enrollment baseline");
        check(!objectives.get("setobjectivedisplayed:40")&&!objectives.get("setobjectivedisplayed:41"),"old lesson objectives are hidden");
        check(!objectives.get("setobjectivecompleted:40")&&!objectives.get("setobjectivecompleted:41"),"old objective completion is cleared");
        check(removedTattoos.equals(Set.of("Rabbitform/Rabbitform Moon Mark")),"selected reset removes only that form's marks");near(tattooSyncs,1,"selected reset synchronizes one tattoo batch");
        check(morphs.keySet().stream().noneMatch(k->k.contains("|bodymorph.preview.")),"reset cancels temporary appearance preview");
        check(morphs.containsKey("waist|othermod"),"reset preserves other morph keys");
        for(int f:List.of(1,2,3,5)){
            check(player.spells.contains(new Power(f)),"selected reset preserves other powers");
            near(((Global)menu.property("cfl_"+formNames.get(f-1)+"formmarktier")).value,3,"selected reset preserves other tiers");
            near(num(storage.get("bodymorph.training."+f)),3,"selected reset preserves other lessons");
        }
        run("cfl_BodymorphRuntime","InitializeTraining");check(!player.spells.contains(new Power(4)),"load does not restore a reset power");
        tattooSyncs=0;call(menu,"FeatureOptionSelect",901);
        check(player.spells.isEmpty(),"all-form reset unlearns all five powers");near(tattooSyncs,1,"all-form reset uses one tattoo synchronization");
        for(int f=1;f<=5;f++){
            near(((Global)menu.property("cfl_"+formNames.get(f-1)+"formmarktier")).value,0,"all-form reset clears each tier");
            near(((Global)menu.property("cfl_"+formNames.get(f-1)+"formuseseconds")).value,0,"all-form reset clears each use timer");
            near(globals.get(0x910+f).value,0,"all-form reset reopens each lesson");near(globals.get(0x920+f).value,0,"all-form reset clears each journal counter");
            near(num(storage.get("bodymorph.training."+f)),0,"all-form reset clears each lesson state");near(num(storage.get("bodymorph.activity."+f)),0,"all-form reset clears each activity counter");
        }
        check(objectives.get("setobjectivedisplayed:5")&&!objectives.get("setobjectivecompleted:5"),"all-form reset restores initial discovery objective");
        near(num(run("cfl_BodymorphRuntime","Setting",4,"Bust",1.0)),0.4,"reset keeps appearance settings");
        near(player.gold,resetGold,"reset does not refund or charge gold");near(alterationXp,resetXp,"reset preserves earned Alteration XP");
        check(resetStats.equals(player.av)&&resetSGO.equals(sgo),"reset preserves actor values and other provider modifiers");
        run("cfl_BodymorphRuntime","InitializeTraining");check(player.spells.isEmpty(),"all reset powers stay unlearned after load");
        run("cfl_BodymorphRuntime","StartTraining",4);
        check(player.spells.contains(new Power(4)),"Tolfdir can teach a reset power again");near(player.gold,resetGold-100,"restarted lesson charges its normal fee");
        near(num(storage.get("bodymorph.training.4")),1,"reset lesson can begin again");near(globals.get(0x924).value,0,"new lesson starts with no inherited practice");
    }
    boolean pendingObjective(int id) {
        return objectives.getOrDefault("setobjectivedisplayed:"+id,false)
            && !objectives.getOrDefault("setobjectivecompleted:"+id,false);
    }
    void journalReload() throws Exception {
        String rt="cfl_BodymorphRuntime", options="cfl_BodymorphOptions", cards="cfl_BodymorphDescriptions";
        storage.put("bodymorph.training.1",1);
        storage.put("bodymorph.training.4",3);
        storage.put("bodymorph.training.5",1);
        storage.put("bodymorph.activity.4",11.622);
        ((Global)menu.property("cfl_rabbitformmarktier")).value=1;
        near(num(run(rt,"GateTier",4,4)),1,"11.62 points cannot unlock mastery");
        for(int pass=0;pass<2;pass++){
            run(rt,"InitializeTraining");
            check(pendingObjective(10)&&pendingObjective(50),"both ongoing lessons visible after reload");
            check(!pendingObjective(40)&&!pendingObjective(41)&&!pendingObjective(5),"completed Rabbit and discovery stay closed");
            near(globals.get(0x924).value,10,"Rabbit lesson counter stays complete");
        }
        near(player.gold,1000,"reload charges nothing");
        near(alterationXp,0,"reload never repeats XP");
        check(str(run(cards,"CastMessage",5,0)).contains("10s per point"),"Troll prompt gives rate");
        check(!str(run(cards,"CastMessage",4,1)).contains("/4"),"earned tier is unambiguous");
        active.value=500031;
        sgoPresent=false; combat=true;
        run(rt,"Tick",player,5,31,5.0,5.0);
        run(rt,"Tick",player,5,31,10.0,5.0);
        near(globals.get(0x925).value,1,"ten combat seconds give one Troll point");
        storage.put("bodymorph.activity.5",10.0);
        run(rt,"InitializeTraining");run(rt,"InitializeTraining");
        check(!pendingObjective(50)&&pendingObjective(51)&&pendingObjective(10),"turn-in survives repeated reload");
        run(rt,"FinishTraining",5);
        check(pendingObjective(10)&&!pendingObjective(5),"ongoing Doll lesson keeps mentor prompt closed");
        storage.put("bodymorph.activity.1",10.0);
        run(rt,"InitializeTraining");run(rt,"FinishTraining",1);
        check(pendingObjective(5),"between lessons return to mentor");
        storage.put("bodymorph.training.2",3);storage.put("bodymorph.training.3",3);
        ((Global)menu.property("cfl_rabbitformmarktier")).value=3;
        run(rt,"InitializeTraining");
        for(int pass=0;pass<2;pass++){
            run(options,"Research",player,false);
            check(!pendingObjective(5)&&pendingObjective(55)&&pendingObjective(64),"mastery requirements persist");
        }
        for(String name:List.of("doll","horse","cow","rabbit","troll"))
            ((Global)menu.property("cfl_"+name+"formmarktier")).value=4;
        run(options,"Research",player,false);run(options,"Research",player,false);
        check(!pendingObjective(55)&&pendingObjective(70),"final report visible after reload");
        run(options,"Research",player,true);
        check(!pendingObjective(70),"graduation closes final report");
    }
    void lessonFeedback() throws Exception {
        sgoPresent=false;
        String alias="cfl_BodymorphPlayerAlias", runtime="cfl_BodymorphRuntime";
        run(runtime,"StartTraining",4);
        check(notifications.getLast().contains("Rabbitform in Magic > Powers"),"lesson explains casting");
        run(runtime,"StartTraining",1);
        notifications.clear();
        run(runtime,"RecordActivity",4,1.0);
        run(alias,"OnMenuOpen","BarterMenu");player.gold+=4;run(alias,"OnMenuClose","BarterMenu");
        near(globals.get(0x921).value,0,"untransformed trade ignored");
        near(globals.get(0x924).value,0,"untransformed movement ignored");
        check(str(run(runtime,"TrainingStatus",4)).contains("Cast Rabbitform"),"inactive lesson prompts cast");
        active.value=400031;
        sneaking=true;
        run(runtime,"Tick",player,4,31,5.0,5.0);
        check(notifications.isEmpty(),"stationary crouch earns nothing");
        storage.put("bodymorph.x",500.0);
        run(runtime,"Tick",player,4,31,10.0,5.0);
        check(notifications.size()==1 && notifications.getLast().contains("0.5/10"),"first moving sample confirms partial credit");
        check(str(run(runtime,"TrainingStatus",4)).contains("0.5/10"),"MCM shows fractional practice");
        near(globals.get(0x924).value,0,"journal waits for one full point");
        run(runtime,"InitializeTraining");
        check(notifications.size()==1,"loading preserves progress silently");
        sprinting=true;sneaking=false;
        run(runtime,"Tick",player,4,31,15.0,5.0);
        near(globals.get(0x924).value,1,"sprint and sneak combine");
        check(notifications.getLast().contains("Rabbitform practice 1/10"),"whole point feedback");
        run(runtime,"Tick",player,4,31,20.0,5.0);
        check(notifications.size()==2,"no repetitive fractional notices");
        active.value=100032;
        run(alias,"OnMenuOpen","BarterMenu");run(alias,"OnMenuClose","BarterMenu");
        check(notifications.getLast().contains("change in gold"),"unchanged gold explained");
        run(alias,"OnMenuOpen","BarterMenu");player.gold-=3;run(alias,"OnMenuClose","BarterMenu");
        near(globals.get(0x921).value,2,"a purchase earns two points");
        check(notifications.getLast().contains("Dollform practice 2/10"),"purchase confirmed");
        run(alias,"OnMenuOpen","BarterMenu");player.gold+=3;run(alias,"OnMenuClose","BarterMenu");
        check(notifications.getLast().contains("20 seconds"),"trade cooldown explained");
        near(globals.get(0x921).value,2,"cooldown does not award credit");
        for(int i=1;i<=4;i++){
            storage.put("bodymorph.journal.elapsed",20*i);
            run(alias,"OnMenuOpen","BarterMenu");player.gold+=1;run(alias,"OnMenuClose","BarterMenu");
        }
        near(globals.get(0x921).value,10,"sales complete lesson");
        check(notifications.getLast().contains("10/10. Return to Tolfdir"),"turn-in prompt");
        check(objectives.get("setobjectivedisplayed:11"),"Dollform return objective visible");
    }
    void challenges() throws Exception {
        String alias="cfl_BodymorphPlayerAlias", journey="cfl_BodymorphJourney",runtime="cfl_BodymorphRuntime";
        for(String name:List.of("doll","horse","cow","rabbit","troll"))
            ((Global)menu.property("cfl_"+name+"formmarktier")).value=3;
        active.value=100031;
        for(int i=0;i<3;i++){
            storage.put("bodymorph.journal.elapsed",20*i);
            run(alias,"OnMenuOpen","BarterMenu");player.gold-=5;run(alias,"OnMenuClose","BarterMenu");
        }
        near(num(run(journey,"Progress",1)),3,"three spaced trades");
        active.value=200031;
        storage.put("bodymorph.freight",11000.0);
        player.av.put("inventoryweight",499.0);
        storage.put("bodymorph.x",1000.0);run(journey,"Sample",player,2,5.0,5.0);
        near(num(storage.get("bodymorph.freight")),11000,"less than half load does not count");
        player.av.put("inventoryweight",500.0);
        storage.put("bodymorph.x",1000.0);run(journey,"Sample",player,2,10.0,5.0);
        player.av.remove("inventoryweight");
        String prompt=notifications.getLast();
        check(prompt.contains("Sell any item") && prompt.contains("more gold"),"sale prompt explains net gold");
        check(prompt.equals(run("cfl_BodymorphDescriptions","CastMessage",2,3)),"pending sale reminder on recast");
        double beforeSale=num(run(runtime,"Activity",2));
        run(alias,"OnMenuOpen","BarterMenu");run(alias,"OnMenuClose","BarterMenu");
        near(num(run(journey,"Progress",2)),0,"empty trade cannot deliver");
        check(notifications.getLast().contains("Sell more than you spend"),"empty trade explains how to retry");
        run(alias,"OnMenuOpen","BarterMenu");player.gold-=5;run(alias,"OnMenuClose","BarterMenu");
        near(num(storage.get("bodymorph.freight")),12000,"net purchase keeps the bonus available");
        run(alias,"OnMenuOpen","BarterMenu");player.gold+=20;run(alias,"OnMenuClose","BarterMenu");
        near(num(run(runtime,"Activity",2)),beforeSale+5,"net sale earns five bonus points");
        check(!prompt.equals(run("cfl_BodymorphDescriptions","CastMessage",2,3)),"sale clears reminder");
        near(num(run(journey,"Progress",2)),1,"profitable cargo delivery");
        near(num(storage.get("bodymorph.freight")),0,"no repeat deliveries");
        active.value=300031;storage.put("bodymorph.mmeready",1);
        sgoPresent=false;
        storage.put("bodymorph.training.3",1);
        check(str(run("cfl_BodymorphDescriptions","CastMessage",3,3)).contains("36s"),"cast tells player how long to avoid combat");
        for(int i=1;i<=5;i++)run(runtime,"Tick",player,3,31,6.0*i,6.0);
        near(num(run(runtime,"CowDelay",player,storage.get("bodymorph.dry"))),6,"remaining delay after 30s");
        combat=true;run(runtime,"Tick",player,3,31,36.0,6.0);combat=false;
        near(num(storage.get("bodymorph.dry")),30,"combat pauses the timer");
        near(num(run(journey,"Progress",3)),0,"functional provider gets grace period");
        run(runtime,"Tick",player,3,31,42.0,6.0);
        near(num(run(journey,"Progress",3)),0.5,"dry provider allows resting");
        run(runtime,"Produced",player,0.25);
        near(num(run(journey,"Progress",3)),3.5,"production earns mastery");
        near(num(storage.get("bodymorph.dry")),0,"production resets rest timer");
        near(num(run(runtime,"CowDelay",player,0.0)),36,"fresh milk restarts delay");
        storage.put("bodymorph.mmeready",0);
        near(num(run(runtime,"CowDelay",player,0.0)),0,"no active milk provider skips delay");
        run(runtime,"Tick",player,3,31,54.0,12.0);
        near(num(run(journey,"Progress",3)),4.5,"12s out of combat earns one point");
        active.value=400031;
        run(alias,"OnAnimationEvent",player,"JumpUp");run(alias,"OnAnimationEvent",player,"JumpUp");
        near(num(run(runtime,"Activity",4)),0.5,"jump spam is throttled");
        storage.put("bodymorph.x",1000.0);sneaking=true;run(journey,"Sample",player,4,5.0,5.0);
        near(num(run(journey,"Progress",4)),1000,"sneak distance");
        storage.put("bodymorph.x",50000.0);run(journey,"Sample",player,4,10.0,5.0);
        near(num(run(journey,"Progress",4)),1000,"warp ignored");
        combat=true;run(journey,"Sample",player,4,15.0,5.0);combat=false;
        run(journey,"Sample",player,4,20.0,5.0);
        check(num(run(journey,"Progress",4))>=12000,"escape credit");
        active.value=500031;combat=true;run(journey,"Sample",player,5,5.0,5.0);
        near(num(run(journey,"Progress",5)),5,"combat time");
        active.value=0;call(menu,"OnConfigInit");
        for(String page:List.of("Forms","Appearance","Progression","Integrations"))
            check(bool(call(menu,"DrawFeaturePage",page)),"renders "+page);
    }
    void uniformAndMarks() throws Exception {
        String runtime="cfl_BodymorphRuntime", cow="cfl_CowformEffect";
        call(menu,"RetireOldBrands",false);
        check(removedTattoos.size()==17 && removedTattoos.containsAll(Set.of("Rabbitform/Rabbitform Moon Mark","Trollform/Trollform Grayhide Brand")),"legacy marks migrate with persistence off");
        removedTattoos.clear();call(menu,"RetireOldBrands",false);
        check(removedTattoos.isEmpty() && tattooSyncs==1,"idle migration runs once");
        call(menu,"RemoveTemporaryTattoos",false);
        check(removedTattoos.contains("Cowform/Cowform Milk Drops") && removedTattoos.contains("Horseform/Horseform Seed Brand"),"later fades clear both brands");
        check(!removedTattoos.contains("Rabbitform/Rabbitform Moon Mark") && tattooSyncs==1,"preserve rabbit mark and batch sync");
        String dollMark="Dollform/Dollform Attunement";
        check(removedTattoos.contains(dollMark) && !removedTattoos.contains("Trollform/Trollform Grayhide Brand"),"fade clears doll lines and preserves troll rune");
        storage.put("bodymorph.brandsretired",1);
        removedTattoos.clear();call(menu,"RetireOldBrands",false);
        check(removedTattoos.equals(Set.of(dollMark,"Dollform/Porcelain Lines","Dollform/Joint Seals","Dollform/Display Sigil","Dollform/Perfect Doll Brand","Rabbitform/Rabbitform Moon Mark","Trollform/Trollform Grayhide Brand")),"v1 saves retire remaining marks");
        near(num(storage.get("bodymorph.brandsretired")),3,"v1 advances to v3");
        removedTattoos.clear();call(menu,"RetireOldBrands",false);
        check(removedTattoos.isEmpty() && tattooSyncs==2,"v3 load does not repeat migration");
        run("cfl_DollformEffect","RemoveCosmetics",player,false);
        check(!removedTattoos.contains(dollMark),"cosmetic refresh avoids duplicate line cleanup");
        run("cfl_DollformEffect","RemoveCosmetics",player,true);
        check(removedTattoos.contains(dollMark),"legacy fade removes doll lines");
        removedTattoos.clear();
        int beforeSync=tattooSyncs;
        run("cfl_DollformEffect","RetireLines",player,true);
        run("cfl_DollformEffect","RetireLines",player,true);
        check(removedTattoos.equals(Set.of(dollMark)) && tattooSyncs==beforeSync+1,"older active casts retire only doll lines once");
        active.value=300031;useSlots=true;
        int apronSlot=1<<22;
        Clothing top=new Clothing(4,false),apron=new Clothing(apronSlot,false);
        uniform.add(top);uniform.add(apron);
        slots.put(4,new Clothing(4,false));slots.put(apronSlot,new Clothing(apronSlot,false));
        run(cow,"SafeUnequipSlot",player,32);
        check(!slots.containsKey(4),"ordinary body clothing is still restricted");
        slots.put(4,new Clothing(4,true));run(cow,"SafeUnequipSlot",player,32);
        check(slots.containsKey(4),"locked body gear stays");
        run(runtime,"RecordActivity",3,1.0);
        near(num(run(runtime,"Activity",3)),1,"same slots in unrelated plugin give no bonus");
        slots.put(4,top);run(cow,"SafeUnequipSlot",player,32);
        check(slots.get(4)==top,"MilkMaid top stays equipped");
        run(runtime,"RecordActivity",3,1.0);
        near(num(run(runtime,"Activity",3)),2.25,"MilkMaid top bonus");
        slots.put(apronSlot,apron);run(runtime,"RecordActivity",3,1.0);
        near(num(run(runtime,"Activity",3)),3.75,"top and apron stack");
        near(num(storage.get("bodymorph.reserves")),0.75,"reserves scale with practice");
        slots.remove(4);run(runtime,"RecordActivity",3,1.0);
        near(num(run(runtime,"Activity",3)),5,"apron alone counts");
        slots.clear();run(runtime,"RecordActivity",3,1.0);
        near(num(run(runtime,"Activity",3)),6,"unequipping stops bonus");
    }
    void attraction() throws Exception {
        String j="cfl_BodymorphJourney";
        Actor cow=new Actor(),horse=new Actor(),cart=new Actor();
        cow.race=globals.computeIfAbsent(0x4E785,k->new Global(0));
        horse.race=globals.computeIfAbsent(0x131FD,k->new Global(0));
        cart.race=globals.computeIfAbsent(0xDE505,k->new Global(0));
        active.value=200031;nearby.add(cow);
        run(j,"Begin",player,2);run(j,"Sample",player,2,5.0,5.0);
        near(exposure,0,"Horseform ignores cow");
        nearby.add(horse);nearby.add(cart);run(j,"Sample",player,2,25.0,5.0);
        near(exposure,6,"one pulse per herd");
        run(j,"Sample",player,2,30.0,5.0);near(exposure,6,"pulse cooldown");near(herdStamina,10,"one stamina pulse per herd");
        nearby.remove(cart);run(j,"Sample",player,2,45.0,5.0);
        check(exposure==12 && notifications.size()==1,"regular horse counts with one notice per cast");
        active.value=300031;run(j,"Begin",player,3);
        cow.dead=true;run(j,"Sample",player,3,5.0,5.0);
        cow.dead=false;cow.hidden=true;run(j,"Sample",player,3,25.0,5.0);
        cow.hidden=false;cow.hostile=true;run(j,"Sample",player,3,45.0,5.0);
        cow.hostile=false;combat=true;run(j,"Sample",player,3,65.0,5.0);combat=false;
        near(exposure,12,"no dead, hidden, hostile, combat or wrong species response");
        run(j,"Sample",player,3,85.0,5.0);
        check(exposure==18 && notifications.getLast().contains("nearby cow"),"Cowform responds to cow");
        storage.put("bodymorph.settings.3.aura",0);run(j,"Sample",player,3,105.0,5.0);
        storage.put("bodymorph.settings.3.aura",1);arousalInstalled=false;run(j,"Sample",player,3,125.0,5.0);
        arousalInstalled=true;storage.put("bodymorph.journal.practice",1);run(j,"Sample",player,3,145.0,5.0);
        near(exposure,18,"toggle, missing provider and rehearsal suppress pulses");near(herdStamina,20,"only two horse pulses restore stamina");
    }
    void clothing() throws Exception {
        String journey="cfl_BodymorphJourney";
        storage.put("bodymorph.journal.token",13);
        Clothing shirt=new Clothing(4,false), locked=new Clothing(4,true);
        player.items.put(shirt,1);player.items.put(locked,1);
        run(journey,"Remember",player,shirt,13);run(journey,"RestoreOutfit",player);
        check(restored==null,"outfit restoration defaults off");
        storage.put("bodymorph.reequip",1);
        for(int i=0;i<5;i++){
            worn=i==1?locked:null;player.items.put(shirt,i==2?2:1);restored=null;
            run(journey,"Remember",player,i==3?locked:shirt,i==4?12:13);
            run(journey,"RestoreOutfit",player);
            check(i==0?restored==shirt:restored==null,"restore only owned single item in free slots "+i);
            check(lists.get("bodymorph.journal.clothing").isEmpty(),"clothing record consumed "+i);
        }
    }
    void extras() throws Exception {
        String runtime="cfl_BodymorphRuntime",alias="cfl_BodymorphPlayerAlias";
        call(menu,"OnConfigInit");menu.props.put("currentpage","Forms");
        for(int id=1;id<=5;id++){
            menu.vars.put("_selectedform",id);
            call(menu,"DrawFeaturePage","Forms");
            for(int i=1;i<=5;i++){
                call(menu,"FeatureOptionSelect",menu.vars.get("_shadeoption"));
                check(run(runtime,"FormHair",id,"Base")==globals.get(0x80C+i),"color lookup "+i+" for "+id);
            }
            run(runtime,"SavePreset",id);run(runtime,"ResetSettings",id);
            check(run(runtime,"FormHair",id,"Base").equals("Base"),"reset hair "+id);
            run(runtime,"LoadPreset",id); near(num(run(runtime,"HairShade",id)),5,"preset shade");
            Global rank=(Global)run(runtime,"TierGlobal",id);
            rank.value=4;call(menu,"DrawFeaturePage","Forms");
            call(menu,"FeatureOptionSelect",menu.vars.get("_mastershadeoption"));
            check(run(runtime,"FormHair",id,"Base")==globals.get(0x80D),"master shade "+id);
            run(runtime,"SavePreset",id);run(runtime,"ResetSettings",id);
            near(num(run(runtime,"MasterShade",id)),0,"clear mastery shade");
            run(runtime,"LoadPreset",id);near(num(run(runtime,"MasterShade",id)),1,"load mastery shade");
            rank.value=2;call(menu,"DrawFeaturePage","Forms");
            near(num(menu.vars.get("_mastershadeoption")),-1,"locked before tier four");
            check(run(runtime,"FormHair",id,"Base")==globals.get(0x811),"ordinary hair before mastery");
            if(id<4)continue;
            String mark=id==4?"Rabbitform/Rabbitform Moon Mark":"Trollform/Trollform Grayhide Brand";
            check(!bool(run(runtime,"KeepMark",id)),"opt in "+id);
            call(menu,"FeatureOptionSelect",menu.vars.get("_keepmarkoption"));
            check(addedTattoos.contains(mark),"reapply selected mark "+id);
            removedTattoos.clear();storage.put("bodymorph.journal.form",id);
            call(menu,"RemoveTemporaryTattoos",false);
            check(!removedTattoos.contains(mark),"selected mark kept through fade");
            call(menu,"FeatureOptionSelect",menu.vars.get("_keepmarkoption"));
            check(removedTattoos.contains(mark),"selected mark removed immediately");
            removedTattoos.clear();call(menu,"RemoveTemporaryTattoos",false);
            check(removedTattoos.contains(mark),"selected mark cleared on fade");
        }
        active.value=400077;
        check(bool(call(ledger,"Begin",player,4,77,420.0)),"ear growth journal");
        Global tier=(Global)run(runtime,"TierGlobal",4);tier.value=1;
        call(ledger,"ApplyVieraEars",player,77);check(ears.localId==0x80C,"short at tier one");
        tier.value=2;call(ledger,"ApplyVieraEars",player,77);check(ears.localId==0x808,"long at tier two");
        call(ledger,"RestoreVieraEars",player);check(ears.localId==0x800,"growth retains baseline");
        active.value=300077;liveForm=true;
        storage.put("bodymorph.journal.form",3);
        run("cfl_BodymorphJourney","Begin",player,3);
        Meal drink=new Meal(true,false);
        run(alias,"OnObjectEquipped",new Meal(false,false),null);
        run(alias,"OnObjectEquipped",new Meal(true,true),null);
        storage.put("bodymorph.journal.practice",1);run(alias,"OnObjectEquipped",drink,null);
        storage.put("bodymorph.journal.practice",0);
        near(num(storage.get("bodymorph.activity.3")),0,"no potion, poison or rehearsal rewards");
        run(alias,"OnObjectEquipped",drink,null);run(alias,"OnObjectEquipped",drink,null);
        near(num(storage.get("bodymorph.activity.3")),2,"one meal per window");
        near(num(storage.get("bodymorph.reserves")),0.4,"meal fills reserves");
        check(notifications.getLast().contains("+2 practice points"),"show the amount earned, not a lesson total");
        storage.put("bodymorph.journal.elapsed",30.0);run(alias,"OnObjectEquipped",drink,null);
        near(num(storage.get("bodymorph.activity.3")),4,"meal cooldown expires");
        storage.put("bodymorph.journal.elapsed",60.0);liveForm=false;run(alias,"OnObjectEquipped",drink,null);
        near(num(storage.get("bodymorph.activity.3")),4,"no reward on stale cast");
        liveForm=true;double before=herdStamina;
        for(int i=0;i<4;i++){
            storage.put("bodymorph.journal.elapsed",60.0+i*30);
            Meal greens=new Meal(true,false,"Skyrim.esm","produce"+(0x64B3F+i));
            run(alias,"OnObjectEquipped",greens,null);run(alias,"OnObjectEquipped",greens,null);
            near(herdStamina,before+15*(i+1),"one grazing bonus per window");
        }
        near(num(storage.get("bodymorph.activity.3")),12,"no double credit for grazing");
    }
    void techniques() throws Exception {
        String p="cfl_BodymorphPowers",r="cfl_BodymorphRuntime";
        call(menu,"OnConfigInit");menu.props.put("currentpage","Forms");
        for(int id=1;id<=5;id++){
            menu.vars.put("_selectedform",id);call(menu,"DrawFeaturePage","Forms");
            var options=(List<?>)menu.vars.get("_featureoptions");
            check(bool(run(r,"Enabled",id,"Technique")),"technique default enabled");
            call(menu,"FeatureOptionSelect",options.get(12));
            check(!bool(run(r,"Enabled",id,"Technique")),"toggle technique "+id);
            run(r,"SavePreset",id);run(r,"ResetSettings",id);run(r,"LoadPreset",id);
            check(!bool(run(r,"Enabled",id,"Technique")),"saved technique choice "+id);
            run(r,"ResetSettings",id);
        }
        Actor enemy=new Actor();enemy.hostile=true;enemy.target=player;
        crosshair=enemy;randomTarget=enemy;
        run(p,"Pulse",player,1,false);
        check(castSpells.equals(List.of(0x814)),"focused target counted once");
        castSpells.clear();randomTarget=null;enemy.teammate=true;
        run(p,"Pulse",player,1,false);check(castSpells.isEmpty(),"never distract teammates");
        enemy.teammate=false;run(r,"SetSetting",1,"Technique",0.0);
        run(p,"Pulse",player,1,false);check(castSpells.isEmpty(),"no forced focus when disabled");
        enemy.child=true;run(p,"Charge",player,enemy);enemy.child=false;
        enemy.hidden=true;run(p,"Charge",player,enemy);enemy.hidden=false;
        enemy.inScene=true;run(p,"Charge",player,enemy);enemy.inScene=false;
        enemy.nonHumanoid=true;run(p,"Charge",player,enemy);enemy.nonHumanoid=false;
        enemy.distance=221;run(p,"Charge",player,enemy);enemy.distance=100;
        enemy.target=null;run(p,"Charge",player,enemy);enemy.target=player;
        enemy.teammate=true;run(p,"Charge",player,enemy);enemy.teammate=false;
        mounted=true;run(p,"Charge",player,enemy);mounted=false;
        near(shoves,0,"unsafe targets ignored");
        active.value=200085;call(ledger,"Begin",player,2,85,420.0);
        run(p,"EquipPower",player,2,2,85);combat=true;sprinting=true;
        run(p,"Activate",player,2,ledger);run(p,"Activate",player,2,ledger);
        near(shoves,1,"one charge during sprint with cooldown");
        call(ledger,"Recover");combat=false;sprinting=false;
        Actor ally=new Actor();ally.av.put("health",800.0);crosshair=ally;
        run(p,"ShareReserve",player,ally,1.0);
        ally.teammate=true;ally.hidden=true;run(p,"ShareReserve",player,ally,1.0);
        ally.hidden=false;ally.dead=true;run(p,"ShareReserve",player,ally,1.0);
        ally.dead=false;ally.hostile=true;run(p,"ShareReserve",player,ally,1.0);
        ally.hostile=false;near(ally.value("Health"),800,"heal only living visible friendly teammates");
        baseAlteration=50;active.value=300086;call(ledger,"Begin",player,3,86,420.0);
        run(p,"EquipPower",player,3,4,86);storage.put("bodymorph.reserves",1.0);
        run(p,"Activate",player,3,ledger);run(p,"Activate",player,3,ledger);
        near(ally.value("Health"),824,"master share scales once");
        near(num(storage.get("bodymorph.reserves")),0,"shared healing costs one reserve");
    }
    void pace() throws Exception {
        String j="cfl_BodymorphJourney";
        active.value=200075;baseAlteration=50;
        call(ledger,"Begin",player,2,75,420.0);run(j,"Begin",player,2);
        double previous=0;
        running=true;
        int i=0;
        for(double expected:new double[]{22.4,27.2,32,32,22.4,22.4,22.4,22.4}){
            mounted=i==4; swimming=i==5;
            if(i>0){
                storage.put("bodymorph.x",i==6?9000.0:i==7?0.0:500.0);
                run(j,"Sample",player,2,i*5.0,5.0);
            }
            previous=num(run(j,"Pace",player,2,2,75,previous));
            near(player.value("SpeedMult"),1000+expected,"gallop "+i++);
        }
        previous=num(run(j,"Pace",player,2,4,75,previous));
        near(player.value("SpeedMult"),1033.6,"new tier keeps correct scaling");
        call(ledger,"Recover");near(player.value("SpeedMult"),1000,"gallop cleanup");
        active.value=300076;call(ledger,"Begin",player,3,76,420.0);
        previous=num(run(j,"Pace",player,3,2,76,0.0));
        near(player.value("SpeedMult"),988,"no provider keeps original pace");
        storage.put("bodymorph.mmeready",1);storage.put("mme.milkmaid.milkmaximum",4.0);
        for(int milk:new int[]{0,3,4,1}){
            storage.put("mme.milkmaid.milkcount",milk*1.0);
            previous=num(run(j,"Pace",player,3,2,76,previous));
            near(player.value("SpeedMult"),milk==4?988:milk==3?990:992,"cow pace at "+milk);
        }
        call(ledger,"Recover");near(player.value("SpeedMult"),1000,"cow pace cleanup");
    }
    void flair() throws Exception {
        String r="cfl_BodymorphRuntime",j="cfl_BodymorphJourney",a="cfl_BodymorphPlayerAlias";
        call(menu,"OnConfigInit");menu.props.put("currentpage","Forms");
        Set<Integer> effects=new HashSet<>();
        for(int id=1;id<=5;id++){
            menu.vars.put("_selectedform",id);call(menu,"DrawFeaturePage","Forms");
            run(r,"SetSetting",id,"FX",0.0);
            playback.clear();run(r,"Feedback",player,id,false);
            run("cfl_BodymorphPowers","PlayCue",player,id);
            check(playback.isEmpty(),"legacy FX off keeps both off");
            call(menu,"FeatureOptionSelect",menu.vars.get("_soundsoption"));
            run(r,"Feedback",player,id,false);check(playback.size()==1,"sound alone");
            List<?> opts=(List<?>)menu.vars.get("_featureoptions");
            call(menu,"FeatureOptionSelect",opts.get(5));
            call(menu,"FeatureOptionSelect",menu.vars.get("_soundsoption"));
            playback.clear();run(r,"Feedback",player,id,false);run(r,"Feedback",player,id,true);
            check(playback.size()==2 && playback.getFirst().equals(playback.getLast()),"visuals alone");
            effects.add(playback.getFirst());
            call(menu,"FeatureOptionSelect",menu.vars.get("_strengthoption"));
            near(num(run(r,"Opacity",id,0.95,false)),1,"bold alpha capped");
            if(id==1){
                for(String field:List.of("_faceStrengthOption","_nailsOption","_lipOption"))
                    call(menu,"FeatureOptionSelect",menu.vars.get(key(field)));
            }else if(id==3)call(menu,"FeatureOptionSelect",menu.vars.get("_spotsoption"));
            run(r,"SavePreset",id);run(r,"ResetSettings",id);run(r,"LoadPreset",id);
            check(!bool(run(r,"SoundEnabled",id)) && bool(run(r,"Enabled",id,"FX")),"split preset");
            near(num(run(r,"Opacity",id,0.5,false)),0.7,"preset tattoo intensity");
        }
        check(effects.equals(Set.of(0x73321,0xABF07,0x4E220,0x91870,0x7D450)),"five distinct form effects");
        Instance doll=scripts.get("cfl_dollformeffect");doll.vars.put("_tier",2);call(doll,"ApplyCosmetics",player);
        near(opacity.get("Doll Blush"),0.42,"independent makeup intensity");
        check(colors.get("Doll Hand Polish")==0xFFAF1836 && colors.get("Doll Foot Polish")==0xFFAF1836 && colors.get("Doll Lip Tint")==0xFFE17754,"selected cosmetics");
        run("cfl_CowformEffect","ApplyCosmetics",player);
        check(colors.get("Cow Body Spots")==0xFF70412B,"selected spots");
        active.value=200073;run(j,"Begin",player,2);
        for(int i=0;i<6;i++){
            running=i==1;sprinting=i==2;mounted=i==3;swimming=i==4;
            storage.put("bodymorph.x",i==5?0.0:400.0);run(j,"Sample",player,2,5.0*i,5.0);
            near(herdStamina,10,"horse bonus only on foot at a walk");
        }
        active.value=400073;sneaking=true;
        run(j,"Sample",player,4,5.0,5.0);near(herdStamina,17.5,"sneaking recovery");
        sneaking=false;run(j,"Sample",player,4,10.0,5.0);near(herdStamina,17.5,"no standing recovery");
        active.value=300073;liveForm=true;storage.put("bodymorph.journal.state",1);
        run(j,"Begin",player,3);
        run(a,"OnObjectEquipped",new Meal(false,false,"MilkModNEW.esp","MME_OverMilkingEff"),null);
        run(a,"OnObjectEquipped",new Meal(true,true,"MilkModNEW.esp","MME_Milk_01"),null);
        near(num(storage.get("bodymorph.reserves")),0,"reject poison and unrelated MME effects");
        run(a,"OnObjectEquipped",hearthMilk,null);run(a,"OnObjectEquipped",hearthMilk,null);
        near(num(storage.get("bodymorph.reserves")),1,"one reserve from milk within meal window");
        storage.put("bodymorph.journal.elapsed",30);
        run(a,"OnObjectEquipped",new Meal(false,false,"MilkModNEW.esp","MME_Milk_Test"),null);
        near(num(storage.get("bodymorph.reserves")),2,"dedicated milk allowed without food flag");
        storage.put("bodymorph.reserves",2.8);storage.put("bodymorph.journal.elapsed",60);
        run(a,"OnObjectEquipped",hearthMilk,null);near(num(storage.get("bodymorph.reserves")),3,"reserve cap");
        check(run(r,"PracticeEarned",0.05).equals("Under 0.1 practice earned."),"small positive award");
        check(run(r,"PracticeEarned",0.0).equals("No practice earned."),"zero award");
    }
    void milkCompletion() throws Exception {
        String a="cfl_BodymorphPlayerAlias", event="OnMMEMilked", r="cfl_BodymorphRuntime";
        active.value=300073;storage.put("bodymorph.journal.state",1);
        run(a,event,player,2,0,0);liveForm=true;
        run(a,event,ledger,2,0,0);run(a,event,player,0,0,0);
        active.value=200073;run(a,event,player,2,0,0);active.value=300073;
        storage.put("bodymorph.journal.practice",1);run(a,event,player,2,0,0);
        storage.put("bodymorph.journal.practice",0);
        run(r,"SetSetting",3,"MME",0.0);run(a,event,player,2,0,0);
        near(alterationXp,0,"ignore stale, NPC, empty, wrong, rehearsal or disabled milking");
        near(num(run(r,"Activity",3)),0,"no practice on rejected events");
        run(r,"SetSetting",3,"MME",1.0);run(a,event,player,4,0,0);
        near(num(run(r,"Activity",3)),3,"milking gives one practice award per session");
        near(num(storage.get("bodymorph.reserves")),0.6,"milking reserve");
        near(alterationXp,10,"milking skill XP");
    }
    void furLifecycle(int coat) throws Exception {
        String r="cfl_BodymorphRuntime", cow="cfl_CowformEffect";
        String shade=List.of("spots","brown","black","white").get(coat);
        cowPack=true;coatFiles=true;run(r,"SetSetting",3,"Spots",(double)coat);
        for(int tier=0;tier<=4;tier++){
            scripts.get(key(cow)).vars.put("_tier",tier);
            run(cow,"ApplyProgressTattoo",player);run(cow,"ApplyCosmetics",player);
            check(furApplied.containsKey("Body"),"missing body "+furApplied+" "+partData+" "+colors);
            check(furApplied.get("Body").endsWith(shade+"_phase_0"+(1+2*tier)+".dds"),"fur stage "+tier);
            check(furApplied.get("Hands").endsWith((coat==0?"brown":shade)+"_hands.dds"),"hand texture");
            check(furApplied.containsKey("Face")== (tier==4) && furApplied.containsKey("Hands") && furApplied.containsKey("Feet")== (tier<2),"coat areas");
            check(!colors.containsKey("Cow Body Spots")&&!colors.containsKey("Cow Heavy Spots")&&!colors.containsKey("Cowform Milk Drops"),"no white markings with fur");
        }
        call(menu,"RemoveTemporaryTattoos",false);
        check(furApplied.isEmpty(),"recovery removes coat");
        coatFailure=true;run(cow,"ApplyCosmetics",player);
        check(furApplied.isEmpty(),"no partial coat when body slot unavailable");
        coatFailure=false;run(cow,"ApplyCosmetics",player);
        run(cow,"RemoveCosmetics",player,true);
        check(furApplied.isEmpty(),"fade removes coat");
        run(r,"SetSetting",3,"CowFur",0.0);run(cow,"ApplyCosmetics",player);
        check(furApplied.isEmpty()&&colors.containsKey("Cow Body Spots"),"fur toggle restores prior appearance");
    }
    void cowPackGear(int coat) throws Exception {
        String rt="cfl_BodymorphRuntime";
        cowPack=true;useSlots=true;active.value=300057;
        check(bool(call(ledger,"Begin",player,3,57,420.0)),"Cowform accessory owner");
        run(rt,"SetSetting",3,"Spots",(double)coat);
        fullBac=true;call(ledger,"ApplyCowGear",player,57,4);fullBac=false;
        call(ledger,"ApplyCowGear",player,56,4);
        check(slots.isEmpty(),"full BAC and wrong owner skip");
        call(ledger,"ApplyCowGear",player,57,0);
        check(slots.size()==1&&slots.containsValue(cowItem(0x810+coat)),"coat and small horns");
        player.items.put(cowItem(0x830),1);
        call(ledger,"ApplyCowGear",player,57,1);
        check(slots.size()==2&&slots.containsValue(cowItem(0x800+coat)),"tier 1 tail");
        call(ledger,"ApplyCowGear",player,57,2);
        check(slots.size()==3&&slots.containsValue(cowItem(0x830)),"bell, udder opt in");
        call(ledger,"ApplyCowGear",player,57,3);
        check(slots.size()==4 && slots.containsValue(cowItem(0x820+coat))&&slots.containsValue(cowItem(0x831)),"long horns and ring");
        call(ledger,"ApplyCowGear",player,57,4);
        call(ledger,"ApplyAccessories",player,3,57,true,-1);
        check(slots.size()==5&&slots.containsValue(cowItem(0x832)),"barefoot hooves and reload");
        call(ledger,"RestoreAccessories",player);
        check(slots.isEmpty()&&player.items.get(cowItem(0x830))==1,"return borrowed bell");
        run(rt,"SetSetting",3,"CowUdder",1.0);run(rt,"SetSetting",3,"CowRing",0.0);
        storage.put("bodymorph.mmeready",1);storage.put("mme.milkmaid.milkmaximum",4.0);
        var boot=new Clothing(128,true);
        slots.put(128,boot);slots.put(4,new Clothing(4,false));
        call(ledger,"ApplyCowGear",player,57,4);
        check(slots.get(128)==boot && !slots.containsKey(1<<23)&&!slots.containsKey(1<<14),"skip boots, top and disabled ring");
        call(ledger,"RestoreAccessories",player);slots.remove(4);
        call(ledger,"ApplyCowGear",player,57,4);
        check(slots.containsValue(cowItem(0x833)),"small udder");
        storage.put("mme.milkmaid.milkcount",3.0);
        call(ledger,"UpdateCowStock",player,57);
        check(slots.containsValue(cowItem(0x834)),"full at 75 percent");
        storage.put("mme.milkmaid.milkcount",0.0);
        call(ledger,"UpdateCowStock",player,57);
        check(slots.containsValue(cowItem(0x833)),"small after milking");
        slots.put(4,new Clothing(4,false));call(ledger,"UpdateCowStock",player,57);
        check(!slots.containsKey(1<<23),"hide udder if a top is equipped later");
        slots.remove(4);call(ledger,"ApplyCowGear",player,57,4);
        var replacement=new Clothing(1<<23,true);slots.put(1<<23,replacement);
        storage.put("mme.milkmaid.milkcount",4.0);
        call(ledger,"UpdateCowStock",player,57);
        call(ledger,"RestoreAccessories",player);call(ledger,"RestoreAccessories",player);
        check(slots.size()==2 && slots.containsValue(replacement) && slots.containsValue(boot),"keep manual swaps");
        check(player.items.values().stream().mapToInt(Integer::intValue).sum()==1,"no temporary items retained");
    }
    void visualTiers(int id) throws Exception {
        String r="cfl_BodymorphRuntime";
        active.value=id*100000+41;animalPacks=true;
        check(bool(call(ledger,"Begin",player,id,41,420.0)),"start tier appearance");
        int own=skin;
        call(ledger,"ApplyAccessories",player,id,41,false,0);
        if(id==2){
            check(tailSlot==shortTail,"short tail first");
            call(ledger,"PromoteLook",player,2,42,4);
            check(tailSlot==shortTail,"wrong owner cannot change length");
            call(ledger,"PromoteLook",player,2,41,1);
            check(tailSlot==shortTail,"same length held");
            call(ledger,"PromoteLook",player,2,41,2);
            check(tailSlot==horseTail && player.items.get(shortTail)==0,"normal tail replaces short");
            call(ledger,"PromoteLook",player,2,41,4);
            check(tailSlot==longTail && player.items.get(horseTail)==0,"long tail replaces normal");
            call(ledger,"RestoreAccessories",player);
            check(tailSlot==null && player.items.get(longTail)==0,"last tail removed");
            player.items.put(shortTail,1);
            call(ledger,"ApplyAccessories",player,id,41,false,0);
            Object other=new Clothing(1024,true,999);
            tailSlot=other;call(ledger,"PromoteLook",player,2,41,4);
            call(ledger,"RestoreAccessories",player);
            check(tailSlot==other && player.items.get(shortTail)==1,"no replacing manual tail or deleting owned one");
            tailSlot=null;
        }else{
            int target=id==1?0xDDDDDD:0x638171;
            for(int tier=0;tier<5;tier++){
                if(tier>0)call(ledger,"PromoteLook",player,id,41,tier);
                int mixed=0;
                for(int shift:new int[]{0,8,16}){
                    int base=(own>>shift)&255,end=(target>>shift)&255;
                    mixed|=Math.round((base*(4-tier)+end*(tier+1))/5f)<<shift;
                }
                check(skin==mixed,"baseline blend "+id+" tier "+tier);
                skin=own;originalColorSlot.rgb=123;
                call(ledger,"ApplyAccessories",player,id,41,true,-1);
                check(skin==mixed,"restore tier tint on load");
            }
            call(ledger,"RestoreAccessories",player);check(skin==own,"original skin restored");
            call(ledger,"ApplyAccessories",player,id,41,false,0);
            skin=0x456789;call(ledger,"PromoteLook",player,id,41,4);
            call(ledger,"RestoreAccessories",player);check(skin==0x456789,"manual recolor preserved");skin=own;
        }
        call(ledger,"Recover");
        call(menu,"OnConfigInit");menu.props.put("currentpage","Forms");menu.vars.put("_selectedform",id);
        call(menu,"DrawFeaturePage","Forms");call(menu,"FeatureOptionSelect",menu.vars.get("_tierlookoption"));
        run(r,"SavePreset",id);run(r,"ResetSettings",id);run(r,"LoadPreset",id);
        check(!bool(run(r,"Enabled",id,"TierLook")),"constant look preset "+id);
        active.value=id*100000+42;call(ledger,"Begin",player,id,42,420.0);
        call(ledger,"ApplyAccessories",player,id,42,false,0);
        check(id==2?tailSlot==horseTail:skin==(id==1?0xDDDDDD:0x638171),"original constant look");
        call(ledger,"RestoreAccessories",player);
    }
    void notebookAndInterruption() throws Exception {
        String runtime="cfl_BodymorphRuntime", alias="cfl_BodymorphPlayerAlias";
        check(str(run(runtime,"FieldNote",0)).isEmpty(),"empty notebook");
        for(int i=1;i<=7;i++)run(runtime,"AddFieldNote",2,"event "+i);
        check(str(run(runtime,"FieldNote",0)).endsWith("event 7"),"newest notebook entry first");
        check(str(run(runtime,"FieldNote",4)).endsWith("event 3"),"notebook retains latest five");
        check(str(run(runtime,"FieldNote",5)).isEmpty(),"notebook bounded to five");
        active.value=400063;liveForm=true;
        storage.put("bodymorph.wasfighting",1);
        run(alias,"OnActorDefeated",new Actor());
        check(num(storage.get("bodymorph.wasfighting"))==1,"follower defeat ignored");
        run(alias,"OnActorDefeated",player);
        check(num(storage.get("bodymorph.wasfighting"))==0,"player defeat clears escape state");
        player.defeated=true;
        check(bool(run(runtime,"Interrupted",player)),"defeat pauses activity");
        run(alias,"OnActorRescued",player);player.defeated=false;combat=true;
        check(bool(run(runtime,"Interrupted",player)),"rescue during combat stays interrupted");
        combat=false;check(bool(run(runtime,"Interrupted",player)),"first safe sample still paused");
        check(!bool(run(runtime,"Interrupted",player)),"normal activity resumes after safety");
        sneaking=true;
        run("cfl_BodymorphJourney","QuietMile",player,3000.0,false);
        run("cfl_BodymorphJourney","QuietMile",player,3000.0,false);
        check(!str(run(runtime,"FieldNote",0)).contains("shelter"),"quiet mile requires shelter");
        run("cfl_BodymorphJourney","QuietMile",player,0.0,true);
        check(str(run(runtime,"FieldNote",0)).contains("shelter"),"quiet mile records safe arrival");
        int count=(int)num(storage.get("bodymorph.notebook.next"));
        run("cfl_BodymorphJourney","QuietMile",player,6000.0,true);
        check(num(storage.get("bodymorph.notebook.next"))==count,"quiet mile records once per day");
        run(runtime,"ApplyPreset",player,3,2,1.0,"Own","Old",1.0);
        double bust=morphs.get("breastssh|own"), belly=morphs.get("pregnancybelly|own");
        morphs.put("breastssh|othermod",0.8);
        run(runtime,"SetSetting",3,"SoftOverlap",1.0);
        run(runtime,"ApplyPreset",player,3,2,1.0,"Own","Old",1.0);
        near(morphs.get("breastssh|own"),bust*0.5,"soft overlap halves own bust");
        near(morphs.get("pregnancybelly|own"),belly*0.5,"soft overlap halves own belly");
        near(morphs.get("breastssh|othermod"),0.8,"soft overlap preserves other mod key");
        run(runtime,"SavePreset",3);run(runtime,"ResetSettings",3);
        near(num(run(runtime,"Setting",3,"SoftOverlap",0.0)),0,"reset disables overlap option");
        run(runtime,"LoadPreset",3);
        near(num(run(runtime,"Setting",3,"SoftOverlap",0.0)),1,"preset restores overlap option");
        check(bool(run(runtime,"MMEAssisted")),"existing MME setting remains assisted by default");
        storage.put("bodymorph.mmeobserve",1);
        check(!bool(run(runtime,"MMEAssisted")),"observation disables assisted production");
        run("cfl_CowformEffect","PulseMilkMod",player);
        run(alias,"OnFMWidget",100.0,"private text",8,0.0,0.0,0.0);
        check(!bool(run(runtime,"FMRecoveryVisible",player)),"FM observation defaults off");
        storage.put("bodymorph.fm.observe",1);
        run(alias,"OnFMWidget",100.0,"private text",8,0.0,0.0,0.0);
        check(bool(run(runtime,"FMRecoveryVisible",player)),"visible recovery observed with consent");
        check(!storage.containsValue("private text"),"FM text never stored");
        gameTime+=0.26;
        check(!bool(run(runtime,"FMRecoveryVisible",player)),"FM observation expires");
        run(alias,"OnFMWidget",0.0,"hidden",8,0.0,0.0,0.0);
        check(!bool(run(runtime,"FMRecoveryVisible",player)),"hidden widget clears observation");
        run(alias,"OnFMWidget",100.0,"visible",8,0.0,0.0,0.0);
        run(alias,"RefreshFMObservation");
        check(!bool(run(runtime,"FMRecoveryVisible",player)),"load clears observation");
    }
    void trollHands(int id, boolean replacement) throws Exception {
        String alias="cfl_BodymorphPlayerAlias";
        active.value=id*100000+63;liveForm=true;
        call(ledger,"Begin",player,id,63,420.0);
        Power left=new Power(2301),right=new Power(2302),voice=new Power(2303);
        player.spells.add(left);player.spells.add(right);
        hands[0]=left;hands[1]=right;hands[2]=voice;
        call(ledger,"BlockTrollSpells",player,62,true);check(hands[0]==left,"wrong troll token");
        storage.put("bodymorph.journal.practice",1);
        call(ledger,"BlockTrollSpells",player,63,true);check(hands[1]==right,"rehearsal leaves spells");
        storage.put("bodymorph.journal.practice",0);
        call(ledger,"BlockTrollSpells",player,63,true);
        check(hands[0]==null && hands[1]==null && hands[2]==voice,"both hands cleared, voice left alone");
        hands[1]=left;run(alias,"OnObjectEquipped",left,null);
        check(hands[1]==null,"equipment event clears new spell");
        hands[0]=right;run(alias,"OnMenuClose","FavoritesMenu");
        check(hands[0]==null,"favorites recheck");
        if(replacement)heldType[1]=5;
        liveForm=false;call(ledger,"Recover");
        check(hands[0]==(replacement?null:left)&&hands[1]==(replacement?null:right)&&hands[2]==voice,"respect new weapon or restore spells");
        hands[1]=right;run(alias,"OnObjectEquipped",right,null);
        check(hands[1]==right,"no restriction after recovery");
    }
    void animalGear(int id) throws Exception {
        animalPacks=true;active.value=id*100000+57;
        check(bool(call(ledger,"Begin",player,id,57,420.0)),"animal journal");
        Clothing e=id==2?horseEars:cowEars,occupied=new Clothing(8192,true);
        animalSlot=occupied;tailSlot=occupied;
        call(ledger,"ApplyAccessories",player,id,57,false,-1);call(ledger,"RestoreAccessories",player);
        check(animalSlot==occupied && tailSlot==occupied,"skip occupied slots");
        animalSlot=null;tailSlot=null;
        call(ledger,"ApplyAccessories",player,id,57,false,-1);call(ledger,"ApplyAccessories",player,id,57,true,-1);
        check(animalSlot==e && tailSlot==(id==2?horseTail:null) && player.items.get(e)==1,"wear form gear once");
        call(ledger,"RestoreAccessories",player);
        check(animalSlot==null && tailSlot==null && player.items.get(e)==0 && player.items.getOrDefault(horseTail,0)==0,"remove temporary gear");
        player.items.put(e,1);call(ledger,"ApplyAccessories",player,id,57,false,-1);
        animalSlot=occupied;call(ledger,"RestoreAccessories",player);
        check(animalSlot==occupied && player.items.get(e)==1,"preserve manual swap and borrowed ears");
    }
    void accessories(int id) throws Exception {
        String r="cfl_BodymorphRuntime";
        active.value=id*100000+57;
        check(bool(call(ledger,"Begin",player,id,57,420.0)),"accessory journal");
        call(ledger,"ApplyAccessories",player,id,56,false,-1);
        check(eyes==baselineEyes && tailSlot==null && skin==0xB89375,"ignore wrong owner");
        if(id==4){
            Object occupied=new Clothing(1024,true);
            tailSlot=occupied;compatible=false;
            call(ledger,"ApplyAccessories",player,id,57,false,-1);call(ledger,"RestoreAccessories",player);
            check(tailSlot==occupied && tailAddCount==0 && eyes==baselineEyes,"respect occupied gear and unsupported race");
            tailSlot=null;female=false;compatible=true;
            call(ledger,"ApplyAccessories",player,id,57,false,-1);call(ledger,"RestoreAccessories",player);
            check(tailSlot==null && eyes==baselineEyes,"avoid female-only assets on male models");
            female=true;arousalInstalled=false;
            call(ledger,"ApplyAccessories",player,id,57,false,-1);
            check(eyes==baselineEyes && tailSlot==null,"optional plugins absent");
            arousalInstalled=true;tailSlot=fluffy;player.items.put(fluffy,1);
            call(ledger,"ApplyAccessories",player,id,57,false,-1);call(ledger,"RestoreAccessories",player);
            check(tailSlot==fluffy && player.items.get(fluffy)==1,"keep pre-equipped fluffy tail");
            tailSlot=null;
        }
        for(String field:List.of("FormEyes","FormTone","RabbitTail"))run(r,"SetSetting",id,field,0.0);
        call(ledger,"ApplyAccessories",player,id,57,false,-1);
        check(eyes==baselineEyes && skin==0xB89375 && tailSlot==null,"individual toggles off");
        run(r,"ResetSettings",id);call(ledger,"ApplyAccessories",player,id,57,false,-1);
        Eyes applied=eyes;int appliedSkin=skin;
        eyes=baselineEyes;skin=0xB89375;
        call(ledger,"ApplyAccessories",player,id,57,true,-1);
        check(eyes.equals(applied) && skin==appliedSkin,"restore cast after 3D rebuild");
        Eyes manual=new Eyes(0xBAD);eyes=manual;skin=0x123456;
        call(ledger,"ApplyAccessories",player,id,57,true,-1);
        check(bool(call(ledger,"Recover")) && eyes==manual && skin==0x123456,"recovery preserves independent appearance changes");
        if(id==4)check(tailAddCount==0 && tailSlot==null && player.items.get(fluffy)==1,"return borrowed tail to inventory");
    }
    void rabbitEars() throws Exception {
        String runtime="cfl_BodymorphRuntime";
        call(menu,"OnConfigInit");menu.props.put("currentpage","Forms");menu.vars.put("_selectedform",4);
        for(int style:new int[]{4,0,1,2,3}){
            call(menu,"DrawFeaturePage","Forms");
            near(num(run(runtime,"VieraStyle")),style,"ear style selector "+style);
            if(style==3)run(runtime,"SavePreset",4);
            call(menu,"FeatureOptionSelect",menu.vars.get("_vieraoption"));
        }
        run(runtime,"LoadPreset",4);
        near(num(run(runtime,"VieraStyle")),3,"short SMP survives preset restore");
        run(runtime,"ResetSettings",4);
        near(num(run(runtime,"VieraStyle")),4,"default to growing ears");
        active.value=400077;
        check(bool(call(ledger,"Begin",player,4,77,420.0)),"ear journal");
        call(ledger,"ApplyVieraEars",player,76);
        vieraInstalled=false;call(ledger,"ApplyVieraEars",player,77);
        vieraInstalled=true;vieraRace=false;call(ledger,"ApplyVieraEars",player,77);
        vieraRace=true;missingFormId=0x800;call(ledger,"ApplyVieraEars",player,77);
        missingFormId=0x80C;call(ledger,"ApplyVieraEars",player,77);
        missingFormId=-1;run(runtime,"SetSetting",4,"VieraEars",0.0);call(ledger,"ApplyVieraEars",player,77);
        check(ears==null && headUpdates==0,"stale owner, absent plugin, unsupported race, missing parts and Off skip ears");
        run(runtime,"SetSetting",4,"VieraEars",1.0);
        for(int id:new int[]{0xBAD,0x804}){
            ears=new Ears(id);call(ledger,"ApplyVieraEars",player,77);
            call(ledger,"RestoreVieraEars",player);
            check(ears.localId==id && headUpdates==0,"never claim an unrelated part or already matching ears");
        }
        run(runtime,"SetSetting",4,"VieraEars",2.0);
        call(ledger,"ApplyVieraEars",player,77);
        check(ears.localId==0x808,"SMP applied");
        ears=new Ears(0x80C);
        call(ledger,"ApplyVieraEars",player,77);call(ledger,"RestoreVieraEars",player);
        check(ears.localId==0x80C && headUpdates==1,"preserve a new manual choice across reload and cleanup");
        ears=new Ears(0x808);run(runtime,"SetSetting",4,"VieraEars",3.0);
        call(ledger,"ApplyVieraEars",player,77);
        check(ears.localId==0x80C,"short SMP applied");
        check(bool(call(ledger,"Recover")) && ears.localId==0x808,"orphan recovery restores prior SMP style");
    }
    void alteration() throws Exception {
        String r="cfl_BodymorphRuntime", d="cfl_BodymorphDescriptions";
        for(double[] pair:new double[][]{{-5,.6},{0,.6},{15,.66},{50,.8},{75,.9},{100,1},{160,1}}){
            baseAlteration=pair[0]; near(num(run(r,"AlterationFactor",player)),pair[1],"Alteration curve "+pair[0]);
        }
        baseAlteration=50;
        near(num(run(r,"CastFactor",player)),1,"old cast without snapshot retains full strength");
        active.value=500045;call(ledger,"Begin",player,5,45,420.0);
        call(ledger,"SetStat",player,45,"Health",250.0);
        near(player.value("Health"),1200,"scaled Troll HP");
        baseAlteration=100;
        call(ledger,"SetStat",player,45,"Health",390.0);
        call(ledger,"SetStat",player,45,"Health",390.0);
        near(player.value("Health"),1312,"promotion at locked factor, never compounds");
        call(ledger,"SetStat",player,45,"HealRate",5.0);
        call(ledger,"SetStat",player,45,"HealRate",0.0);
        near(player.value("HealRate"),1000,"fire removes actual scaled regeneration");
        call(ledger,"SetStat",player,45,"HealRate",2.0);
        near(player.value("HealRate"),1001.6,"regen resumes at original skill");
        call(ledger,"SetStat",player,45,"FireResist",-100.0);
        near(player.value("FireResist"),900,"unchanged weakness");
        check(str(run(d,"Highlights",5,4,true)).contains("+312 HP"),"live card uses cast skill");
        check(str(run(d,"Highlights",5,4,false)).contains("+390 HP"),"preview uses current skill");
        call(ledger,"Recover");near(player.value("Health"),1000,"recovery refunds exact scaled amount");
        baseAlteration=50;active.value=0;run("cfl_BodymorphPlayerAlias","OnMenuOpen","MagicMenu");
        String[] expected={"+48 Armor","+16% speed","+24 carry weight","+24% speed","+200 HP"};
        for(int id=1;id<=5;id++)check(descriptions.get(new Power(id)).contains(expected[id-1]),"scaled card "+id);
    }
    void lifecycle(int id, boolean rehearsal) throws Exception {
        String name=List.of("Doll","Horse","Cow","Rabbit","Troll").get(id-1);
        Instance effect=scripts.get(key("cfl_"+name+"formEffect"));
        for(var e:menu.props.entrySet())effect.vars.put("::"+e.getKey()+"_var",e.getValue());
        effect.vars.put("::cfl_"+key(name)+"formhaircolor_var","FormHair");
        for(String k:List.of("Restrictions","FX","Horns","MME","Aura","SGO"))run("cfl_BodymorphRuntime","SetSetting",id,k,0.0);
        sgoPresent=false;
        String stat=List.of("Speechcraft","CarryWeight","Health","Sneak","DamageResist").get(id-1);
        double target=new double[]{37,250,125,55,130}[id-1];
        Global tier=(Global)menu.property("cfl_"+key(name)+"formmarktier");
        tier.value=rehearsal?0:4;
        effect.vars.put("::practicecast_var",rehearsal);
        if(rehearsal){
            for(String k:List.of("Restrictions","Horns","MME","Aura","SGO"))run("cfl_BodymorphRuntime","SetSetting",id,k,1.0);
            call(menu,"OnConfigInit");menu.props.put("currentpage","Field Tests");
            menu.vars.put("_selectedform",id);
            check(bool(call(menu,"DrawFeaturePage","Field Tests")),"draw rehearsal page");
            call(menu,"FeatureOptionSelect",menu.vars.get("_testbutton"));
            call(menu,"OnUpdate");
            check(castSpells.equals(List.of(0xA60+id)),name+" correct rehearsal spell dispatched");
            castSpells.clear();
        }
        liveForm=true;
        call(effect,"OnEffectStart",player,player);
        check(bool(call(ledger,"Pending"))&&!bool(call(ledger,"Writing")),name+" enters idle with a journal");
        if(id==1){
            check(!addedTattoos.contains("Dollform/Dollform Attunement") && addedTattoos.contains("Dollform Cosmetics/Doll Foot Polish"),"Dollform keeps polish without neck lines");
            check(addedTattoos.containsAll(Set.of("Dollform Cosmetics/Doll Hand Polish","Dollform Cosmetics/Doll Blush","Dollform Cosmetics/Doll Lip Tint")),"mastered Doll cosmetics");
            check(removedTattoos.contains("Dollform/Dollform Attunement"),"Dollform removes legacy lines at cast start");
            call(effect,"ApplyCosmetics",player);
            check(!addedTattoos.contains("Dollform/Dollform Attunement"),"tier refresh cannot reapply lines");
            effect.vars.put("_linesretired",false);
            removedTattoos.clear();
            call(effect,"OnUpdate");
            check(removedTattoos.contains("Dollform/Dollform Attunement"),"first update repairs pre-patch cast");
        }
        if(id==4){
            check(ears!=null && ears.localId==0x808,"full SMP ears on Rabbitform and rehearsal");
            ears=null; // Simulate a reload rebuilding the original head.
        } else check(ears==null && headUpdates==0,name+" leaves the Viera slot alone");
        check(eyes.id==new int[]{0x928,0x850,0x850,0x8CA,0x84D}[id-1],name+" correct eyes");
        check(skin==new int[]{0xDDDDDD,0xB89375,0xB89375,0xB89375,0x638171}[id-1],name+" correct skin");
        check(tailSlot==(id==4?fluffy:null),name+" matching tail");
        check(player.hair.equals("FormHair") && !morphs.isEmpty(),name+" appearance applied");
        if(id==5){
            near(player.scale,1.4,"mastered Trollform growth");
            Actor enemy=new Actor();enemy.hostile=true;double before=herdStamina;
            call(effect,"OnHit",enemy,new Weapon(7),null,false,false,false,true);
            call(effect,"OnHit",enemy,new Weapon(1),null,false,false,false,false);
            near(herdStamina,before,"arrows and unblocked hits do not refund stamina");
            for(int i=0;i<2;i++)call(effect,"OnHit",enemy,new Weapon(1),null,false,false,false,true);
            double refund=rehearsal?0:baseAlteration==50?16:20;
            near(herdStamina,before+refund,"one scaled refund on block");
            clock+=11;effect.vars.put("_fireuntilelapsed",clock+5);
            call(effect,"OnHit",enemy,new Weapon(1),null,false,false,false,true);
            near(herdStamina,before+refund,"fire suppresses block refund");
            clock+=6;call(effect,"OnHit",enemy,new Weapon(1),null,false,false,false,true);
            near(herdStamina,before+2*refund,"block after recovery");
        }
        if(id==4){
            near(player.value("JumpingBonus"),1000+(rehearsal?0:baseAlteration==50?28:35),"scaled Rabbit jump");
            player.av.put("jumpingbonus",player.value("JumpingBonus")+12.0);
        }
        near(player.value(stat),1000+target*(baseAlteration==50?0.8:1.0),name+" tier four passive");
        check(clock>102.0 && lastTimer>0,name+" gradual entry and scheduled poll");
        check(player.spells.contains(new Power(0xA00+id)),name+" grants matching power");
        if(id<=3){
            run("cfl_BodymorphDescriptions","RefreshAll");
            String tip=descriptions.get(new Power(0xA00+id));
            check(tip!=null && tip.length()<=90 && key(tip).contains("aim")==!rehearsal,"power card follows usable targeting "+id);
        }
        if(rehearsal){
            near(num(storage.get("bodymorph.journal.duration")),30,name+" 30s trial");
            check(descriptions.get(new Power(id)).contains("Rehearsal (30s)"),name+" temporary tier not mistaken for real promotion");
            call(effect,"OnUpdate");
            run("cfl_BodymorphRuntime","RecordActivity",id,3.0);
            near(num(run("cfl_BodymorphRuntime","Activity",id)),0,name+" no practice progress");
            near(tier.value,0,name+" no persistent promotion");
        }
        Instance button=scripts.get("cfl_bodymorphsignatureeffect");
        button.vars.put("::formid_var",id);
        if(id==3 && !rehearsal){
            call(button,"OnEffectStart",player,player);
            check(!storage.containsKey("bodymorph.ready.3"),"empty stock doesn't spend cooldown");
            storage.put("bodymorph.reserves",2.0);
        }
        call(button,"OnEffectStart",player,player);
        call(button,"OnEffectStart",player,player);
        if(id!=3)check(castSpells.equals(List.of(0xA30+id)),name+" casts exactly one mastered buff");
        else near(num(storage.get("bodymorph.reserves")),rehearsal?0:1,"one dairy charge only on real cast");
        if(rehearsal)check(!storage.containsKey("bodymorph.ready."+id),"trial does not spend cooldown");
        else check(num(storage.get("bodymorph.ready."+id))>gameTime,name+" real cooldown");
        // Rebuild a missing owned spell on reload without resetting use or cooldown.
        String alias="cfl_BodymorphPlayerAlias";
        player.spells.remove(new Power(0xA00+id));
        run(alias,"OnPlayerLoadGame");
        run(alias,"OnUpdate");
        check(player.spells.contains(new Power(0xA00+id)),name+" missing signature restored on reload");
        if(id==4)check(ears!=null && ears.localId==0x808,"reload restores Rabbitform ears");
        call(button,"OnEffectStart",player,player);
        if(id==3) near(num(storage.get("bodymorph.reserves")),rehearsal?0:1,"reload preserves dairy cost");
        else check(castSpells.equals(List.of(0xA30+id)),name+" reload preserves activation limit");
        if(rehearsal)near(num(storage.get("bodymorph.journal.tried")),1,"reload preserves trial use");
        call(menu,"OnConfigInit");menu.props.put("currentpage","Field Tests");
        menu.vars.put("_selectedform",id%5+1);
        call(menu,"DrawFeaturePage","Field Tests");
        call(menu,"FeatureOptionSelect",menu.vars.get("_endtest"));
        check(dispelled.equals(rehearsal?List.of(0xA60+id):List.of()),name+" cancel targets only live rehearsal");
        int token=(int)num(call(ledger,"Token"));
        int notices=notifications.size();
        String powers="cfl_BodymorphPowers";
        run(powers,"CheckReady",player,id,token);
        check(notifications.size()==notices,"no premature ready notification");
        gameTime+=1;
        if(id==3){
            storage.put("bodymorph.reserves",0.9);
            run(powers,"CheckReady",player,id,token);
            check(notifications.size()==notices,"reserve required even off cooldown");
            storage.put("bodymorph.reserves",1.0);
        }
        run(powers,"CheckReady",player,id,token+1);
        check(notifications.size()==notices,"ignore stale poll");
        run(powers,"CheckReady",player,id,token);
        run(powers,"CheckReady",player,id,token);
        check(notifications.size()==notices+(rehearsal?0:1),"notify once for a ready power during normal play");
        storage.put("bodymorph.activity."+id,2.5);
        player.av.merge(key(stat),7.0,Double::sum);
        liveForm=false;
        call(effect,"OnEffectFinish",player,player);call(effect,"OnEffectFinish",player,player);
        check(notifications.stream().filter(n->n.contains(" ended. +2.5 practice.")).count()==(rehearsal?0:1),"one normal cast summary, no rehearsal summary");
        check(!storage.containsKey("bodymorph.notifyready"),"no pending alerts after fade");
        near(player.value(stat),1007,name+" preserves unrelated change");
        if(id==4)near(player.value("JumpingBonus"),1012,"jump preserves third party bonuses");
        check(eyes==baselineEyes && skin==0xB89375 && tailSlot==null && player.items.getOrDefault(fluffy,0)==0,name+" restores eyes, skin and inventory");
        near(player.scale,1,name+" restores scale");
        check(morphs.isEmpty() && player.hair.equals("OriginalHair"),name+" restores appearance");
        if(id==4)check(ears.localId==0x800 && headUpdates==3,"empty slot returns to no ears once");
        check(clock>104.0 && !bool(call(ledger,"Pending")) && !bool(call(ledger,"Writing")),name+" fade and journal completion");
        near(active.value,0,name+" releases lock");
        check(player.spells.isEmpty(),name+" removes only temporary power");
        if(id!=3)check(dispelled.contains(0xA30+id),name+" clears engine buff");
        if(id==5)near(num(run("cfl_BodymorphJourney","RestLeft")),rehearsal?0:60,"Troll cooldown state");
    }
    void migration() throws Exception {
        String opts="cfl_BodymorphOptions", powers="cfl_BodymorphPowers";
        run(opts,"Research",player,true);
        near(num(storage.get("bodymorph.graduate")),0,"cannot graduate early");
        int id=0;
        for(String name:List.of("doll","horse","cow","rabbit","troll")){
            ((Global)menu.property("cfl_"+name+"formmarktier")).value=4;
            storage.put("bodymorph.training."+(++id),3);
        }
        run(opts,"Research",player,false);
        near(globals.get(0x930).value,1,"old completed save unlocks graduation");
        run(opts,"Research",player,true);run(opts,"Research",player,true);
        near(num(storage.get("bodymorph.graduate")),1,"graduation idempotent");
        near(globals.get(0x930).value,0,"no replay dialogue");
        check(bool(call(menu,"ResetFormProgression",1)),"reset after graduation");
        near(num(storage.get("bodymorph.graduate")),0,"reset clears title");
        gameTime=2;active.value=200071;
        call(ledger,"Begin",player,2,71,420.0);
        run(powers,"EquipPower",player,2,1,71);
        check(player.spells.isEmpty(),"tier one has no power");
        run(powers,"EquipPower",player,2,2,71);run(powers,"Activate",player,2,ledger);
        check(castSpells.equals(List.of(0xA22)),"tier two normal strength");
        check(playback.getLast()==0x5F719,"second wind hoof cue");
        int played=playback.size();run(powers,"Activate",player,2,ledger);
        check(playback.size()==played,"cooldown stays silent");
        check(bool(call(ledger,"Recover")),"orphaned signature repaired");
        check(player.spells.isEmpty() && dispelled.contains(0xA22),"recovery removes buff and power");
        storage.put("bodymorph.adapt.2",1);storage.put("bodymorph.surges.2",1);
        run(opts,"Update",player,2,31.0,10.0);
        check(morphs.containsKey("musclelegs|bodymorph.instability"),"visual surge at low tier");
        run(opts,"Update",player,2,36.0,5.0);
        check(!morphs.containsKey("musclelegs|bodymorph.instability"),"surge clears next sample");
        run(opts,"RefreshTraces",player);
        check(morphs.containsKey("musclelegs|bodymorph.adaptation.2"),"independent adaptation");
        morphs.put("waist|racemenuappearanceslots.active",0.5);
        gameTime+=1.5;run(opts,"RefreshTraces",player);
        check(morphs.size()==1 && morphs.containsKey("waist|racemenuappearanceslots.active"),"decay preserves other mod");
        balance.put("steps",99);near(num(run(opts,"Budget",player)),6,"max work per transition");
        balance.put("cooldownminutes",-999.0);near(num(run(opts,"Number","cooldownminutes",15.0,8.0,45.0)),8,"bounded config");
    }
    void settings() throws Exception{
        String runtime="cfl_BodymorphRuntime", options="cfl_BodymorphOptions";
        run(runtime,"SetSetting",1,"Waist",0.45);
        run(runtime,"SetSetting",1,"At2.Waist",0.25);
        near(num(run(runtime,"RegionValue",1,2,"Waist")),0.25,"custom tier");
        near(num(run(runtime,"RegionValue",1,3,"Waist")),0.45,"inherit other tier");
        near(num(run(runtime,"RegionValue",2,2,"Waist")),1,"isolate form");
        run(runtime,"SavePreset",1);run(runtime,"ResetSettings",1);
        near(num(run(runtime,"RegionValue",1,2,"Waist")),1,"reset tier");
        check(bool(run(runtime,"LoadPreset",1)),"restore preset");
        near(num(run(runtime,"RegionValue",1,2,"Waist")),0.25,"round trip");
        run(runtime,"TierPreset",1,0,2);
        near(num(run(runtime,"RegionValue",1,2,"Waist")),0.45,"clear selected tier");
        preset.remove("bodymorph.settings.1.at2.waist");
        run(runtime,"LoadPreset",1);
        near(num(run(runtime,"RegionValue",1,2,"Waist")),0.45,"legacy preset fallback");
        storage.put("bodymorph.fatigue",1);storage.put("feral.fatigueuntil",clock+8);
        run(options,"Prepare",player,1,false);
        near(num(storage.get("bodymorph.journal.fatigued")),1,"honor Feral fatigue");
        near(num(storage.get("feral.fatigueuntil")),clock+8,"leave Feral timer alone");
        storage.put("feral.fatigueuntil",clock+300);
        run(options,"Prepare",player,1,false);
        near(num(storage.get("bodymorph.journal.fatigued")),0,"ignore stale uptime");
        liveForm=true;
        check(!str(call(menu,"RehearsalBlock",1)).isEmpty(),"do not rehearse on a live effect");
        liveForm=false;combat=true;
        check(!str(call(menu,"RehearsalBlock",1)).isEmpty(),"do not rehearse in combat");
        combat=false;active.value=10100022;
        check(!str(call(menu,"RehearsalBlock",1)).isEmpty(),"respect Feral reservation");
    }
    void preflight() throws Exception {
        String alias="cfl_BodymorphPlayerAlias",powers="cfl_BodymorphPowers";
        call(menu,"OnConfigInit");menu.props.put("currentpage","Field Tests");
        menu.vars.put("_selectedform",4);
        call(menu,"DrawFeaturePage","Field Tests");
        Object start=menu.vars.get("_testbutton");
        check(str(call(menu,"RehearsalBlock",4)).isEmpty(),"healthy rehearsal available");
        call(menu,"FeatureOptionSelect",start);
        call(menu,"FeatureOptionSelect",menu.vars.get("_endtest"));
        call(menu,"OnUpdate");
        check(castSpells.isEmpty()&&dispelled.isEmpty(),"queued cancellation dispels nothing");
        call(menu,"FeatureOptionSelect",start);
        run(alias,"OnPlayerLoadGame");call(menu,"OnUpdate");
        check(castSpells.isEmpty(),"saved request discarded on load");
        call(menu,"FeatureOptionSelect",start);
        run(alias,"OnUpdate");
        check(num(menu.vars.get("_queuedtest"))==4,"delayed load callback preserves fresh requests");
        player.av.put("health",90.0);
        call(menu,"OnUpdate");
        check(castSpells.isEmpty(),"lost health between menu and cast");
        check(str(call(menu,"RehearsalBlock",4)).contains("90"),"boundary explained");
        player.av.put("health",100.0);
        for(int record:new int[]{0xA64,0xA04,0xA34}){
            missingFormId=record;
            check(str(call(menu,"RehearsalBlock",4)).contains("Dollform.esp"),"missing record "+record);
        }
        missingFormId=-1;
        call(menu,"FeatureOptionSelect",start);combat=true;call(menu,"OnUpdate");combat=false;
        check(castSpells.isEmpty(),"combat started with test pending");
        active.value=400081;liveForm=true;
        call(ledger,"Begin",player,4,81,420.0);
        storage.put("bodymorph.journal.tier",4);
        active.value=400082;run(alias,"OnUpdate");
        check(player.spells.isEmpty(),"new token cannot reuse previous journal on reload");
        active.value=300081;run(alias,"OnUpdate");
        check(player.spells.isEmpty(),"different form cannot reuse journal on reload");
        active.value=400081;run(alias,"OnUpdate");
        check(player.spells.contains(new Power(0xA04)),"matching owner can recover power");
        missingFormId=0xA34;run(powers,"Activate",player,4,ledger);
        check(!storage.containsKey("bodymorph.ready.4"),"missing buff never spends cooldown");
        storage.put("bodymorph.journal.practice",1);
        run(powers,"Activate",player,4,ledger);
        check(num(storage.get("bodymorph.journal.tried"))==0,"missing buff never spends rehearsal");
        active.value=400082;call(menu,"EndRehearsal");
        check(dispelled.isEmpty(),"cancel ignores stale rehearsal owner");
    }
    void fadeHealth(int form,int tier,double hp,boolean recover) throws Exception {
        String rt="cfl_BodymorphRuntime";
        double bonus=form==5?250+tier*35:25+tier*15+(tier==4?40:0);
        player.maxHealth=100;
        player.av.put("health",100.0);
        active.value=form*100000+71;
        call(ledger,"Begin",player,form,71,420.0);
        call(ledger,"SetStat",player,71,"Health",form==5?250.0:25.0);
        call(ledger,"SetStat",player,71,"Health",bonus);
        near(player.maxHealth,100+bonus,"tier bonus built up");
        player.av.put("health",hp);
        run(rt,"ClearStat",player,70,"Health",bonus,true);
        near(player.value("health"),hp,"stale owner cannot heal or remove health");
        if(recover) {
            check(bool(call(ledger,"Recover")),"orphan recovery completes");
            check(!bool(call(ledger,"Recover")),"repeat recovery ignored");
        } else {
            call(ledger,"Ending",71);
            run(rt,"ClearStat",player,71,"Health",bonus,true);
            run(rt,"ClearStat",player,71,"Health",bonus,true);
        }
        check(!player.dead,"lethal transition for form "+form+" tier "+tier+" at "+hp+" HP");
        near(player.maxHealth,100,"no permanent health bonus");
        near(player.value("health"),Math.max(1,hp-bonus),"preserve surviving health");
        near(player.damageRestored,Math.max(0,1+bonus-hp),"only prevent lethal shortfall");
        near(num(storage.get("bodymorph.journal.stat.health")),0,"health ledger cleared");
    }
    void woundedTroll(boolean rehearsal) throws Exception {
        Instance effect=scripts.get(key(troll));
        for(var e:menu.props.entrySet())effect.vars.put("::"+e.getKey()+"_var",e.getValue());
        effect.vars.put("::cfl_trollformhaircolor_var","TrollHair");
        effect.vars.put("::practicecast_var",rehearsal);
        for(String k:List.of("Restrictions","FX"))run("cfl_BodymorphRuntime","SetSetting",5,k,0.0);
        player.maxHealth=100; player.av.put("health",100.0); liveForm=true;
        call(effect,"OnEffectStart",player,player);
        near(player.maxHealth,100+(rehearsal?390:250)*(baseAlteration==15?0.66:1.0),"Troll cast raises maximum");
        player.av.put("health",27.0); liveForm=false;
        call(effect,"OnEffectFinish",player,player);call(effect,"OnEffectFinish",player,player);
        check(!player.dead,"wounded Troll survived fade");
        near(player.maxHealth,100,"Troll max health restored once");
        near(player.value("health"),1,"wounded Troll retains 1 hp");
        check(!bool(call(ledger,"Pending"))&&active.value==0,"fade releases journal and lock");
    }
    void legacyHealth() throws Exception {
        player.maxHealth=350;player.av.put("health",23.0);
        run("cfl_BodymorphRuntime","ClearStat",player,0,"Health",250.0,false);
        check(!player.dead,"legacy fade survives");
        near(player.maxHealth,100,"legacy bonus removed");
        near(player.value("health"),1,"legacy fade leaves one hp");
        player.dead=true;player.damageRestored=0;player.maxHealth=350;player.av.put("health",0.0);
        run("cfl_BodymorphRuntime","ClearStat",player,0,"Health",250.0,false);
        near(player.damageRestored,0,"no resurrection");
        near(player.maxHealth,100,"dead actor still loses temporary bonus");
    }
    void woundedRabbit() throws Exception {
        active.value=400035;
        call(ledger,"Begin",player,4,35,420.0);
        for(double health:new double[]{1,9,10,10.5,30,83,90,93,500}){
            player.av.put("health",health);
            for(int tier=0;tier<=4;tier++){
                double cost=35+tier*12;
                call(ledger,"SetStat",player,35,"Health",-cost);
                near(player.value("health"),health-Math.min(cost,Math.max(health-10,0)),"wounded rabbit "+health+" tier "+tier);
            }
            player.av.merge("health",7.0,Double::sum);
            call(ledger,"SetStat",player,35,"Health",0.0);
            near(player.value("health"),health+7,"return only actual Rabbit penalty");
        }
        player.av.put("health",100.0);call(ledger,"SetStat",player,35,"Health",-35.0);
        player.av.put("health",4.0);call(ledger,"SetStat",player,35,"Health",-47.0);
        near(player.value("health"),4.0,"tier up after damage neither heals nor deducts");
        check(bool(call(ledger,"Recover")),"recover wounded rabbit");
        near(player.value("health"),39.0,"orphan recovery respects damage");
    }
    public static void main(String[] args) throws Exception {
        Path root=Path.of(args[0]);
        for(boolean rehearsal:List.of(false,true))new BodymorphPexTests(root).woundedTroll(rehearsal);
        new BodymorphPexTests(root).legacyHealth();
        for(int form:new int[]{5,3})for(int tier=0;tier<=4;tier++){
            double bonus=form==5?250+tier*35:25+tier*15+(tier==4?40:0);
            for(double hp:new double[]{0.5,1,23,bonus-1,bonus,bonus+0.5,bonus+1,bonus+34.28,bonus+100})
                for(boolean recover:List.of(false,true))new BodymorphPexTests(root).fadeHealth(form,tier,hp,recover);
        }
        new BodymorphPexTests(root).tests();
        new BodymorphPexTests(root).lessonFeedback();
        new BodymorphPexTests(root).journalReload();
        new BodymorphPexTests(root).edgeCases();
        new BodymorphPexTests(root).challenges();
        new BodymorphPexTests(root).clothing();
        new BodymorphPexTests(root).uniformAndMarks();
        new BodymorphPexTests(root).attraction();
        new BodymorphPexTests(root).migration();
        new BodymorphPexTests(root).settings();
        new BodymorphPexTests(root).notebookAndInterruption();
        new BodymorphPexTests(root).preflight();
        new BodymorphPexTests(root).woundedRabbit();
        new BodymorphPexTests(root).rabbitEars();
        for(int id:new int[]{1,4,5})new BodymorphPexTests(root).accessories(id);
        for(int coat=0;coat<4;coat++)new BodymorphPexTests(root).furLifecycle(coat);
        for(int coat=0;coat<4;coat++)new BodymorphPexTests(root).cowPackGear(coat);
        new BodymorphPexTests(root).milkCompletion();
        for(int id:new int[]{2,3})new BodymorphPexTests(root).animalGear(id);
        for(int id:new int[]{1,2,5})new BodymorphPexTests(root).visualTiers(id);
        for(int id:new int[]{2,5})for(boolean replacement:new boolean[]{false,true})new BodymorphPexTests(root).trollHands(id,replacement);
        new BodymorphPexTests(root).extras();
        new BodymorphPexTests(root).techniques();
        new BodymorphPexTests(root).pace();
        new BodymorphPexTests(root).flair();
        new BodymorphPexTests(root).alteration();
        for(boolean test:List.of(false,true)){
            var wounded=new BodymorphPexTests(root);wounded.baseAlteration=15;wounded.woundedTroll(test);
            for(int i=1;i<=5;i++){
                new BodymorphPexTests(root).lifecycle(i,test);
                var scaled=new BodymorphPexTests(root);scaled.baseAlteration=50;scaled.lifecycle(i,test);
            }
        }
        System.out.println("Passed "+checks+" compiled PEX assertions with mocked engine APIs.");
    }
}
