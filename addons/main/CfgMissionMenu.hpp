// ponytail: Antistasi private mission-menu API, verify against upstream when mission dialog changes
class SimpleMenuBig;
class missionMenu: SimpleMenuBig {
    // Preserve the inherited blur callback; this display doesn't call BIS_fnc_initDisplay/CBA XEH.
    onLoad = QUOTE(call compile getText (configFile >> 'SimpleMenuBig' >> 'onLoad'); call FUNC(missionMenu));
};
