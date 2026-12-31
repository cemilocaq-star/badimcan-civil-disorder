"""The BADIMCAN language: sound system, lexicon, grammar and the authored conversations.

Sounds     p b t d k g m n v z s sh zh ch l r h y; vowels a e i o u. Stress falls on the
           first syllable of a word.
Order      verb, subject, object  ("vish mo brumo" = I see a car)
Tense      past adds -da to the verb; future puts va- in front of it
Plural     the last syllable is doubled      brumo -> brumomo
Very       the whole adjective is doubled    gomo -> gomo-gomo
Negation   "nu" before the verb
Questions  end with the particle "ko"
Possession "tapu li nanu" = grandmother's shoe

Lines below are written as glosses; compile() turns them into BADIMCAN. The glosses are
for developers only: the game never translates ordinary conversation.
"""
import re

LEXICON = {
    # people and pronouns (plural doubles, so we = mo+mo)
    "I": "mo", "you": "ta", "he": "ri", "we": "momo", "they": "riri", "this": "da", "that": "du",
    "friend": "zumo", "person": "gobo", "grandmother": "nanu", "uncle": "dayo", "child": "bibi",
    "neighbour": "komshu", "police": "zhanda", "seller": "pazar", "king": "shahu",
    # things
    "eggplant": "badim", "city": "vuzha", "dolma": "dolmo", "cucumber": "kivo", "tomato": "pomi",
    "onion": "sogu", "car": "brumo", "bus": "brumbrum", "sea": "sholu", "fish": "pishta", "roof": "tako",
    "night": "nozha", "day": "lumi", "rain": "tiptip", "moon": "lono", "shadow": "umbu", "house": "hoka",
    "money": "pingo", "shoe": "tapu", "hat": "pom", "dog": "wofo", "cat": "miru", "ball": "bolo",
    "market": "bazu", "tea": "chaa", "bread": "mumu", "pigeon": "kuku", "eye": "iki", "name": "numi",
    "game": "zigo", "cape": "flapa", "light": "luma", "tower": "tore", "wheel": "rondo", "music": "lala",
    "street": "rada", "lamp": "lampu", "sock": "choru", "phone": "drin", "beard": "barbu",
    "thing": "shey", "time": "vakt", "problem": "gorum", "ghost": "buu", "sun": "solu", "wind": "vuv",
    "face": "mufa", "foot": "pata", "door": "dura", "window": "lumka",
    # verbs
    "see": "vish", "eat": "nyam", "run": "zuzu", "say": "blab", "go": "ga", "come": "mi", "have": "ol",
    "want": "zha", "know": "shen", "fly": "fuf", "steal": "kap", "sleep": "nanna", "buy": "pik",
    "fall": "plop", "dance": "tani", "think": "hmu", "hide": "shup", "vanish": "puf", "give": "dom",
    "love": "amu", "swim": "bulbul", "jump": "hop", "laugh": "hihi", "drive": "vrum", "hear": "or",
    "be": "es", "look": "luk", "wait": "tuk", "sell": "vend", "sing": "lali", "wear": "wom",
    "talk": "gob", "ask": "kwe", "sit": "tush", "wake": "budi", "follow": "sek", "lose": "perdi", "find": "troba", "touch": "tok",
    # describing words
    "big": "gomo", "small": "pit", "good": "yum", "bad": "bleh", "crazy": "zizi", "old": "vek",
    "new": "frish", "red": "rud", "purple": "vio", "true": "tak", "fast": "zip", "slow": "mol",
    "dark": "mur", "quiet": "psha", "loud": "bum", "yellow": "gil", "strange": "kurm", "hot": "chili",
    "wet": "plosh", "tall": "longo", "happy": "yaya", "angry": "grr", "hungry": "nyanya", "real": "verak",
    # little words
    "hello": "bodosh", "bye": "pimpa", "yes": "ya", "no": "nok", "not": "nu", "and": "e", "but": "am",
    "on": "po", "in": "na", "of": "li", "with": "ku", "to": "ve", "from": "ot", "under": "nizh",
    "what": "kwa", "who": "kim", "where": "onde", "why": "porke", "how": "kelu", "again": "yeni",
    "maybe": "belki", "never": "nikad", "always": "hamma", "today": "bugu", "yesterday": "dunu",
    "tomorrow": "sabu", "now": "indi", "all": "hep", "only": "tek", "more": "mas", "also": "osh", "so": "tam",
    "one": "pa", "two": "bi", "three": "zo", "seven": "heft", "million": "milomilo",
    # exclamations
    "ay": "ay-ay-ay", "oho": "oho", "ops": "ops", "wow": "vaa", "hey": "heyo", "ugh": "tfu",
    "brr": "brrr", "shh": "pshh", "ha": "hahaha", "heh": "hihihi", "hmm": "hmm", "eee": "eee",
    "hop": "hopla",
}
NAMES = {"Naytjam", "Zizi", "Pomo", "Gugu"}
VOWELS = "aeiou"


def last_syllable(word: str) -> str:
    m = re.search(r"(sh|zh|ch|[bdfghjklmnprstvwyz])?[aeiou]+[^aeiou]*$", word)
    return m.group(0) if m else word


def word(token: str) -> str:
    lemma, *marks = token.split("+")
    if lemma in NAMES:
        return lemma
    out = LEXICON[lemma]
    for mark in marks:
        if mark == "past":
            out += "da"
        elif mark == "fut":
            out = "va" + out
        elif mark == "pl":
            out += last_syllable(out)
        elif mark == "very":
            out = out + "-" + out
        else:
            raise ValueError(mark)
    return out


def compile_line(gloss: str) -> str:
    """'see+past I shadow on roof !' -> 'Vishda mo umbu po tako!'"""
    out = ""
    start = True
    for token in gloss.split():
        if token in {",", ".", "!", "?", "…"}:
            if token == "?":
                out += " ko"
            out += token
            start = token != ","
            continue
        w = word(token)
        if start:
            w = w[0].upper() + w[1:]
        out += (" " if out else "") + w
        start = False
    return out


def phonemes(text: str) -> str:
    """BADIMCAN spelling to IPA for the speech synthesiser."""
    out = []
    for chunk in re.findall(r"[A-Za-z]+|[^A-Za-z]+", text):
        if not chunk[0].isalpha():
            out.append(chunk.replace("-", " "))
            continue
        w = chunk.lower()
        ipa = w.replace("sh", "ʃ").replace("zh", "ʒ").replace("ch", "ʧ")
        ipa = ipa.replace("y", "j").replace("r", "ɾ").replace("e", "ɛ")
        first = next((i for i, c in enumerate(ipa) if c in "aɛiou"), None)
        if first is not None and len(ipa) > 1:
            ipa = ipa[:first] + "ˈ" + ipa[first:]
        out.append(ipa.replace("g", "\u0261"))  # the model wants the IPA letter
    return "".join(out)


# ------------------------------------------------------------------ conversations
# Each turn: (speaker, gloss, mood, gesture).  Moods change how it is said; gestures
# drive the body. places: any, square, beach, oldtown, downtown, market, industry, park.
# when: any, day, night, rain.
C = []


def conv(cid, places, when, *turns, nightjam=False):
    C.append({"id": cid, "places": places, "when": when, "turns": turns, "nightjam": nightjam})


# greetings and small talk
conv("greet1", ["any"], "any",
     (0, "hello , friend !", "happy", "wave"), (1, "hello hello ! how you ?", "ask", "wave"),
     (0, "good good . only eat+past I three million dolma .", "calm", "shrug"),
     (1, "wow ! small day .", "surprised", "surprise"))
conv("greet2", ["any"], "day",
     (0, "oho ! you again !", "surprised", "point"), (1, "yes , I again . always I .", "calm", "shrug"),
     (0, "yesterday also see+past I you .", "calm", "think"),
     (1, "no ! that be+past neighbour of I .", "angry", "no"),
     (0, "but neighbour of you wear+past face of you !", "ask", "point"))
conv("greet3", ["any"], "any",
     (0, "hey ! where go you ?", "ask", "wave"), (1, "go I to market .", "calm", "point"),
     (0, "market on that street .", "calm", "point"),
     (1, "know I . so go I on this street .", "happy", "shrug"), (0, "ay …", "tired", "facepalm"))
# absurd arguments
conv("arg_cucumber", ["any"], "any",
     (0, "cucumber be fish !", "angry", "point"), (1, "no ! not be cucumber fish !", "angry", "no"),
     (0, "swim cucumber in sea . so cucumber be fish .", "calm", "shrug"),
     (1, "swim you in sea . be you fish ?", "ask", "think"), (0, "hmm . swim .", "quiet", "think"))
conv("arg_shoe", ["any"], "any",
     (0, "shoe old of I be on foot new !", "angry", "point"),
     (1, "so shoe new be on foot old .", "calm", "shrug"),
     (0, "no ! shoe new be on dog .", "angry", "no"), (1, "good dog .", "quiet", "nod"))
conv("arg_sun", ["any"], "day",
     (0, "sun be new today .", "happy", "point"), (1, "no . this be sun of yesterday .", "calm", "no"),
     (0, "look ! more yellow !", "angry", "point"),
     (1, "yesterday sell+past seller old sun . today sell he old sun again .", "calm", "think"),
     (0, "police ! police !", "angry", "surprise"))
conv("arg_tower", ["downtown", "square"], "any",
     (0, "that tower be tall+very .", "surprised", "point"), (1, "no . you be small+very .", "calm", "shrug"),
     (0, "ugh !", "angry", "no"), (1, "ha ! small+very !", "laugh", "laugh"),
     (0, "be I tall in night .", "quiet", "think"))
conv("arg_dolma", ["any"], "any",
     (0, "dolma of grandmother of I be good+very !", "happy", "nod"),
     (1, "no ! dolma of grandmother of I be good+very more !", "angry", "point"),
     (0, "not know grandmother of you dolma !", "angry", "no"),
     (1, "shh … grandmother hear all .", "whisper", "look"),
     (0, "dolma of grandmother of you be good .", "whisper", "nod"), (1, "so … good .", "quiet", "nod"))
conv("arg_wheel", ["park", "square"], "any",
     (0, "wheel big go to sea .", "calm", "point"), (1, "no . go wheel big only to wheel .", "calm", "no"),
     (0, "but never ask+past you wheel !", "angry", "point"),
     (1, "hmm . wheel , where want you go ?", "ask", "think"), (0, "say he sea !", "surprised", "surprise"))
conv("arg_hat", ["any"], "any",
     (0, "give hat of I !", "angry", "point"), (1, "what hat ?", "ask", "shrug"),
     (0, "hat on you !", "angry", "point"), (1, "not be this hat . be this house of pigeon .", "calm", "no"),
     (0, "hello , pigeon .", "quiet", "wave"))
# ridiculous stories
conv("story_fish", ["beach"], "any",
     (0, "yesterday find+past I fish big+very in sea !", "happy", "surprise"),
     (1, "how big ?", "ask", "think"), (0, "wear+past fish hat . drive+past fish car .", "happy", "point"),
     (1, "oho ! and police ?", "surprised", "surprise"), (0, "fish be+past police .", "quiet", "nod"))
conv("story_sock", ["any"], "any",
     (0, "lose+past I sock .", "sad", "shrug"), (1, "one sock ?", "ask", "think"),
     (0, "one . now have I three .", "calm", "point"), (1, "wow . have+past sock child+pl .", "surprised", "surprise"),
     (0, "yes . child+pl of sock be hungry+very .", "quiet", "nod"))
conv("story_bus", ["square", "downtown", "oldtown"], "any",
     (0, "wait+past I bus seven day+pl .", "tired", "look"), (1, "and ?", "ask", "shrug"),
     (0, "come+past bus . but not have bus door .", "angry", "no"),
     (1, "so jump+past you in window ?", "ask", "point"),
     (0, "no . jump+past bus in window of I .", "calm", "shrug"), (1, "ha ha !", "laugh", "laugh"))
conv("story_king", ["oldtown", "any"], "any",
     (0, "uncle of I be+past king .", "calm", "nod"), (1, "king of what ?", "ask", "think"),
     (0, "king of pigeon+pl .", "happy", "point"), (1, "and where uncle now ?", "ask", "shrug"),
     (0, "on roof . say he hmm hmm .", "quiet", "look"), (1, "good king .", "quiet", "nod"))
conv("story_tomato", ["market"], "any",
     (0, "talk tomato of I !", "surprised", "surprise"), (1, "what say tomato ?", "ask", "think"),
     (0, "say tomato , not eat I !", "whisper", "look"), (1, "and you ?", "ask", "shrug"),
     (0, "eat+past I . talk tomato more . in I .", "calm", "shrug"))
conv("story_moon", ["any"], "night",
     (0, "look moon . yesterday touch+past I moon .", "quiet", "point"), (1, "how ?", "ask", "think"),
     (0, "jump+past I from roof of house of grandmother .", "happy", "surprise"),
     (1, "and fall+past you ?", "ask", "shrug"), (0, "yes . not follow moon I . bad moon .", "sad", "no"))
conv("story_wind", ["beach", "square"], "any",
     (0, "steal+past wind beard of I !", "angry", "surprise"), (1, "never have+past you beard .", "calm", "no"),
     (0, "so know I ! steal+past wind beard .", "angry", "point"), (1, "hmm . wind strange+very .", "quiet", "think"))
# misunderstandings
conv("mis_tea", ["oldtown", "market"], "any",
     (0, "want you tea ?", "ask", "point"), (1, "yes . be I three .", "happy", "nod"),
     (0, "no no . tea ! tea !", "angry", "no"), (1, "oho . dance I !", "laugh", "dance"),
     (0, "ay … give he tea .", "tired", "facepalm"))
conv("mis_phone", ["downtown", "square"], "any",
     (0, "sing phone of you .", "calm", "point"), (1, "not be phone . be shoe .", "calm", "no"),
     (0, "so hello , shoe ?", "ask", "think"), (1, "shh ! sleep shoe .", "whisper", "look"),
     (0, "bye , shoe …", "whisper", "wave"))
conv("mis_name", ["any"], "any",
     (0, "what name of you ?", "ask", "point"), (1, "Zizi .", "calm", "nod"),
     (0, "no , not crazy . what name ?", "calm", "no"), (1, "Zizi ! Zizi !", "angry", "no"),
     (0, "yes … crazy+very .", "quiet", "think"))
conv("mis_left", ["any"], "any",
     (0, "where market ?", "ask", "shrug"), (1, "go from house , from tower , from sea .", "calm", "point"),
     (0, "and ?", "ask", "shrug"), (1, "ask person new .", "calm", "shrug"))
conv("mis_fly", ["any"], "any",
     (0, "fly you ?", "ask", "point"), (1, "yes , only one time .", "calm", "nod"),
     (0, "what day ?", "ask", "think"), (1, "day of ball big . fall .", "sad", "shrug"))
# city events
conv("city_wheel", ["park", "square"], "any",
     (0, "see you wheel big ? go fast today !", "surprised", "point"),
     (1, "yes . sit seller old on wheel from yesterday .", "calm", "nod"),
     (0, "want he fall ?", "ask", "think"),
     (1, "no . say he , city be small+very from roof .", "happy", "shrug"))
conv("city_oil", ["industry"], "any",
     (0, "go that thing tall , go small , go tall .", "calm", "point"), (1, "be he hungry ?", "ask", "think"),
     (0, "yes . give he bread .", "happy", "nod"), (1, "not want he bread . want he dolma .", "calm", "no"))
conv("city_cars", ["downtown", "square", "any"], "day",
     (0, "drive car+pl fast+very !", "angry", "point"), (1, "yesterday eat+past car sock of I .", "sad", "shrug"),
     (0, "eat car sock ? strange .", "ask", "think"),
     (1, "city strange . we strange . sock strange .", "tired", "shrug"))
conv("city_police", ["any"], "any",
     (0, "look police hat .", "whisper", "look"), (1, "not I .", "whisper", "no"),
     (0, "wear you three hat !", "angry", "point"), (1, "be they money of pigeon .", "calm", "shrug"))
conv("city_bazaar", ["market", "square"], "day",
     (0, "bread in market be one million money today !", "angry", "surprise"),
     (1, "yesterday be+past two .", "calm", "shrug"), (0, "two million ?", "ask", "think"),
     (1, "no . two bread .", "calm", "no"), (0, "ay ay ay !", "tired", "facepalm"))
# exaggerations
conv("brag_run", ["any"], "any",
     (0, "run I fast+very . fast from wind !", "happy", "nod"), (1, "yes ?", "ask", "think"),
     (0, "run+past I , and lose+past I shadow of I .", "happy", "point"),
     (1, "shadow of you on street .", "calm", "point"), (0, "that shadow new .", "quiet", "shrug"))
conv("brag_dance", ["square", "park"], "any",
     (0, "look ! dance I .", "happy", "dance"), (1, "not be this dance . be this problem .", "calm", "no"),
     (0, "be dance of king !", "angry", "dance"), (1, "sleep+past king .", "calm", "shrug"),
     (0, "ha ! so good dance !", "laugh", "laugh"))
conv("brag_money", ["downtown", "market"], "any",
     (0, "have I million million money .", "happy", "nod"), (1, "give I one .", "ask", "point"),
     (0, "sleep money in house . shh .", "whisper", "look"), (1, "say money hello !", "angry", "point"),
     (0, "never ! money angry in day .", "quiet", "no"))
conv("brag_swim", ["beach"], "day",
     (0, "swim+past I to city new again .", "happy", "point"), (1, "be you wet ?", "ask", "think"),
     (0, "no . swim I fast+very . not touch sea I .", "happy", "shrug"), (1, "ha ha ha .", "laugh", "laugh"))
# Nightjam gossip
conv("jam_saw", ["any"], "night",
     (0, "see+past I he …", "whisper", "look"), (1, "who ?", "ask", "shrug"),
     (0, "Naytjam . on roof . fly cape of he .", "whisper", "point"),
     (1, "no . not be Naytjam real .", "calm", "no"), (0, "be eye+pl of he light !", "angry", "surprise"),
     (1, "be that lamp .", "calm", "shrug"), (0, "not wear lamp cape !", "angry", "no"), nightjam=True)
conv("jam_deny", ["any"], "any",
     (0, "say friend of I , come Naytjam in night .", "calm", "think"),
     (1, "eat friend of you what ?", "ask", "shrug"), (0, "say he true .", "calm", "nod"),
     (1, "be Naytjam shadow of pigeon big . only this .", "calm", "no"),
     (0, "not say pigeon big hello .", "quiet", "shrug"), nightjam=True)
conv("jam_game", ["any"], "night",
     (0, "say Naytjam , be we in game .", "whisper", "look"), (1, "what game ?", "ask", "think"),
     (0, "see person we . now .", "whisper", "look"), (1, "hmm …", "quiet", "look"),
     (1, "hello ?", "ask", "wave"), nightjam=True)
conv("jam_vanish", ["downtown", "oldtown"], "night",
     (0, "be Naytjam under lamp . now be lamp dark . now not be he .", "whisper", "point"),
     (1, "lamp bad .", "calm", "shrug"), (0, "lamp good . vanish+past he !", "angry", "surprise"),
     (1, "so sleep he . sleep all person .", "tired", "shrug"),
     (0, "never sleep Naytjam .", "whisper", "no"), nightjam=True)
conv("jam_sign", ["any"], "any",
     (0, "see you thing strange on house ?", "ask", "point"), (1, "be that dolma .", "calm", "shrug"),
     (0, "not have dolma eye+pl .", "calm", "no"), (1, "have dolma of grandmother of I eye+pl .", "quiet", "nod"),
     (0, "ay …", "tired", "facepalm"), nightjam=True)
conv("jam_fan", ["any"], "night",
     (0, "want I , give Naytjam cape !", "happy", "surprise"), (1, "why ?", "ask", "shrug"),
     (0, "so also fly I from tower .", "happy", "point"), (1, "not fly you . fall you .", "calm", "no"),
     (0, "fall with cape be good+very .", "happy", "nod"), nightjam=True)
# rain and night
conv("rain1", ["any"], "rain",
     (0, "rain ! rain !", "surprised", "surprise"), (1, "good rain . we be big .", "happy", "nod"),
     (0, "not want I be big+very !", "angry", "no"), (1, "now say rain yes .", "laugh", "laugh"))
conv("rain2", ["any"], "rain",
     (0, "brr ! swim shoe of I .", "tired", "shrug"), (1, "good . love shoe sea .", "calm", "nod"),
     (0, "not know shoe swim !", "angry", "no"), (1, "so hop on roof .", "calm", "point"))
conv("night1", ["any"], "night",
     (0, "night quiet+very .", "quiet", "look"), (1, "yes … hear you this ?", "whisper", "look"),
     (0, "what ?", "ask", "think"), (1, "be I hungry .", "calm", "shrug"), (0, "ugh !", "angry", "facepalm"))
conv("night2", ["any"], "night",
     (0, "why not sleep you ?", "ask", "shrug"),
     (1, "sleep house of I now . not want I wake he .", "calm", "no"), (0, "good person you .", "happy", "nod"))

# single lines: reactions to the world
REACTIONS = {
    "bump": ["ay ! hop !", "hey ! look !", "ops … bye .", "crazy you ?", "oho ! friend big !", "not touch !"],
    "hit": ["ay ay ay !", "car ! car bad !", "fly I … fall .", "police !"],
    "greet": ["hello !", "hello , friend !", "oho , hello .", "hey !"],
    "watched": ["what look you ?", "have I dolma on face ?", "why follow you I ?", "shh . not be I ."],
    "rain": ["rain !", "brr ! wet !", "rain … rain …"],
    "cut": ["wait …", "eee …", "hmm ? what ?"],
}
