--!strict
-- Besoins : révision de la faim du jeu. La nourriture, les gestes, la nutrition (malbouffe, protéines, poids) et les
-- magasins restent ceux du jeu ; ce script ajoute seulement :
--   * un niveau de faim par personnage, qui baisse avec le temps de jeu et remonte quand on mange un aliment du jeu ;
--   * sa barre, dessinée sous les trois du jeu, seulement pendant que la roue est ouverte ;
--   * des effets progressifs sur la récupération de santé et sur l'endurance. La faim ne tue jamais.
-- L'ancien multiplicateur (attributs 9 et 10) est retiré : ces valeurs restent à 50, il n'avait aucun effet.
-- Emplacement du personnage (0x0CDE8ACB5D22736D) repris de No Hunger (viper-mods/mod-no-hunger, GPL-3.0).
-- Codes des aliments : données du jeu, relevées dans les listes de Kerosene et de ViceNet.
-- Script VISE (Luau). GPL-3.0-or-later.

-- ---------------------------------------------------------------------------------------------
-- Réglages
-- ---------------------------------------------------------------------------------------------
local DUREE_TOTALE = 120 * 60 -- secondes de jeu pour passer de 100 à 0 (25 % à 1 h 30)
local SEUIL_BAS = 25          -- la santé ne remonte plus, l'endurance se recharge lentement
local ENDURANCE_RECHARGE = 0.5
local ENDURANCE_DEPENSE = 1.5 -- à 0 % seulement
-- Étapes du geste données par le jeu (relevées au journal le 24/12). La barre ne monte que sur une bouchée.
local BOUCHEES: { [number]: number } = { -- part de l'aliment
    [0xEB7F58BA] = 1 / 3, [0xFD2CFC15] = 1 / 3, [0xB041623F] = 1 / 3, -- sandwich
    [0x9CF9D8F2] = 1 / 4, [0xE3220470] = 1 / 4, [0xD5B4E996] = 1 / 4, [0xC7A74D7B] = 1 / 4, -- chips
    [0xAA60221A] = 1 / 3, [0xEBEF2A0A] = 1 / 3, [0x41DED5EC] = 1 / 3, -- barre (protéinée, chocolatée)
    [0x38C96AFF] = 1 / 2, [0x6A386012] = 1 / 2, -- hot-dog
    [0xCA0709CC] = 1 / 2, [0xB6E685F2] = 1 / 2, -- croissant (film du 25/12)
    [0x17B188B6] = 1 / 3, [0xC50B23F7] = 1 / 3, [0x01A6296C] = 1 / 3, -- fruit
}
-- Aliment seulement sorti ou tenu : si le geste s'arrête là, il a été rangé et seules les bouchées comptent.
local EN_MAIN: { [number]: boolean } = {
    [0xE3BF6C8A] = true, [0xDB11CD61] = true, [0x60F2C42D] = true, [0x413BA982] = true,
    [0xB3BE1DD7] = true, [0xE165D627] = true, -- barre, hot-dog
    [0x7DACC751] = true, -- fruit
    [0xC6C22FAF] = true, [0x4B77B945] = true, [0xB4696083] = true, -- croissant
}
local DUREE_BOUCHEE = 2      -- secondes
-- Touche maintenue : le jeu garde la même étape jusqu'à ce que l'aliment soit fini (sandwich 6,6 s, pomme 6,7 s).
local BOUCHEE_LONGUE, DUREE_ENTIER = 3.5, 6
local GESTE_MIN = 1.5         -- secondes : un geste plus court n'est pas un repas

-- Ce que rend chaque aliment, sur 100 : codes du jeu (un même produit en a plusieurs), rangés par apport.
-- Repas 50 à 70 ; protéines, céréales 25 à 35 ; encas et malbouffe 10 à 20 ; boissons 2 à 5 ; alcool : rien.
local PAR_APPORT: { [number]: string } = {
    [70] = [[0337F9EA 15DA2829 3FF4FB72 417EC42C 44314837 4C52060A 4F7F8C5B 56A43A69 7FA287CA 877CE24C 883DF666 C46DA14F
        D3983B19 EE1EEA37 F1E20B0F FF2E2530]],
    [60] = [[084E4017 25D8B70B 58DD77E8 5CFD3336 5FCB92CD 826BE95A FC4A19D5]],
    [55] = [[2DFCB1B9 34C3CBFA 4470E54F 6C83D70D 725F9AC8 903C0738 D6C1E1F1]],
    [50] = [[092F4A6C 0B0A7803 0FBFDE55 1282E3DB 152A5231 186F2C52 2E68FCC6 36E0394F 45EADEEE 4CDDC18F 5335525D 548EBF93
        5671B699 5EC06554 631CC8B4 75207F7A 79F84220 830B1D68 92D8F570 9D3B8A1D 9F8148BA A0A290F7 A2DD9CF2 A5692751
        A6222DC2 AF99A4B8 B34B51F9 B63B38F6 B91C1A16 BCC97AB7 BDCF6458 BE016FFA C8C5B969 CC307E0F CE64984F D14F014F
        DFD0351D E1AD7349 ED92E987 F0218820 F0B0863F F7A4B231 F7FFC993]],
    [40] = [[647B882C 9323DAC4 D51DD931 EF98FD0E]],
    [35] = [[14EB6F31 2BEDA44A 342C6FB4 43DB61F5 5291DF9F 52E466E7 559C7B9F 58C85228 65428BA3 6D7F58CB 830AD3DE 835296DD
        903BEE40 918F1678 A48FAACF BF5AF20F C592A013 E05B994B E3993CA6 EF59988D FB46C2FD]],
    [30] = [[11F8BFBF 2AFED10F 36E74621 8C89F165]],
    [25] = [[27D2F782 42FBAF03 71000841 71368DCF 9ACF60DC A0F63CEA]],
    [20] = [[0547EBB7 05D43B8B 14F100E4 24E8FFC5 258B0101 38D67A2E 4451671C 55BACA9F 69215D58 6DCAEA85 6E1ABAAE 85921911
        917931E1 A0551F2C B438459D B6332257 BF11C481 C0A2E2AB DF981C54 F309C73B]],
    [15] = [[1BFBEE46 1E9FA0BA 30C97AC1 31937DF3 32A80A8C 3E18C39A 41E8B397 4406FED0 49833B94 4AB92FEC 4B1BFEE2 52E1F510
        590FF684 5AA9DDE1 5CB22C9C 6400F08F 66BBE465 6B36D3C5 703BDA1B 716FEA13 810F012B 9898EB23 AB867DF1 B4EE1FBB
        B6422E07 B8399391 C2AF49A0 CCB4EFEE D1AF50E3 E4679774 EA94B33A F3B3957B F488EA4B F7680B7A]],
    [10] = [[016F1802 16ECE883 1BAC8C01 220E03B2 24EF3D35 2A8F6B6F 2ED6EE90 306775F6 4B9A56CA 5A07F3A5 5E920DC3 63D38F18
        653EE8F7 6A96BD85 6D98A2A2 7728F791 891444F2 9EA4C770 B6D72077 BE8F2345 BF4FD752 F4FB87A5 FE4D1730]],
    [5] = [[01FE50F5 064B74FA 0DB663CA 0DEA8480 0ED3CE50 115FBD3A 13E4A4A1 140FB29A 166EC762 19915FA3 1A5650DC 1AF48C70
        1DB7DCA8 1E481A7A 27438502 2836B918 292B28DD 2A9057EE 2C19F463 2CD2D99F 342A3550 37CB8A11 37E10BF1 3A795D9D
        3EFBB9FC 3F9C09B6 40E3C482 464A9E5E 4990FB84 49BDAFAA 4DE05583 4E00D208 547DC52A 5A0A8A9B 6212154E 65136655
        65F8D66F 6897989F 74D97430 74E110A7 75801783 776EC55F 7D78B996 801C928C 84C1307F 84E16624 84E37E58 85B861F2
        8B9002AC 8C80E5FC 8CD6ECFA 8D5A713A 91FF8CA8 92603F35 93F6104D 96FB4B5B 98981D83 994BD97C 99534D1F 9A73D0F5
        9AD1C50D 9F5B62D9 A358F334 A6056683 A94423B1 AA685F49 AA9A3D95 B1162090 B85AD916 BC449001 BD6D5385 C16EC68A
        C3B52E66 C56E5B95 C793DFAE C93A2EE0 CD2C02F4 CEABBA1B D52E7E79 D56562A8 DCA20F76 DD932259 E23C6012 E67473E4
        EA3D1BF4 F1141769]],
    [3] = [[001C44E7 05D934AD 08C43C79 115CF094 17169BF3 18D42EA8 40532CB8 422829A1 50DA89D7 68B51293 6B4582D8 93E4D941
        976D3D8E 980A7E5E AE2A825C B722805D E77E6A8C E92E30F3 EB2F2D22 EC34DD35 F40AE860 F6F998E4 F76D968C]],
    [2] = [[54A26FAD 5D349346 69BC5388 80FCF4FA B71C4296]],
}
local ALIMENTS: { [number]: number } = {}
for apport, codes in PAR_APPORT do
    for c in string.gmatch(codes, "%x+") do ALIMENTS[tonumber(c, 16) :: number] = apport end
end

local EMPLACEMENT_PERSO = "0x0CDE8ACB5D22736D"
local CLE = "faim"

local function log(m: string) vise.log("besoins: " .. m) end
if not vise.native.available() then return end
local function appel(n: string, s: string, ...: any): (boolean, ...any) return pcall(vise.native.call, n, s, ...) end
local function dit(n: string, ped: string): boolean
    local ok, v = appel(n, "h->b", ped)
    return ok and v == true
end

local function joueur(): (number?, string?)
    local oki, idx = appel("PLAYER::GET_PLAYER_INDEX", "->i32")
    local okp, ped = appel("PLAYER::PLAYER_PED_ID", "->h")
    if not oki or not okp or type(idx) ~= "number" or type(ped) ~= "string" then return nil, nil end
    return idx, ped
end

local function emplacement(idx: number): number?
    local okc, perso = appel("PLAYER::_GET_PLAYER_CHARACTER_HASH", "i32->u32", idx)
    if not okc or type(perso) ~= "number" or perso == 0 then return nil end
    local oke, e = appel(EMPLACEMENT_PERSO, "u32->i32", perso)
    return if oke and type(e) == "number" and e >= 0 then e else nil
end

-- ---------------------------------------------------------------------------------------------
-- Niveaux, gardés entre deux parties : "emplacement=niveau;..."
-- ---------------------------------------------------------------------------------------------
local niveaux: { [number]: number } = {}
local actuel: number? = nil -- emplacement du personnage joué

local function charger()
    local ok, s = pcall(vise.storage.get, CLE)
    if not ok or type(s) ~= "string" then return end
    for e, v in string.gmatch(s, "(%d+)=([%d%.]+)") do
        local ne, nv = tonumber(e), tonumber(v)
        if ne ~= nil and nv ~= nil then niveaux[ne] = math.clamp(nv, 0, 100) end
    end
end

local function garder()
    local t: { string } = {}
    for e, v in niveaux do table.insert(t, string.format("%d=%.2f", e, v)) end
    local ok, err = pcall(vise.storage.set, CLE, table.concat(t, ";"))
    if not ok then log("niveau non enregistré : " .. tostring(err)) end
end

-- ---------------------------------------------------------------------------------------------
-- Barre
-- ---------------------------------------------------------------------------------------------
local Draw = require("ui_kit_draw")
-- Relevé image par image sur le film du 25/12 : fondu de 0,12 s.
local FONDU = 0.12            -- secondes
-- Mesures prises sur une capture 1920 x 1080 : haut de la première barre, seule ou sous la santé, et écart.
local HAUT, ECART = 28, 30
local PLACE = HAUT + 3 * ECART -- la roue montre toujours les trois barres du jeu : la nôtre vient dessous, sans jamais bouger
local COULEUR, COULEUR_BORD = { 246, 190, 112 }, { 182, 143, 92 } -- abricot, aussi doux que le rose et le turquoise
local FOND, FOND_BORD = { 126, 98, 66 }, { 98, 78, 59 }
local COULEUR_ICONE = { 252, 196, 118 }
-- L'icône des restaurants sur la carte, dans le même paquet du jeu que le cœur et l'éclair des barres.
local ICONE, TAILLE_ICONE = "faim_restaurant", 20 -- 14 px dessinés ; le cœur en fait 12, l'éclair 16
Draw.GAME_PICTURES[ICONE] = { set = "0x6D1CC0F2D54799BB", texture = "blip_store_food", w = 64, h = 64 }
local CADRE, DISQUE = { 32, 32, 44 }, { 58, 58, 58 }

-- État des barres du jeu, 1.0.2.1, lecture seule : octets « affichée », vus en jeu le 25/12.
local BARRES, SIGNE_1, SIGNE_2 = 0x1474DFAC0, 0x1461C25E0, 0x1461CB9B0
local CAMERAS = { 0x1498C14B0, 0x1498C14B8, 0x1498C14C0 } -- cinématiques (même lecture que DriveHUD)
local PAUSE = "0x720E1FEEB8C2F549"

local function lire64(a: number): number
    local b = if a >= 0x10000 and a < 0x7FFFFFFFF000 then vise.memory.read(a, 8) else nil
    return if b then buffer.readu32(b, 0) + buffer.readu32(b, 4) * 4294967296 else 0
end
local lisible: boolean? = nil
-- Les barres du jeu sont-elles bien là où on les attend ? Sinon, on ne dessine rien plutôt que de passer par-dessus.
local function barres_du_jeu(): boolean
    local bon = lire64(BARRES) == SIGNE_1 and lire64(BARRES + 8) == SIGNE_2
    if bon ~= lisible then
        lisible = bon
        log(if bon then "barres du jeu lues" else "barres du jeu introuvables : la faim ne s'affiche pas")
    end
    return bon
end

local function cinematique(): boolean
    for _, c in CAMERAS do
        local d = lire64(c)
        local e = if d >= 0x10000 and d < 0x7FFFFFFFF000 then vise.memory.read(d + 600, 8) else nil
        if e and buffer.readu8(e, 6) == 0 and buffer.readu32(e, 0) ~= 3 then return true end
    end
    return false
end
local function ecran_pris(): boolean
    local ok, n = appel(PAUSE, "->i32")
    if ok and type(n) == "number" and n > 0 then return true end
    local _, ped = joueur() -- sous l'eau, la place revient à la barre de souffle du jeu
    if ped ~= nil and dit("PED::IS_PED_SWIMMING_UNDER_WATER", ped) then return true end
    local ok2, noir = appel("CAMERA::IS_SCREEN_FADED_OUT", "->b")
    return (ok2 and noir == true) or cinematique()
end

-- Plaqué, empoigné, arrêté ou menotté : le jeu montre sa propre jauge au même endroit.
-- La nôtre s'efface avec son fondu, et ne revient qu'un instant après la fin.
local MAITRISE = { "PED::GET_PED_IS_BEING_GRAPPLED", "TASK::IS_PED_BEING_ARRESTED", "TASK::IS_PED_CUFFED" }
local APRES_MAITRISE = 1.0 -- secondes
local t_libre, signes_avant = math.huge, ""
local function maitrise(dt: number): boolean
    local _, ped = joueur()
    local signes = ""
    if ped ~= nil then
        for _, n in MAITRISE do
            if dit(n, ped) then signes ..= " " .. n end
        end
        local ok, v = appel("PLAYER::IS_PLAYER_BEING_ARRESTED", "h,b->b", ped, true)
        if ok and v == true then signes ..= " PLAYER::IS_PLAYER_BEING_ARRESTED" end
    end
    if signes ~= signes_avant then
        signes_avant = signes
        log(if signes ~= "" then "barre retirée, joueur maîtrisé :" .. signes else "joueur libre")
    end
    t_libre = if signes ~= "" then 0 else t_libre + dt
    return t_libre < APRES_MAITRISE
end

-- Film du 25/12 (9 ouvertures) : les barres du jeu apparaissent dès que la roue ralentit le jeu, 0,21 à 0,26 s après
-- l'appui ; elles s'effacent quand il reprend sa vitesse, un peu après le bouton relâché.
local FERMETURE = 0.2 -- secondes, au plus
local ouverte, lache = false, 0.0
local avant = 0.0
local function roue_ouverte(): boolean
    local t = vise.time.clock()
    local passe = t - avant
    avant = t
    local ok, image = appel("MISC::GET_FRAME_TIME", "->f32")
    local lent = ok and type(image) == "number" and passe > 0.002 and image / passe < 0.7
    if vise.input.is_key_down(0x09) or vise.input.pad_is_down("LB") then
        ouverte, lache = ouverte or lent, t
    elseif ouverte and (not lent or t - lache >= FERMETURE) then
        ouverte = false
        log(string.format("roue : fermée %.3f s après le bouton relâché%s", t - lache, if lent then ", encore au ralenti" else ""))
    end
    return ouverte
end

local alpha = 0.0 -- opacité

local icone_vue = false
local function dessiner(v: number, y: number, a: number)
    Draw.set_alpha(a)
    Draw.shape("circle", 32, y - 5, 26, 26, CADRE)
    Draw.set_alpha(a ^ 4) -- posé sur le premier : ainsi l'ensemble suit à peu près le même fondu
    Draw.shape("circle", 33.5, y - 3.5, 23, 23, DISQUE)
    Draw.set_alpha(a)
    local d = (26 - TAILLE_ICONE) / 2
    if Draw.icon(ICONE, 32 + d, y - 5 + d, TAILLE_ICONE, TAILLE_ICONE, COULEUR_ICONE) ~= icone_vue then
        icone_vue = not icone_vue
        log("icône du jeu " .. if icone_vue then "affichée" else "pas encore chargée")
    end
    -- Morceaux côte à côte, jamais l'un sur l'autre : empilés, ils deviendraient opaques plus vite que les barres du jeu.
    Draw.rect(62, y, 140, 1, CADRE)
    Draw.rect(62, y + 15, 140, 1, CADRE)
    Draw.rect(62, y + 1, 1, 14, CADRE)
    Draw.rect(201, y + 1, 1, 14, CADRE)
    local l = math.floor(138 * math.clamp(v, 0, 100) / 100 + 0.5)
    if l > 0 then -- la partie pleine, puis un trait sombre
        Draw.rect(63, y + 1, l, 1, COULEUR_BORD)
        Draw.rect(63, y + 14, l, 1, COULEUR_BORD)
        Draw.rect(63, y + 2, 1, 12, COULEUR_BORD)
        if l > 1 then Draw.rect(64, y + 2, math.min(l - 1, 136), 12, COULEUR) end
        if l == 138 then Draw.rect(200, y + 2, 1, 12, COULEUR_BORD) end
        if l < 137 then Draw.rect(63 + l, y + 1, 1, 14, CADRE) end
    end
    local x = if l > 0 and l ~= 137 then 64 + l else 63 + l -- le reste, vide
    if x <= 200 then
        Draw.rect(x, y + 1, 201 - x, 1, FOND_BORD)
        Draw.rect(x, y + 14, 201 - x, 1, FOND_BORD)
        Draw.rect(200, y + 2, 1, 12, FOND_BORD)
        if l == 0 then Draw.rect(63, y + 2, 1, 12, FOND_BORD) end
        local x2 = math.max(x, 64)
        if x2 < 200 then Draw.rect(x2, y + 2, 200 - x2, 12, FOND) end
    end
    Draw.set_alpha(1)
end

local t_ecran, pris_ecran = 0.0, false
local doute_ecran = 0
local function barre(v: number, dt: number)
    t_ecran -= dt
    if t_ecran <= 0 then
        t_ecran = 0.1
        doute_ecran = if ecran_pris() then doute_ecran + 1 else 0
        pris_ecran = doute_ecran >= 2
    end
    local tenu, roue = maitrise(dt), roue_ouverte() -- toujours suivis, même quand rien ne se dessine
    if pris_ecran or not barres_du_jeu() then
        alpha = 0
        return
    end
    alpha = math.clamp(alpha + (if roue and not tenu then dt else -dt) / FONDU, 0, 1)
    if alpha <= 0 then return end
    Draw.begin_frame(dt)
    dessiner(v, PLACE, alpha)
    Draw.end_frame()
end

-- ---------------------------------------------------------------------------------------------
-- Effets
-- ---------------------------------------------------------------------------------------------
local palier = 0 -- 0 rien, 1 faim, 2 à jeun
local touche: string? = nil -- personnage qui porte nos effets
local recharge0, depense0 = 1.0, 1.0 -- ses valeurs d'origine

local function effets(ped: string, p: number)
    if touche ~= ped then
        local ancien = touche
        if ancien ~= nil and dit("ENTITY::DOES_ENTITY_EXIST", ancien) then -- l'autre personnage retrouve ses valeurs
            appel("PED::_SET_HEALTH_RECHARGE_MULTIPLIER", "h,f32->", ancien, 1)
            appel("PED::_SET_STAMINA_RECHARGE_MULTIPLIER", "h,f32->", ancien, recharge0)
            appel("PED::_SET_STAMINA_DEPLETION_MULTIPLIER", "h,f32->", ancien, depense0)
        end
        if p == 0 then touche, palier = nil, 0; return end
        touche = ped
        local ok1, r = appel("PED::_GET_STAMINA_RECHARGE_MULTIPLIER", "h->f32", ped)
        local ok2, d = appel("PED::_GET_STAMINA_DEPLETION_MULTIPLIER", "h->f32", ped)
        recharge0 = if ok1 and type(r) == "number" and r > 0 then r else 1
        depense0 = if ok2 and type(d) == "number" and d > 0 then d else 1
    end
    local ok, err = appel("PED::_SET_HEALTH_RECHARGE_MULTIPLIER", "h,f32->", ped,
        if p >= 1 then 0 else 1)
    appel("PED::_SET_STAMINA_RECHARGE_MULTIPLIER", "h,f32->", ped, recharge0 * (if p >= 1 then ENDURANCE_RECHARGE else 1))
    appel("PED::_SET_STAMINA_DEPLETION_MULTIPLIER", "h,f32->", ped, depense0 * (if p >= 2 then ENDURANCE_DEPENSE else 1))
    if p ~= palier then
        log(string.format("effets : palier %d%s (endurance d'origine %.2f / %.2f)", p,
            if ok then "" else " refusé : " .. tostring(err), recharge0, depense0))
    end
    palier = p
    if p == 0 then touche = nil end
end

local function palier_de(v: number): number
    return if v <= 0 then 2 elseif v <= SEUIL_BAS then 1 else 0
end

-- ---------------------------------------------------------------------------------------------
-- Repas : l'objet que le personnage a en main pendant le geste du jeu
-- ---------------------------------------------------------------------------------------------
local objet: number? = nil
local duree_geste = 0.0
local donne = 0.0         -- déjà rendu par l'aliment en cours
local pris = 0.0          -- part des bouchées commencées (0 à 1)
local pris_avant, t_etape = 0.0, 0.0 -- part avant l'étape en cours, et sa durée
local a_verser = 0.0      -- reste d'un geste fini, versé rapidement
local etape: number? = nil  -- relevé : étape du geste donnée par le jeu
local notes = 0

local function verser(e: number, points: number)
    niveaux[e] = math.min(100, niveaux[e] + points)
end

local function objet_en_cours(ped: string): number?
    for _, second in { true, false } do
        local ok, h = appel("TASK::GET_ITEM_INTERACTION_ITEM_ID", "h,b->u32", ped, second)
        if ok and type(h) == "number" and h ~= 0 then return h end
    end
    return nil
end

local function fin_geste()
    local o, d, derniere = objet, duree_geste, etape
    local apport = if o ~= nil then ALIMENTS[o] else nil
    if o ~= nil and apport == nil then
        log(string.format("objet utilisé, inconnu comme aliment : 0x%08X (%.1f s)", o, d))
    elseif o ~= nil and apport ~= nil then
        local range = d < GESTE_MIN or (derniere ~= nil and EN_MAIN[derniere] == true)
        local total = if range then apport * pris else apport
        a_verser += math.max(0, total - donne)
        log(string.format("%s 0x%08X : %.0f points sur %d en %.1f s, bouchées %.0f %%",
            if range then "rangé" else "mangé", o, total, apport, d, pris * 100))
    end
    objet, duree_geste, etape, notes, donne, pris = nil, 0, nil, 0, 0, 0
end

local function suivre_repas(ped: string, dt: number)
    local o = objet_en_cours(ped)
    if o ~= objet then
        if o ~= nil and objet ~= nil and ALIMENTS[o] ~= nil and ALIMENTS[o] == ALIMENTS[objet] then
            objet = o -- le même produit change parfois de code en cours de geste
        else
            fin_geste()
            objet = o
        end
    end
    if o == nil then return end
    duree_geste += dt
    local ok, st = appel("TASK::GET_ITEM_INTERACTION_STATE", "h->u32", ped)
    if ok and type(st) == "number" and st ~= etape then
        etape = st
        pris_avant, t_etape = pris, 0
        pris = math.min(1, pris + (BOUCHEES[st] or 0))
        notes += 1
        if notes <= 40 then log(string.format("étape 0x%08X à %.1f s", st, duree_geste)) end
    elseif ok and st == etape and BOUCHEES[st] ~= nil then
        t_etape += dt
        if t_etape > BOUCHEE_LONGUE then pris = math.min(1, math.max(pris, pris_avant + t_etape / DUREE_ENTIER)) end
    end
end

-- Repas pris chez soi (frigo de Sahara) : ce mod pose sur le personnage une marque avec le nombre de points.
local MARQUE = vise.joaat("sahara_meal")
local function repas_maison(ped: string)
    local ok, la = appel("DECORATOR::DECOR_EXIST_ON", "h,u32->b", ped, MARQUE)
    if not ok or la ~= true then return end
    local ok2, points = appel("DECORATOR::DECOR_GET_INT", "h,u32->i32", ped, MARQUE)
    appel("DECORATOR::DECOR_REMOVE", "h,u32->b", ped, MARQUE)
    if ok2 and type(points) == "number" and points > 0 and points <= 100 then
        a_verser += points
        log(string.format("repas à la maison : %d points", points))
    end
end

-- À chaque image : la barre monte à chaque bouchée, au lieu de sauter à la fin.
local function remplir(e: number, dt: number)
    local apport = if objet ~= nil then ALIMENTS[objet] else nil
    if apport ~= nil then
        local part = math.min(math.max(0, apport * pris - donne), apport * dt / 3 / DUREE_BOUCHEE)
        donne += part
        verser(e, part)
    end
    if a_verser > 0 then
        local part = math.min(a_verser, 15 * dt)
        a_verser -= part
        verser(e, part)
        if a_verser <= 0 then garder() end
    end
end

-- ---------------------------------------------------------------------------------------------
charger()
local creuser = false -- demandé dans le menu de VISE (« Extensions & Custom Menus »)
if vise.exports ~= nil then
    vise.exports.provide("faim.essai", function(): boolean -- appelé par 00_tests.luau
        creuser = true
        return true
    end)
end
local t_absent = 0.0 -- personnage illisible depuis (s) : un raté d'un instant ne cache pas la barre

local t_lent, t_garde = 0.0, 0.0
local horloge: number? = nil -- horloge du jeu : arrêtée dans le menu pause

vise.on_tick(function(dt: number)
    dt = math.min(dt, 0.25) -- un chargement ou une pause ne creuse pas la faim

    local idx, ped = joueur()
    if idx == nil or ped == nil or dit("ENTITY::IS_ENTITY_DEAD", ped) then
        t_absent += dt
        return
    end
    t_lent += dt
    if t_lent >= 0.25 or actuel == nil then
        local ecoule = t_lent
        t_lent = 0
        local e = emplacement(idx)
        if e == nil then
            t_absent += ecoule
            if actuel == nil or t_absent >= 1 then return end
            e = actuel :: number
        else
            t_absent = 0
        end
        if e ~= actuel then -- autre personnage : il a sa propre faim
            objet, duree_geste, donne, pris, a_verser, etape = nil, 0, 0, 0, 0, nil
            actuel = e
            if niveaux[e] == nil then niveaux[e] = 100 end
            log(string.format("personnage %d : faim à %.0f %%", e, niveaux[e]))
        end
        local okh, h = appel("MISC::GET_GAME_TIMER", "->i32")
        local arrete = okh and h == horloge
        horloge = if okh and type(h) == "number" then h else nil
        if not arrete then niveaux[e] = math.max(0, niveaux[e] - ecoule * 100 / DUREE_TOTALE) end
        suivre_repas(ped, ecoule)
        repas_maison(ped)
        local p = palier_de(niveaux[e])
        if p > 0 or palier > 0 then effets(ped, p) end
        t_garde += ecoule
        if t_garde >= 60 then
            t_garde = 0
            garder()
        end
    end
    local e = actuel
    if e == nil or t_absent >= 1 then return end
    remplir(e, dt)
    if creuser then
        creuser = false
        niveaux[e] = math.max(0, niveaux[e] - 30)
        log(string.format("essai : faim à %.0f %%", niveaux[e]))
    end
    barre(niveaux[e], dt)
end)

if type(vise.on_unload) == "function" then
    vise.on_unload(function()
        local _, ped = joueur()
        if ped ~= nil and palier > 0 then effets(ped, 0) end
        garder()
    end)
end

log("prêt")
