-- The NPC gangs that hold every zone at first, with the game's own people.
NpcGangs = {
    families = { name = 'The Families', models = { 'g_m_y_famca_01', 'g_m_y_famfor_01', 'g_m_y_famdnf_01' } },
    ballas = { name = 'Ballas', models = { 'g_m_y_ballaorig_01', 'g_m_y_ballaeast_01', 'g_m_y_ballasout_01' } },
    vagos = { name = 'Vagos', models = { 'g_m_y_mexgoon_01', 'g_m_y_mexgoon_02', 'g_m_y_mexgoon_03' } },
    aztecas = { name = 'Varrios Los Aztecas', models = { 'g_m_y_azteca_01' } },
    marabunta = { name = 'Marabunta Grande', models = { 'g_m_y_salvagoon_01', 'g_m_y_salvagoon_02', 'g_m_y_salvagoon_03' } },
    triads = { name = 'Los Santos Triads', models = { 'g_m_m_chigoon_01', 'g_m_m_chigoon_02' } },
    koreans = { name = 'Kkangpae', models = { 'g_m_y_korean_01', 'g_m_y_korean_02' } },
    armenians = { name = 'Armenian Mob', models = { 'g_m_m_armgoon_01', 'g_m_y_armgoon_02' } },
    punks = { name = 'Street Punks', models = { 'g_m_y_strpunk_01', 'g_m_y_strpunk_02' } },
    lost = { name = 'The Lost MC', models = { 'g_m_y_lost_01', 'g_m_y_lost_02', 'g_m_y_lost_03' } },
    oneils = { name = "O'Neil Brothers", models = { 'a_m_m_hillbilly_01', 'a_m_m_hillbilly_02' } },
    cartel = { name = 'Madrazo Cartel', models = { 'g_m_m_cartelguards_01', 'g_m_m_cartelguards_02' } },
}

-- The zones. area: west, south, east, north; made from the game's own map zones, and they may not overlap. at: the meeting point (z is the
-- ground), a place the game uses for its tow truck work. A zone is saved by its key: keep the key when you change the rest.
Zones = {
    { key = 'chamberlain', label = 'Chamberlain Hills', npc = 'families', area = { -284, -1762, -64, -1425 }, at = vector3(-222.35, -1692.62, 32.88) },
    { key = 'davis', label = 'Davis', npc = 'ballas', area = { -64, -2023, 272, -1425 }, at = vector3(115.66, -1483.82, 28.14) },
    { key = 'rancho', label = 'Rancho', npc = 'vagos', area = { 272, -2169, 618, -1425 }, at = vector3(353.69, -1970.33, 23.42) },
    { key = 'elburro', label = 'El Burro Heights', npc = 'marabunta', area = { 1060, -1901, 1768, -1305 }, at = vector3(1191.64, -1571.00, 38.40) },
    { key = 'cypress', label = 'Cypress Flats', npc = 'aztecas', area = { 618, -2400, 1049, -1708 }, at = vector3(850.95, -1840.61, 28.08) },
    { key = 'lamesa', label = 'La Mesa', npc = 'armenians', area = { 505, -1392, 870, -511 }, at = vector3(689.76, -954.24, 22.49) },
    { key = 'littleseoul', label = 'Little Seoul', npc = 'koreans', area = { -932, -1158, -404, -465 }, at = vector3(-601.12, -902.36, 24.39) },
    { key = 'vespucci', label = 'Vespucci', npc = 'punks', area = { -1407, -1703, -932, -849 }, at = vector3(-1021.00, -891.42, 4.64) },
    { key = 'eastvinewood', label = 'East Vinewood', npc = 'lost', area = { 696, -282, 1391, -35 }, at = vector3(919.65, -78.54, 77.77) },
    { key = 'mirrorpark', label = 'Mirror Park', npc = 'punks', area = { 870, -821, 1391, -282 }, at = vector3(1041.75, -791.08, 56.99) },
    { key = 'vinewood', label = 'Downtown Vinewood', npc = 'armenians', area = { 49, -21, 696, 445 }, at = vector3(269.86, 69.13, 98.90) },
    { key = 'elysian', label = 'Elysian Island', npc = 'triads', area = { -461, -3410, 505, -2363 }, at = vector3(138.69, -2535.04, 5.00) },
    { key = 'harmony', label = 'Harmony', npc = 'cartel', area = { 160, 2400, 692, 2780 }, at = vector3(366.63, 2632.02, 43.50) },
    { key = 'sandyshores', label = 'Sandy Shores', npc = 'lost', area = { 1296, 3455, 2414, 4013 }, at = vector3(1708.25, 3752.30, 33.08) },
    { key = 'grapeseed', label = 'Grapeseed', npc = 'oneils', area = { 1605, 4418, 2633, 5269 }, at = vector3(2354.31, 4933.01, 41.52) },
    { key = 'paleto', label = 'Paleto Bay', npc = 'cartel', area = { -598, 6007, 517, 6700 }, at = vector3(-201.31, 6462.19, 30.11) },
}
